<?php

namespace Tests\Feature\Web;

use App\Enums\CodigoError;
use App\Enums\EstadoLegal;
use App\Enums\EstadoOrdenSalida;
use App\Enums\EstadoSerial;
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
use App\Models\OrdenSalidaSerial;
use App\Models\Producto;
use App\Models\Serial;
use App\Models\User;
use App\Services\Nucleo\ConsecutivoService;
use App\Services\Nucleo\MovimientoService;
use App\Services\Outbound\OrdenSalidaService;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Testing\TestResponse;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Concerns\CreaEscenarioInbound;
use Tests\TestCase;

/** CUS-013 Crear y anular Orden de Salida (web, Analista y Supervisor). Decisiones O1–O13. */
final class OrdenSalidaTest extends TestCase
{
    use CreaEscenarioInbound, RefreshDatabase;

    private User $analista;

    private Cliente $cliente;

    private Producto $producto;

    private Bodega $bodega;

    private Bl $bl;

    protected function setUp(): void
    {
        parent::setUp();

        $this->analista = $this->crearUsuario(Rol::ANALISTA);
        $this->cliente = $this->crearCliente();
        $this->producto = $this->crearProducto($this->cliente);
        $this->bodega = $this->crearBodega();
        $this->bl = $this->blRecibido();

        $this->actingAs($this->analista);
    }

    // ------------------------------------------------------------ escenario

    private function blRecibido(?string $fechaIngreso = null): Bl
    {
        $bl = $this->crearBl($this->cliente, $this->producto);

        if ($fechaIngreso) {
            $bl->forceFill(['fecha_ingreso' => $fechaIngreso]);
        }

        $bl->iniciarRecepcion();
        $bl->finalizarRecepcion(null);
        $bl->save();

        return $bl;
    }

    /** Bulto en un pallet ubicado, con su RECEPCION y la cantidad legalizada indicada. */
    private function bulto(string $cantidad = '10', string $legalizar = '10', ?Bl $bl = null): Bulto
    {
        $bl ??= $this->bl;
        $pallet = $this->crearPallet($bl);
        $bulto = $this->crearBulto($bl, $this->producto, $cantidad);

        $pallet->agregarBulto($bulto);
        $bulto->save();
        $pallet->cerrar();
        $pallet->ubicar($this->bodega);
        $pallet->save();
        $bulto->marcarUbicado();
        $bulto->save();

        $linea = $this->linea($bulto);

        DB::transaction(function () use ($linea, $cantidad, $legalizar) {
            app(MovimientoService::class)->registrar(TipoMovimiento::RECEPCION, $linea, $cantidad, $this->bodega->id, EstadoLegal::CUARENTENA, $this->analista, 'BL-PRUEBA');

            if ((float) $legalizar > 0) {
                $q = $linea->legalizarPorCantidad($legalizar);
                $linea->save();
                app(MovimientoService::class)->legalizar($linea, $q, $this->bodega->id, $this->analista, 'LEG-2026-00001');
            }
        });

        return $bulto->refresh();
    }

    /**
     * Seriales del aforo para la línea del bulto (sin legalizar) y legaliza los primeros $legalizar.
     *
     * @return Collection<int, Serial>
     */
    private function serializar(Bulto $bulto, int $legalizar): Collection
    {
        $linea = $this->linea($bulto);
        $linea->serializado = true;
        $linea->save();

        $seriales = collect(range(1, (int) $linea->cantidad_recibida))->map(fn () => Serial::create([
            'codigo'           => app(ConsecutivoService::class)->serial($this->producto->sku),
            'bulto_detalle_id' => $linea->id,
        ])->refresh());

        if ($legalizar > 0) {
            DB::transaction(function () use ($linea, $seriales, $legalizar) {
                $elegidos = $seriales->take($legalizar);
                $q = $linea->legalizarSeriales($elegidos);
                $linea->save();
                $elegidos->each->save();
                app(MovimientoService::class)->legalizar($linea, $q, $this->bodega->id, $this->analista, 'LEG-2026-00002');
            });
        }

        return $seriales->map->refresh();
    }

    private function linea(Bulto $bulto): BultoDetalle
    {
        return $bulto->detalles()->firstOrFail();
    }

