<?php

namespace Tests\Unit\Nucleo;

use App\Enums\CodigoError;
use App\Enums\EstadoBl;
use App\Enums\EstadoBulto;
use App\Enums\EstadoLegal;
use App\Enums\EstadoOrdenSalida;
use App\Enums\EstadoPallet;
use App\Enums\Rol;
use App\Enums\TipoLineaSalida;
use App\Enums\TipoMovimiento;
use App\Models\Bl;
use App\Models\Bodega;
use App\Models\Bulto;
use App\Models\BultoDetalle;
use App\Models\Cliente;
use App\Models\Existencia;
use App\Models\Movimiento;
use App\Models\OrdenSalida;
use App\Models\Pallet;
use App\Models\User;
use App\Services\Nucleo\ConsecutivoService;
use App\Services\Nucleo\MovimientoService;
use App\Services\Nucleo\OcupacionService;
use App\Support\Milesimas;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use LogicException;
use Tests\Concerns\CreaEscenarioInbound;
use Tests\TestCase;

/** Módulo 4 · Paso 1: reservas en existencias (N1), DESPACHO (N2), OS-AAAA-00000 (N3) y dominio de la orden (N4). */
final class SalidaNucleoTest extends TestCase
{
    use CreaEscenarioInbound, RefreshDatabase;

    private MovimientoService $movimientos;

    private ConsecutivoService $consecutivos;

    private User $analista;

    private User $operario;

    private Cliente $cliente;

    private Bl $bl;

    private Bodega $bodega;

    private Pallet $pallet;

    private Bulto $bulto;

    private BultoDetalle $linea;

    protected function setUp(): void
    {
        parent::setUp();

        $this->movimientos = app(MovimientoService::class);
        $this->consecutivos = app(ConsecutivoService::class);
        $this->analista = $this->crearUsuario(Rol::ANALISTA);
        $this->operario = $this->crearUsuario(Rol::OPERARIO);

        $this->cliente = $this->crearCliente();
        $producto = $this->crearProducto($this->cliente);
        $this->bodega = $this->crearBodega();

        $this->bl = $this->crearBl($this->cliente, $producto);
        $this->bl->iniciarRecepcion();
        $this->bl->finalizarRecepcion(null);
        $this->bl->save();

        // Pallet ubicado con un bulto de 10 UND, recibido y legalizado por completo.
        $this->pallet = $this->crearPallet($this->bl);
        $this->bulto = $this->crearBulto($this->bl, $producto, '10');
        $this->pallet->agregarBulto($this->bulto);
        $this->bulto->save();
        $this->pallet->cerrar();
        $this->pallet->ubicar($this->bodega);
        $this->pallet->save();
        $this->bulto->marcarUbicado();
        $this->bulto->save();

        $this->linea = $this->bulto->detalles()->firstOrFail();

        DB::transaction(function () {
            $this->movimientos->registrar(TipoMovimiento::RECEPCION, $this->linea, '10', $this->bodega->id, EstadoLegal::CUARENTENA, $this->analista, 'BL-PRUEBA');

            $q = $this->linea->legalizarPorCantidad('10');
            $this->linea->save();
            $this->movimientos->legalizar($this->linea, $q, $this->bodega->id, $this->analista, 'LEG-2026-00001');
        });
    }

    // ------------------------------------------------------------ apoyo

    private function reservar(string $cantidad): void
    {
        DB::transaction(function () use ($cantidad) {
            $this->linea->reservar($cantidad);
            $this->linea->save();
            $this->movimientos->reservar($this->linea, $this->bodega->id, $cantidad);
        });
    }

    private function liberar(string $cantidad): void
    {
        DB::transaction(function () use ($cantidad) {
            $this->linea->liberarReserva($cantidad);
            $this->linea->save();
            $this->movimientos->liberarReserva($this->linea, $this->bodega->id, $cantidad);
        });
    }

    /** Lo mismo que hará PickingService::finalizar (P7, P8) para una línea. */
    private function despachar(string $cantidad): void
    {
        DB::transaction(function () use ($cantidad) {
            $this->linea->despachar($cantidad);
            $this->linea->save();
            $this->movimientos->despachar($this->linea, $cantidad, $this->bodega->id, $this->operario, 'OS-2026-00001');

            $this->bulto->despachar();
            $this->bulto->save();
            $this->pallet->despachar();
            $this->pallet->save();

            app(OcupacionService::class)->recalcular($this->bodega);

            $this->bl->refresh()->actualizarSaldo();
            $this->bl->save();
        });
    }

    private function existencia(): Existencia
    {
        return Existencia::where('bodega_id', $this->bodega->id)->firstOrFail();
    }

