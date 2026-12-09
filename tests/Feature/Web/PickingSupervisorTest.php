<?php

namespace Tests\Feature\Web;

use App\Enums\CodigoError;
use App\Enums\EstadoBl;
use App\Enums\EstadoLegal;
use App\Enums\EstadoOrdenSalida;
use App\Enums\EstadoSerial;
use App\Enums\Rol;
use App\Enums\TipoMovimiento;
use App\Models\Bl;
use App\Models\Bodega;
use App\Models\Bulto;
use App\Models\BultoDetalle;
use App\Models\Cliente;
use App\Models\Existencia;
use App\Models\Movimiento;
use App\Models\OrdenSalida;
use App\Models\OrdenSalidaSerial;
use App\Models\Producto;
use App\Models\Serial;
use App\Models\User;
use App\Services\Nucleo\ConsecutivoService;
use App\Services\Nucleo\MovimientoService;
use App\Services\Outbound\OrdenSalidaService;
use App\Services\Outbound\PickingService;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Testing\TestResponse;
use Tests\Concerns\CreaEscenarioInbound;
use Tests\TestCase;

/** CUS-014 web del Supervisor: liberar (P3), devolver líneas (P10) y cierre parcial (P9). */
final class PickingSupervisorTest extends TestCase
{
    use CreaEscenarioInbound, RefreshDatabase;

    private User $analista;

    private User $supervisor;

    private User $operario;

    private Cliente $cliente;

    private Producto $producto;

    private Bodega $bodega;

    private Bl $bl;

    private PickingService $picking;

    protected function setUp(): void
    {
        parent::setUp();

        Storage::fake('local');   // finalizar y el cierre parcial escriben la Nota de Entrega (P11)

        $this->analista = $this->crearUsuario(Rol::ANALISTA);
        $this->supervisor = $this->crearUsuario(Rol::SUPERVISOR);
        $this->operario = $this->crearUsuario(Rol::OPERARIO);
        $this->cliente = $this->crearCliente();
        $this->producto = $this->crearProducto($this->cliente);
        $this->bodega = $this->crearBodega();
        $this->picking = app(PickingService::class);

        $this->bl = $this->crearBl($this->cliente, $this->producto);
        $this->bl->iniciarRecepcion();
        $this->bl->finalizarRecepcion(null);
        $this->bl->save();

        $this->actingAs($this->supervisor);
    }

    /** Bulto de $cantidad UND en un pallet ubicado, recibido y legalizado. */
    private function bulto(string $cantidad = '10'): Bulto
    {
        $pallet = $this->crearPallet($this->bl);
        $bulto = $this->crearBulto($this->bl, $this->producto, $cantidad);
        $pallet->agregarBulto($bulto);
        $bulto->save();
        $pallet->cerrar();
        $pallet->ubicar($this->bodega);
        $pallet->save();
        $bulto->marcarUbicado();
        $bulto->save();

        $linea = $this->linea($bulto);
        DB::transaction(function () use ($linea, $cantidad) {
            app(MovimientoService::class)->registrar(TipoMovimiento::RECEPCION, $linea, $cantidad, $this->bodega->id, EstadoLegal::CUARENTENA, $this->analista, 'BL-PRUEBA');
            $q = $linea->legalizarPorCantidad($cantidad);
            $linea->save();
            app(MovimientoService::class)->legalizar($linea, $q, $this->bodega->id, $this->analista, 'LEG-2026-00001');
        });

        return $bulto->refresh();
    }

    private function linea(Bulto $bulto): BultoDetalle
    {
        return $bulto->detalles()->firstOrFail();
    }

    /** Orden tomada por el operario. */
    private function enPicking(array $items): OrdenSalida
    {
        $orden = app(OrdenSalidaService::class)->generar($this->cliente, [
            'destinatario'   => 'Ferretería Central S.A.S.',
            'fecha_estimada' => CarbonImmutable::now(config('kosmos.zona_horaria', 'America/Bogota'))->toDateString(),
        ], $items, $this->analista);

        return $this->picking->tomar($orden, $this->operario);
    }