    private function hoy(): string
    {
        return CarbonImmutable::now(config('kosmos.zona_horaria', 'America/Bogota'))->toDateString();
    }

    /** @param list<array<string, mixed>> $carrito */
    private function enviar(array $carrito, array $cambios = []): TestResponse
    {
        return $this->post(route('ordenes-salida.store'), array_merge([
            'cliente_id'     => $this->cliente->id,
            'destinatario'   => 'Ferretería Central S.A.S.',
            'fecha_estimada' => $this->hoy(),
            'carrito'        => json_encode($carrito),
        ], $cambios));
    }

    private function generar(array $carrito): OrdenSalida
    {
        $this->enviar($carrito)->assertRedirect()->assertSessionHasNoErrors();

        return OrdenSalida::latest('id')->firstOrFail();
    }

    private function assertRechazo(CodigoError $codigo, TestResponse $respuesta): void
    {
        $respuesta->assertRedirect()->assertSessionHasErrors('negocio');

        $mensaje = session('errors')->first('negocio');
        $this->assertStringContainsString($codigo->mensaje(), $mensaje, "Se esperaba {$codigo->value} y llegó: {$mensaje}");
    }

    private function existencia(): Existencia
    {
        return Existencia::where('bodega_id', $this->bodega->id)->where('producto_id', $this->producto->id)->firstOrFail();
    }

    private function assertNadaRegistrado(): void
    {
        $this->assertSame(0, OrdenSalida::count());
        $this->assertSame('0.000', $this->existencia()->cantidad_reservada);
        $this->assertSame(0, BultoDetalle::where('cantidad_reservada', '>', 0)->count());
    }

    /** @return list<string> códigos de bulto que el acordeón ofrece */
    private function ofrecidos(): array
    {
        return collect(app(OrdenSalidaService::class)->disponibles($this->cliente))
            ->flatMap(fn (array $bl) => array_column($bl['bultos'], 'codigo'))
            ->sort()->values()->all();
    }

    // ------------------------------------------------------------ generar (O7–O9)

    public function test_genera_la_orden_reserva_y_no_mueve_el_kardex(): void
    {
        $completo = $this->bulto();
        $parcial = $this->bulto();
        $movimientos = Movimiento::count();

        $respuesta = $this->enviar([
            ['tipo' => 'COMPLETO', 'bulto_id' => $completo->id],
            ['tipo' => 'PARCIAL', 'linea_id' => $this->linea($parcial)->id, 'cantidad' => '4'],
        ]);

        $orden = OrdenSalida::sole();
        $respuesta->assertRedirect(route('ordenes-salida.show', $orden))->assertSessionHas('limpiar_carrito', $this->cliente->id);

        $this->assertMatchesRegularExpression('/^OS-\d{4}-\d{5}$/', $orden->consecutivo);
        $this->assertSame(EstadoOrdenSalida::PENDIENTE_PICKING, $orden->estado);
        $this->assertSame($this->analista->id, $orden->usuario_id);
        $this->assertSame('Ferretería Central S.A.S.', $orden->destinatario);
        $this->assertSame([TipoLineaSalida::COMPLETO, TipoLineaSalida::PARCIAL], $orden->detalles()->orderBy('id')->pluck('tipo_linea')->all());

        $this->assertSame('10.000', $this->linea($completo)->cantidad_reservada);
        $this->assertSame('4.000', $this->linea($parcial)->cantidad_reservada);
        $this->assertSame('14.000', $this->existencia()->cantidad_reservada);
        $this->assertSame($movimientos, Movimiento::count(), 'Reservar no es un movimiento del kardex.');

        $this->assertDatabaseHas('activity_log', ['log_name' => 'salida', 'description' => 'orden de salida creada', 'subject_id' => $orden->id]);
    }

    // ------------------------------------------------------------ candado (O3)