    private function nuevaOrden(?Cliente $cliente = null): OrdenSalida
    {
        return DB::transaction(fn () => OrdenSalida::create([
            'consecutivo'    => $this->consecutivos->ordenSalida(),
            'cliente_id'     => ($cliente ?? $this->cliente)->id,
            'destinatario'   => 'Destinatario de prueba',
            'fecha_estimada' => now()->toDateString(),
            'usuario_id'     => $this->analista->id,
        ])->refresh());
    }

    /** Orden con una línea PARCIAL, guardada. */
    private function ordenConLinea(string $cantidad = '4'): OrdenSalida
    {
        $orden = $this->nuevaOrden();
        $orden->agregarLinea($this->linea->fresh(), TipoLineaSalida::PARCIAL, $cantidad)->save();

        return $orden;
    }

    // ------------------------------------------------------------ N1 reservas

    public function test_reservar_y_liberar_mueven_solo_la_reservada_y_no_tocan_el_kardex(): void
    {
        $movimientosAntes = Movimiento::count();

        $this->reservar('4');

        $this->assertSame('4.000', $this->existencia()->cantidad_reservada);
        $this->assertSame('10.000', $this->existencia()->cantidad_legalizada);
        $this->assertSame('6.000', $this->existencia()->disponible);
        $this->assertSame('4.000', $this->linea->fresh()->cantidad_reservada);

        $this->liberar('4');

        $this->assertSame('0.000', $this->existencia()->cantidad_reservada);
        $this->assertSame('0.000', $this->linea->fresh()->cantidad_reservada);
        $this->assertSame($movimientosAntes, Movimiento::count());
    }

    public function test_reservar_de_mas_o_liberar_sin_reserva_falla(): void
    {
        $this->assertRegla(CodigoError::EXISTENCIA_INSUFICIENTE, fn () => DB::transaction(
            fn () => $this->movimientos->reservar($this->linea, $this->bodega->id, '11')
        ));
        $this->assertRegla(CodigoError::EXISTENCIA_INSUFICIENTE, fn () => DB::transaction(
            fn () => $this->movimientos->liberarReserva($this->linea, $this->bodega->id, '1')
        ));
        $this->assertRegla(CodigoError::EXISTENCIA_INSUFICIENTE, fn () => DB::transaction(
            fn () => $this->movimientos->reservar($this->linea, $this->crearBodega()->id, '1')
        ));
        $this->assertRegla(CodigoError::CANTIDAD_INVALIDA, fn () => DB::transaction(
            fn () => $this->movimientos->reservar($this->linea, $this->bodega->id, '0')
        ));

        $this->assertSame('0.000', $this->existencia()->cantidad_reservada);
    }

    public function test_un_ajuste_negativo_no_puede_bajar_la_legalizada_de_lo_reservado_en_existencias(): void
    {
        $this->reservar('8');

        $this->assertRegla(CodigoError::EXISTENCIA_INSUFICIENTE, fn () => DB::transaction(
            fn () => $this->movimientos->registrar(TipoMovimiento::AJUSTE, $this->linea, '-3', $this->bodega->id, EstadoLegal::LEGALIZADA, $this->analista, 'AJ-2026-00001')
        ));

        $this->assertSame('10.000', $this->existencia()->cantidad_legalizada);
    }

    // ------------------------------------------------------------ N2 despacho

    public function test_despacho_parcial_registra_despacho_y_conserva_bulto_y_pallet(): void
    {
        $this->reservar('4');
        $this->despachar('4');

        $fila = Movimiento::where('tipo', TipoMovimiento::DESPACHO->value)->sole();

        $this->assertSame('-4.000', $fila->cantidad);
        $this->assertSame(EstadoLegal::LEGALIZADA, $fila->estado_legal);
        $this->assertSame($this->bodega->id, $fila->bodega_id);
        $this->assertSame('OS-2026-00001', $fila->documento_ref);

        $this->assertSame('6.000', $this->existencia()->cantidad_legalizada);
        $this->assertSame('0.000', $this->existencia()->cantidad_reservada);

        $linea = $this->linea->fresh();
        $this->assertSame('4.000', $linea->cantidad_despachada);
        $this->assertSame('0.000', $linea->cantidad_reservada);
        $this->assertSame('6.000', $linea->disponible);

        // RS-68: el bulto conserva código, estado, pallet y ubicación.
        $this->assertSame(EstadoBulto::UBICADO, $this->bulto->fresh()->estado);
        $this->assertSame($this->pallet->id, $this->bulto->fresh()->pallet_id);
        $this->assertSame(EstadoPallet::UBICADO, $this->pallet->fresh()->estado);
        $this->assertSame(EstadoBl::DESPACHADO_PARCIAL, $this->bl->fresh()->estado);

        // Kardex por línea = recibida − despachada.
        $saldo = Milesimas::de((string) Movimiento::where('bulto_detalle_id', $this->linea->id)->sum('cantidad'));
        $this->assertSame(Milesimas::de('6'), $saldo);
    }