    private function assertRechazo(CodigoError $codigo, TestResponse $respuesta): void
    {
        $respuesta->assertRedirect()->assertSessionHasErrors('negocio');
        $this->assertStringContainsString($codigo->mensaje(), session('errors')->first('negocio'));
    }

    private function existencia(): Existencia
    {
        return Existencia::where('bodega_id', $this->bodega->id)->where('producto_id', $this->producto->id)->firstOrFail();
    }

    public function test_liberar_conserva_el_avance_y_otro_operario_continua(): void
    {
        $bulto = $this->bulto();
        $orden = $this->enPicking([['tipo' => 'PARCIAL', 'linea_id' => $this->linea($bulto)->id, 'cantidad' => '4']]);
        $this->picking->confirmarCantidad($orden, $orden->detalles()->value('id'), '2', $this->operario);

        $this->get(route('ordenes-salida.show', $orden))->assertOk()->assertSee('Liberar orden')->assertSee('Cierre parcial');

        $this->patch(route('ordenes-salida.liberar', $orden))->assertRedirect(route('ordenes-salida.show', $orden))->assertSessionHasNoErrors();

        $orden->refresh();
        $this->assertSame(EstadoOrdenSalida::PENDIENTE_PICKING, $orden->estado);
        $this->assertNull($orden->operario_id);
        $this->assertSame('2.000', $orden->detalles()->value('cantidad_confirmada'));
        $this->assertDatabaseHas('activity_log', ['log_name' => 'salida', 'description' => 'orden de salida liberada', 'subject_id' => $orden->id]);

        $otro = $this->crearUsuario(Rol::OPERARIO);
        $this->assertSame(EstadoOrdenSalida::EN_PICKING, $this->picking->tomar($orden, $otro)->estado);

        // Solo el Supervisor libera.
        $this->actingAs($this->analista);
        $this->patch(route('ordenes-salida.liberar', $orden))->assertForbidden();
    }

    public function test_devolver_solo_las_lineas_elegidas(): void
    {
        $a = $this->bulto();
        $b = $this->bulto('3');
        $linea = $this->linea($b);
        $linea->serializado = true;
        $linea->save();
        $seriales = collect(range(1, 3))->map(fn () => Serial::forceCreate([
            'codigo' => app(ConsecutivoService::class)->serial($this->producto->sku), 'bulto_detalle_id' => $linea->id, 'estado_legal' => 'LEGALIZADO',
        ]));

        $orden = $this->enPicking([
            ['tipo' => 'COMPLETO', 'bulto_id' => $a->id],
            ['tipo' => 'SERIAL', 'linea_id' => $linea->id, 'seriales' => [$seriales[0]->id, $seriales[1]->id]],
        ]);
        $this->picking->escanear($orden, $a->codigo, $this->operario);
        $this->picking->escanear($orden, $seriales[0]->codigo, $this->operario);

        [$completo, $serial] = $orden->detalles()->orderBy('id')->get()->all();

        $this->patch(route('ordenes-salida.devolver', $orden), [])->assertSessionHasErrors('detalles');

        $this->patch(route('ordenes-salida.devolver', $orden), ['detalles' => [$serial->id]])->assertSessionHasNoErrors();

        $this->assertSame('0.000', $serial->fresh()->cantidad_confirmada);
        $this->assertFalse($serial->fresh()->confirmada);
        $this->assertSame(0, OrdenSalidaSerial::where('orden_salida_detalle_id', $serial->id)->where('confirmado', true)->count());
        $this->assertSame('10.000', $completo->fresh()->cantidad_confirmada);
        $this->assertSame(EstadoOrdenSalida::EN_PICKING, $orden->fresh()->estado);
    }