    public function test_el_candado_solo_ofrece_lo_legalizado_y_disponible(): void
    {
        $legalizado = $this->bulto();
        $enCuarentena = $this->bulto('10', '0');
        $enAforo = $this->bulto();
        $enAforo->iniciarAforo();
        $enAforo->save();
        $mitad = $this->bulto('10', '6');

        $this->assertSame(collect([$legalizado->codigo, $mitad->codigo])->sort()->values()->all(), $this->ofrecidos());

        $bultos = collect(app(OrdenSalidaService::class)->disponibles($this->cliente)[0]['bultos'])->keyBy('codigo');
        $this->assertTrue($bultos[$legalizado->codigo]['completo']);
        $this->assertFalse($bultos[$mitad->codigo]['completo']);
        $this->assertSame('6.000', $bultos[$mitad->codigo]['lineas'][0]['disponible']);

        $this->assertRechazo(CodigoError::BULTO_EN_AFORO, $this->enviar([['tipo' => 'COMPLETO', 'bulto_id' => $enAforo->id]]));
        $this->assertRechazo(CodigoError::CANTIDAD_SUPERA_DISPONIBLE, $this->enviar([['tipo' => 'PARCIAL', 'linea_id' => $this->linea($enCuarentena)->id, 'cantidad' => '1']]));

        // Lo reservado deja de ofrecerse.
        $this->generar([['tipo' => 'COMPLETO', 'bulto_id' => $legalizado->id]]);
        $this->assertSame([$mitad->codigo], $this->ofrecidos());
    }

    public function test_completo_solo_con_el_bulto_100_por_ciento_legalizado_y_sin_reservas(): void
    {
        $mitad = $this->bulto('10', '6');

        $this->assertRechazo(CodigoError::BULTO_NO_COMPLETO, $this->enviar([['tipo' => 'COMPLETO', 'bulto_id' => $mitad->id]]));
        $this->assertNadaRegistrado();

        $entero = $this->bulto();
        $this->generar([['tipo' => 'PARCIAL', 'linea_id' => $this->linea($entero)->id, 'cantidad' => '1']]);

        $this->assertRechazo(CodigoError::BULTO_NO_COMPLETO, $this->enviar([['tipo' => 'COMPLETO', 'bulto_id' => $entero->id]]));
    }

    public function test_sobrecantidad_fraccion_y_linea_repetida_no_registran_nada(): void
    {
        $linea = $this->linea($this->bulto());

        $this->assertRechazo(CodigoError::CANTIDAD_SUPERA_DISPONIBLE, $this->enviar([['tipo' => 'PARCIAL', 'linea_id' => $linea->id, 'cantidad' => '11']]));
        $this->assertRechazo(CodigoError::CANTIDAD_NO_ENTERA, $this->enviar([['tipo' => 'PARCIAL', 'linea_id' => $linea->id, 'cantidad' => '2,5']]));
        $this->assertRechazo(CodigoError::ORDEN_LINEA_REPETIDA, $this->enviar([
            ['tipo' => 'PARCIAL', 'linea_id' => $linea->id, 'cantidad' => '2'],
            ['tipo' => 'PARCIAL', 'linea_id' => $linea->id, 'cantidad' => '3'],
        ]));

        $this->assertNadaRegistrado();
    }

    public function test_seriales_solo_legalizados_y_disponibles(): void
    {
        $bulto = $this->bulto('3', '0');
        $seriales = $this->serializar($bulto, 2);
        $linea = $this->linea($bulto);

        $oferta = app(OrdenSalidaService::class)->disponibles($this->cliente)[0]['bultos'][0];
        $this->assertFalse($oferta['completo']);
        $this->assertSame('2.000', $oferta['lineas'][0]['disponible']);
        $this->assertCount(2, $oferta['lineas'][0]['seriales']);

        $this->assertRechazo(CodigoError::SERIAL_NO_DISPONIBLE, $this->enviar([['tipo' => 'SERIAL', 'linea_id' => $linea->id, 'seriales' => [$seriales[2]->id]]]));
        $this->enviar([['tipo' => 'PARCIAL', 'linea_id' => $linea->id, 'cantidad' => '1']])->assertSessionHasErrors('negocio');
        $this->assertSame(0, OrdenSalida::count());

        $orden = $this->generar([['tipo' => 'SERIAL', 'linea_id' => $linea->id, 'seriales' => [$seriales[0]->id]]]);

        $detalle = $orden->detalles()->sole();
        $this->assertSame('1.000', $detalle->cantidad_solicitada);
        $this->assertSame([$seriales[0]->id], OrdenSalidaSerial::where('orden_salida_detalle_id', $detalle->id)->pluck('serial_id')->all());
        $this->assertSame(EstadoSerial::RESERVADO, $seriales[0]->fresh()->estado);
        $this->assertSame(EstadoSerial::DISPONIBLE, $seriales[1]->fresh()->estado);
        $this->assertSame('1.000', $linea->fresh()->cantidad_reservada);
    }