    public function test_despacho_total_cierra_bulto_pallet_y_bl_y_libera_la_ocupacion(): void
    {
        $antes = app(OcupacionService::class)->recalcular($this->bodega);
        $this->assertGreaterThan(0, (float) $antes->m2_ocupados, 'El pallet ubicado debe ocupar espacio (configuraciones.area_pallet_m2).');

        $this->reservar('10');
        $this->despachar('10');

        $this->assertSame(EstadoBulto::DESPACHADO, $this->bulto->fresh()->estado);
        $this->assertSame($this->pallet->id, $this->bulto->fresh()->pallet_id);
        $this->assertSame(EstadoPallet::DESPACHADO, $this->pallet->fresh()->estado);
        $this->assertSame(EstadoBl::CERRADO, $this->bl->fresh()->estado);
        $this->assertEquals(0.0, (float) $this->bodega->fresh()->m2_ocupados);
        $this->assertSame('0.000', $this->existencia()->cantidad_legalizada);
    }

    public function test_no_se_despacha_lo_que_no_esta_reservado(): void
    {
        $this->assertRegla(CodigoError::CANTIDAD_INSUFICIENTE, fn () => $this->despachar('1'));
        $this->assertRegla(CodigoError::EXISTENCIA_INSUFICIENTE, fn () => DB::transaction(
            fn () => $this->movimientos->despachar($this->linea, '1', $this->bodega->id, $this->operario, 'OS-2026-00001')
        ));

        $this->assertSame(0, Movimiento::where('tipo', TipoMovimiento::DESPACHO->value)->count());
    }

    // ------------------------------------------------------------ N3 consecutivo

    public function test_consecutivo_de_orden_de_salida_es_anual(): void
    {
        $enero = CarbonImmutable::parse('2026-01-15 10:00', 'America/Bogota');

        $this->assertSame('OS-2026-00001', $this->consecutivos->ordenSalida($enero));
        $this->assertSame('OS-2026-00002', $this->consecutivos->ordenSalida($enero));
        $this->assertSame('OS-2027-00001', $this->consecutivos->ordenSalida($enero->addYear()));
    }

    // ------------------------------------------------------------ N4 dominio de la orden

    public function test_agregar_linea_valida_cliente_tipo_cantidad_y_repetidos(): void
    {
        $orden = $this->nuevaOrden();
        $linea = $this->linea->fresh();

        $this->assertSame(EstadoOrdenSalida::PENDIENTE_PICKING, $orden->estado);
        $this->assertMatchesRegularExpression('/^OS-\d{4}-\d{5}$/', $orden->consecutivo);

        $this->assertRegla(CodigoError::LINEA_TIPO_INVALIDO, fn () => $orden->agregarLinea($linea, TipoLineaSalida::SERIAL, '1'));
        $this->assertRegla(CodigoError::CANTIDAD_INVALIDA, fn () => $orden->agregarLinea($linea, TipoLineaSalida::PARCIAL));
        $this->assertRegla(CodigoError::CANTIDAD_NO_ENTERA, fn () => $orden->agregarLinea($linea, TipoLineaSalida::PARCIAL, '2.5'));
        $this->assertRegla(CodigoError::CANTIDAD_SUPERA_DISPONIBLE, fn () => $orden->agregarLinea($linea, TipoLineaSalida::PARCIAL, '11'));

        $completa = $orden->agregarLinea($linea, TipoLineaSalida::COMPLETO);
        $this->assertSame('10.000', $completa->cantidad_solicitada);
        $completa->save();

        $this->assertRegla(CodigoError::ORDEN_LINEA_REPETIDA, fn () => $orden->agregarLinea($linea, TipoLineaSalida::PARCIAL, '1'));

        $otra = $this->nuevaOrden($this->crearCliente());
        $this->assertRegla(CodigoError::ORDEN_OTRO_CLIENTE, fn () => $otra->agregarLinea($linea, TipoLineaSalida::PARCIAL, '1'));
    }

    public function test_completo_exige_el_bulto_legalizado_y_sin_reservas(): void
    {
        $this->reservar('1');

        $orden = $this->nuevaOrden();

        $this->assertRegla(CodigoError::BULTO_NO_COMPLETO, fn () => $orden->agregarLinea($this->linea->fresh(), TipoLineaSalida::COMPLETO));
        $this->assertSame('9.000', $orden->agregarLinea($this->linea->fresh(), TipoLineaSalida::PARCIAL, '9')->cantidad_solicitada);
    }