    public function test_cierre_parcial_despacha_lo_confirmado_y_libera_lo_demas(): void
    {
        $a = $this->bulto();
        $b = $this->bulto();
        $orden = $this->enPicking([
            ['tipo' => 'PARCIAL', 'linea_id' => $this->linea($a)->id, 'cantidad' => '4'],
            ['tipo' => 'PARCIAL', 'linea_id' => $this->linea($b)->id, 'cantidad' => '5'],
        ]);
        $primera = $orden->detalles()->orderBy('id')->value('id');

        $this->assertRechazo(CodigoError::ORDEN_SIN_CONFIRMADOS, $this->patch(route('ordenes-salida.cierre-parcial', $orden), ['motivo_cierre' => 'Faltó mercancía']));

        $this->picking->confirmarCantidad($orden, $primera, '3', $this->operario);

        $this->patch(route('ordenes-salida.cierre-parcial', $orden), ['motivo_cierre' => ''])->assertSessionHasErrors('motivo_cierre');
        $this->patch(route('ordenes-salida.cierre-parcial', $orden), ['motivo_cierre' => 'Faltó mercancía en la ubicación'])
            ->assertRedirect(route('ordenes-salida.show', $orden))
            ->assertSessionHasNoErrors();

        $orden->refresh();
        $this->assertSame(EstadoOrdenSalida::DESPACHADO_PARCIAL, $orden->estado);
        $this->assertSame($this->supervisor->id, $orden->cierre_autorizado_por_id);
        $this->assertNotNull($orden->despachado_at);
        $this->assertSame(['3.000', '0.000'], $orden->detalles()->orderBy('id')->pluck('cantidad_despachada')->all());

        $this->assertSame('3.000', $this->linea($a)->cantidad_despachada);
        $this->assertSame('0.000', $this->linea($a)->cantidad_reservada);
        $this->assertSame('0.000', $this->linea($b)->cantidad_reservada);
        $this->assertSame('0.000', $this->existencia()->cantidad_reservada);
        $this->assertSame('17.000', $this->existencia()->cantidad_legalizada);
        $this->assertSame(EstadoBl::DESPACHADO_PARCIAL, $this->bl->fresh()->estado);

        $fila = Movimiento::where('tipo', TipoMovimiento::DESPACHO->value)->sole();
        $this->assertSame('-3.000', $fila->cantidad);
        $this->assertSame($this->supervisor->id, $fila->usuario_id);

        $this->assertDatabaseHas('activity_log', ['log_name' => 'salida', 'description' => 'orden de salida con cierre parcial', 'subject_id' => $orden->id]);
        $this->get(route('ordenes-salida.show', $orden))->assertOk()->assertSee('Faltó mercancía en la ubicación')->assertDontSee('Liberar orden');
    }

    public function test_cierre_parcial_devuelve_los_seriales_no_recogidos(): void
    {
        $bulto = $this->bulto('2');
        $linea = $this->linea($bulto);
        $linea->serializado = true;
        $linea->save();
        $seriales = collect(range(1, 2))->map(fn () => Serial::forceCreate([
            'codigo' => app(ConsecutivoService::class)->serial($this->producto->sku), 'bulto_detalle_id' => $linea->id, 'estado_legal' => 'LEGALIZADO',
        ]));

        $orden = $this->enPicking([['tipo' => 'SERIAL', 'linea_id' => $linea->id, 'seriales' => $seriales->pluck('id')->all()]]);
        $this->picking->escanear($orden, $seriales[0]->codigo, $this->operario);

        $this->patch(route('ordenes-salida.cierre-parcial', $orden), ['motivo_cierre' => 'Serial ilegible'])->assertSessionHasNoErrors();

        $this->assertSame(EstadoSerial::DESPACHADO, $seriales[0]->fresh()->estado);
        $this->assertSame(EstadoSerial::DISPONIBLE, $seriales[1]->fresh()->estado);
        $this->assertSame('1.000', $linea->fresh()->cantidad_despachada);
        $this->assertSame('0.000', $linea->fresh()->cantidad_reservada);
    }
}