    public function test_completo_en_linea_serializada_reserva_todos_sus_seriales(): void
    {
        $bulto = $this->bulto('2', '0');
        $seriales = $this->serializar($bulto, 2);

        $orden = $this->generar([['tipo' => 'COMPLETO', 'bulto_id' => $bulto->id]]);

        $detalle = $orden->detalles()->sole();
        $this->assertSame('2.000', $detalle->cantidad_solicitada);
        $this->assertSame(2, OrdenSalidaSerial::where('orden_salida_detalle_id', $detalle->id)->count());
        $this->assertTrue($seriales->every(fn (Serial $s) => $s->fresh()->estado === EstadoSerial::RESERVADO));
    }

    // ------------------------------------------------------------ anular (O11)

    public function test_anular_exige_motivo_y_libera_todas_las_reservas(): void
    {
        $linea = $this->linea($this->bulto());
        $serializado = $this->bulto('2', '0');
        $seriales = $this->serializar($serializado, 2);

        $orden = $this->generar([
            ['tipo' => 'PARCIAL', 'linea_id' => $linea->id, 'cantidad' => '4'],
            ['tipo' => 'SERIAL', 'linea_id' => $this->linea($serializado)->id, 'seriales' => [$seriales[0]->id]],
        ]);

        $this->patch(route('ordenes-salida.anular', $orden), ['motivo' => '  '])->assertSessionHasErrors('motivo');
        $this->assertSame(EstadoOrdenSalida::PENDIENTE_PICKING, $orden->fresh()->estado);

        $this->patch(route('ordenes-salida.anular', $orden), ['motivo' => 'El cliente canceló el despacho'])
            ->assertRedirect(route('ordenes-salida.show', $orden))
            ->assertSessionHasNoErrors();

        $orden->refresh();
        $this->assertSame(EstadoOrdenSalida::ANULADA, $orden->estado);
        $this->assertSame('El cliente canceló el despacho', $orden->motivo_anulacion);
        $this->assertSame('0.000', $linea->fresh()->cantidad_reservada);
        $this->assertSame('0.000', $this->linea($serializado)->cantidad_reservada);
        $this->assertSame('0.000', $this->existencia()->cantidad_reservada);
        $this->assertSame(EstadoSerial::DISPONIBLE, $seriales[0]->fresh()->estado);
        $this->assertDatabaseHas('activity_log', ['log_name' => 'salida', 'description' => 'orden de salida anulada', 'subject_id' => $orden->id]);

        $this->patch(route('ordenes-salida.anular', $orden), ['motivo' => 'Otra vez'])->assertForbidden();
    }

    public function test_no_se_anula_una_orden_con_avance_ni_una_en_picking(): void
    {
        $orden = $this->generar([['tipo' => 'PARCIAL', 'linea_id' => $this->linea($this->bulto())->id, 'cantidad' => '4']]);

        $operario = $this->crearUsuario(Rol::OPERARIO);
        $orden->tomar($operario);
        $orden->save();

        $this->patch(route('ordenes-salida.anular', $orden), ['motivo' => 'Cancelada'])->assertForbidden();

        $detalle = $orden->detalles()->sole();
        $detalle->confirmarCantidad('1');
        $detalle->save();
        $orden->liberar();
        $orden->save();

        $this->assertRechazo(CodigoError::ORDEN_CON_AVANCE, $this->patch(route('ordenes-salida.anular', $orden), ['motivo' => 'Cancelada']));
        $this->assertSame(EstadoOrdenSalida::PENDIENTE_PICKING, $orden->fresh()->estado);
        $this->assertSame('4.000', $this->existencia()->cantidad_reservada);
    }

    // ------------------------------------------------------------ cliente y validaciones (O2, O8)