    public function test_tomar_liberar_y_finalizar_con_una_linea_corta(): void
    {
        $orden = $this->ordenConLinea('4');
        $otro = $this->crearUsuario(Rol::OPERARIO);

        $orden->tomar($this->operario);
        $orden->save();
        $orden->tomar($this->operario); // el mismo operario: sin cambios

        $this->assertSame(EstadoOrdenSalida::EN_PICKING, $orden->fresh()->estado);
        $this->assertSame($this->operario->id, $orden->fresh()->operario_id);
        $this->assertRegla(CodigoError::ORDEN_TOMADA, fn () => $orden->tomar($otro));
        $this->assertRegla(CodigoError::ORDEN_NO_ASIGNADA, fn () => $orden->exigirOperario($otro));

        $detalle = $orden->detalles()->sole();
        $detalle->confirmarCantidad('3');
        $detalle->save();

        $this->assertTrue($detalle->estaCorta());
        $this->assertSame('1.000', $detalle->pendiente);
        $this->assertRegla(CodigoError::ORDEN_INCOMPLETA, fn () => $orden->finalizar());

        // P3: liberar conserva el avance y otro operario continúa.
        $this->assertSame($this->operario->id, $orden->liberar());
        $orden->save();
        $this->assertNull($orden->fresh()->operario_id);
        $this->assertTrue($orden->tieneAvance());

        $orden->tomar($otro);
        $orden->save();

        $this->assertRegla(CodigoError::CANTIDAD_SUPERA_SOLICITADA, fn () => $detalle->confirmarCantidad('5'));
        $detalle->confirmarCantidad('4');
        $detalle->save();

        $orden->finalizar();
        $orden->save();

        $this->assertSame(EstadoOrdenSalida::DESPACHADO, $orden->fresh()->estado);
        $this->assertNotNull($orden->fresh()->despachado_at);
        $this->assertSame('4.000', $detalle->registrarDespacho());
    }

    public function test_anular_exige_motivo_y_que_no_haya_avance(): void
    {
        $orden = $this->ordenConLinea('4');

        $this->assertRegla(CodigoError::MOTIVO_REQUERIDO, fn () => $orden->anular('   '));

        $orden->tomar($this->operario);
        $orden->save();
        $this->assertRegla(CodigoError::ORDEN_ESTADO_INVALIDO, fn () => $orden->anular('Cliente canceló'));

        $detalle = $orden->detalles()->sole();
        $detalle->confirmarCantidad('2');
        $detalle->save();
        $orden->liberar();
        $orden->save();

        $this->assertRegla(CodigoError::ORDEN_CON_AVANCE, fn () => $orden->anular('Cliente canceló'));

        // P10: devolver la línea deja la orden sin avance y ya se puede anular.
        $detalle->devolver();
        $detalle->save();
        $orden->anular('Cliente canceló');
        $orden->save();

        $this->assertSame(EstadoOrdenSalida::ANULADA, $orden->fresh()->estado);
        $this->assertSame('Cliente canceló', $orden->fresh()->motivo_anulacion);
        $this->assertRegla(CodigoError::ORDEN_ESTADO_INVALIDO, fn () => $orden->tomar($this->operario));
    }

    public function test_cierre_parcial_exige_motivo_y_algo_confirmado(): void
    {
        $supervisor = $this->crearUsuario(Rol::SUPERVISOR);
        $orden = $this->ordenConLinea('4');
        $orden->tomar($this->operario);
        $orden->save();

        $this->assertRegla(CodigoError::ORDEN_SIN_CONFIRMADOS, fn () => $orden->cerrarParcial('Faltó mercancía', $supervisor));
        $this->assertRegla(CodigoError::MOTIVO_REQUERIDO, fn () => $orden->cerrarParcial('', $supervisor));

        $detalle = $orden->detalles()->sole();
        $detalle->confirmarCantidad('1');
        $detalle->save();

        $orden->cerrarParcial('Faltó mercancía', $supervisor);
        $orden->save();

        $fresca = $orden->fresh();
        $this->assertSame(EstadoOrdenSalida::DESPACHADO_PARCIAL, $fresca->estado);
        $this->assertSame($supervisor->id, $fresca->cierre_autorizado_por_id);
        $this->assertSame('Faltó mercancía', $fresca->motivo_cierre_parcial);
        $this->assertSame('3.000', $detalle->pendiente);
    }

    public function test_la_orden_no_se_elimina(): void
    {
        $orden = $this->ordenConLinea('1');

        $this->expectException(LogicException::class);
        $orden->delete();
    }

    public function test_cliente_inactivo_no_recibe_ordenes(): void
    {
        $this->cliente->inactivar();
        $this->cliente->save();

        $this->assertRegla(CodigoError::CLIENTE_INACTIVO, fn () => $this->nuevaOrden());
        $this->assertSame(0, OrdenSalida::count());
    }
}