    public function test_cliente_inactivo_no_recibe_ordenes(): void
    {
        $linea = $this->linea($this->bulto());

        $this->cliente->inactivar();
        $this->cliente->save();

        $this->get(route('ordenes-salida.create', ['cliente' => $this->cliente->id]))
            ->assertOk()
            ->assertSee('El cliente está inactivo o no tiene mercancía legalizada disponible', false);

        $this->assertRechazo(CodigoError::CLIENTE_INACTIVO, $this->enviar([['tipo' => 'PARCIAL', 'linea_id' => $linea->id, 'cantidad' => '1']]));
        $this->assertNadaRegistrado();
    }

    public function test_valida_destinatario_fecha_y_carrito(): void
    {
        $carrito = [['tipo' => 'PARCIAL', 'linea_id' => $this->linea($this->bulto())->id, 'cantidad' => '1']];
        $ayer = CarbonImmutable::parse($this->hoy())->subDay()->toDateString();

        $this->enviar($carrito, ['fecha_estimada' => $ayer])->assertSessionHasErrors('fecha_estimada');
        $this->enviar($carrito, ['destinatario' => '   '])->assertSessionHasErrors('destinatario');
        $this->enviar($carrito, ['destinatario' => str_repeat('x', 256)])->assertSessionHasErrors('destinatario');
        $this->enviar([])->assertSessionHasErrors('items');
        $this->enviar([['tipo' => 'TODO', 'linea_id' => 1]])->assertSessionHasErrors('items.0.tipo');
        $this->post(route('ordenes-salida.store'), ['cliente_id' => $this->cliente->id, 'carrito' => '{no es json'])->assertSessionHasErrors('items');

        $this->assertNadaRegistrado();
    }

    // ------------------------------------------------------------ pantallas y permisos (O1, O12)

    public function test_pantallas_con_acordeon_fifo_y_detalle(): void
    {
        $antiguo = $this->blRecibido(CarbonImmutable::parse($this->hoy())->subDays(20)->toDateString());
        $this->bulto('10', '10', $antiguo);
        $nuevo = $this->bulto();

        $bls = app(OrdenSalidaService::class)->disponibles($this->cliente);
        $this->assertSame([$antiguo->numero_bl, $this->bl->numero_bl], array_column($bls, 'numero_bl'));
        $this->assertSame([true, false], array_column($bls, 'fifo'));
        $this->assertSame(20, $bls[0]['dias']);

        $this->get(route('ordenes-salida.create'))->assertOk()->assertSee($this->cliente->razon_social);
        $this->get(route('ordenes-salida.create', ['cliente' => $this->cliente->id]))
            ->assertOk()->assertSee($antiguo->numero_bl, false)->assertSee($nuevo->codigo, false);

        $orden = $this->generar([['tipo' => 'COMPLETO', 'bulto_id' => $nuevo->id]]);

        $this->get(route('ordenes-salida.index'))->assertOk()->assertSee($orden->consecutivo);
        $this->get(route('ordenes-salida.index', ['q' => $this->bl->numero_bl, 'estado' => 'PENDIENTE_PICKING']))->assertOk()->assertSee($orden->consecutivo);
        $this->get(route('ordenes-salida.show', $orden))->assertOk()->assertSee($nuevo->codigo)->assertSee('Anular orden');
    }

    #[DataProvider('rolesSinAcceso')]
    public function test_roles_sin_acceso(string $rol): void
    {
        $this->actingAs($this->crearUsuario(Rol::from($rol)));

        $this->get(route('ordenes-salida.index'))->assertForbidden();
        $this->get(route('ordenes-salida.create'))->assertForbidden();
    }

    public static function rolesSinAcceso(): array
    {
        return [['OPERARIO'], ['GERENTE'], ['ADMIN_MAESTROS']];
    }

    public function test_el_supervisor_tambien_crea_ordenes(): void
    {
        $this->actingAs($this->crearUsuario(Rol::SUPERVISOR));

        $this->generar([['tipo' => 'PARCIAL', 'linea_id' => $this->linea($this->bulto())->id, 'cantidad' => '2']]);
        $this->assertSame(1, OrdenSalida::count());
    }
}
