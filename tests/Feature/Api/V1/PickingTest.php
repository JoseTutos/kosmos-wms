<?php

namespace Tests\Feature\Api\V1;

use App\Enums\CodigoError;
use App\Enums\EstadoBl;
use App\Enums\EstadoBulto;
use App\Enums\EstadoLegal;
use App\Enums\EstadoOrdenSalida;
use App\Enums\EstadoPallet;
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
use App\Models\Pallet;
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
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\CreaEscenarioInbound;
use Tests\Concerns\UsaApi;
use Tests\TestCase;

/** CUS-014 picking por la app (P1–P8, P13, P14) e I14 (traslado de un pallet con reservas). */
final class PickingTest extends TestCase
{
    use CreaEscenarioInbound, RefreshDatabase, UsaApi;

    private User $analista;

    private User $operario;

    private Cliente $cliente;

    private Producto $producto;

    private Bodega $bodega;

    private Bl $bl;

    protected function setUp(): void
    {
        parent::setUp();

        Storage::fake('local');   // finalizar y el cierre parcial escriben la Nota de Entrega (P11)

        $this->analista = $this->crearUsuario(Rol::ANALISTA);
        $this->operario = $this->crearUsuario(Rol::OPERARIO);
        $this->cliente = $this->crearCliente();
        $this->producto = $this->crearProducto($this->cliente);
        $this->bodega = $this->crearBodega();

        $this->bl = $this->crearBl($this->cliente, $this->producto);
        $this->bl->iniciarRecepcion();
        $this->bl->finalizarRecepcion(null);
        $this->bl->save();
    }

    // ------------------------------------------------------------ escenario

    /** Pallet ubicado con N bultos de $cantidad UND, recibidos y legalizados. */
    private function pallet(int $bultos = 1, string $cantidad = '10', ?Bodega $bodega = null): Pallet
    {
        $bodega ??= $this->bodega;
        $pallet = $this->crearPallet($this->bl);

        for ($i = 0; $i < $bultos; $i++) {
            $bulto = $this->crearBulto($this->bl, $this->producto, $cantidad);
            $pallet->agregarBulto($bulto);
            $bulto->save();
        }

        $pallet->cerrar();
        $pallet->ubicar($bodega);
        $pallet->save();

        foreach ($pallet->bultos as $bulto) {
            $bulto->marcarUbicado();
            $bulto->save();

            $linea = $this->linea($bulto);
            DB::transaction(function () use ($linea, $cantidad, $bodega) {
                app(MovimientoService::class)->registrar(TipoMovimiento::RECEPCION, $linea, $cantidad, $bodega->id, EstadoLegal::CUARENTENA, $this->analista, 'BL-PRUEBA');
                $q = $linea->legalizarPorCantidad($cantidad);
                $linea->save();
                app(MovimientoService::class)->legalizar($linea, $q, $bodega->id, $this->analista, 'LEG-2026-00001');
            });
        }

        return $pallet->refresh();
    }

    private function bulto(Pallet $pallet, int $indice = 0): Bulto
    {
        return $pallet->bultos()->orderBy('id')->get()[$indice];
    }

    private function linea(Bulto $bulto): BultoDetalle
    {
        return $bulto->detalles()->firstOrFail();
    }

    /** @return Collection<int, Serial> seriales legalizados de la línea del bulto */
    private function serializar(Bulto $bulto): Collection
    {
        $linea = $this->linea($bulto);
        $linea->serializado = true;
        $linea->save();

        return collect(range(1, (int) $linea->cantidad_recibida))->map(fn () => Serial::forceCreate([
            'codigo'           => app(ConsecutivoService::class)->serial($this->producto->sku),
            'bulto_detalle_id' => $linea->id,
            'estado_legal'     => 'LEGALIZADO',
        ])->refresh());
    }

    private function orden(array $items): OrdenSalida
    {
        return app(OrdenSalidaService::class)->generar($this->cliente, [
            'destinatario'   => 'Ferretería Central S.A.S.',
            'fecha_estimada' => CarbonImmutable::now(config('kosmos.zona_horaria', 'America/Bogota'))->toDateString(),
        ], $items, $this->analista);
    }

    private function tomada(array $items): OrdenSalida
    {
        $orden = $this->orden($items);
        $this->apiPost($this->operario, "/api/v1/picking/{$orden->id}/tomar", [])->assertOk();

        return $orden->refresh();
    }

    private function escanear(OrdenSalida $orden, string $codigo, ?User $quien = null)
    {
        return $this->apiPost($quien ?? $this->operario, "/api/v1/picking/{$orden->id}/escanear", ['codigo' => $codigo]);
    }

    private function confirmar(OrdenSalida $orden, int $detalleId, string $cantidad)
    {
        return $this->apiPost($this->operario, "/api/v1/picking/{$orden->id}/confirmar", ['detalle_id' => $detalleId, 'cantidad' => $cantidad]);
    }

    private function finalizar(OrdenSalida $orden)
    {
        return $this->apiPost($this->operario, "/api/v1/picking/{$orden->id}/finalizar", []);
    }

    private function existencia(): Existencia
    {
        return Existencia::where('bodega_id', $this->bodega->id)->where('producto_id', $this->producto->id)->firstOrFail();
    }

    // ------------------------------------------------------------ P2 listado y dueño

    public function test_listado_tomar_y_un_operario_por_orden(): void
    {
        $pallet = $this->pallet();
        $orden = $this->orden([['tipo' => 'COMPLETO', 'bulto_id' => $this->bulto($pallet)->id]]);
        $otro = $this->crearUsuario(Rol::OPERARIO);

        $this->apiGet($this->operario, '/api/v1/picking')
            ->assertOk()
            ->assertJsonPath('data.0.consecutivo', $orden->consecutivo)
            ->assertJsonPath('data.0.estado', 'PENDIENTE_PICKING')
            ->assertJsonPath('data.0.avance.lineas_total', 1);

        $this->apiGet($this->operario, "/api/v1/picking/{$orden->id}")->assertOk()->assertJsonPath('data.bls.0.numero_bl', $this->bl->numero_bl);

        $this->apiPost($this->operario, "/api/v1/picking/{$orden->id}/tomar", [])
            ->assertOk()
            ->assertJsonPath('data.estado', 'EN_PICKING')
            ->assertJsonPath('data.operario.id', $this->operario->id);

        // Tomarla otra vez el mismo operario no falla.
        $this->apiPost($this->operario, "/api/v1/picking/{$orden->id}/tomar", [])->assertOk();

        $this->apiPost($otro, "/api/v1/picking/{$orden->id}/tomar", [])->assertStatus(422)->assertJsonPath('codigo', 'ORDEN_TOMADA');
        $this->apiGet($otro, "/api/v1/picking/{$orden->id}")->assertStatus(422)->assertJsonPath('codigo', 'ORDEN_TOMADA');
        $this->escanear($orden, $this->bulto($pallet)->codigo, $otro)->assertStatus(422)->assertJsonPath('codigo', 'ORDEN_NO_ASIGNADA');
        $this->apiGet($otro, '/api/v1/picking')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_solo_el_operario_usa_el_picking(): void
    {
        $this->apiGet($this->analista, '/api/v1/picking')->assertForbidden();
    }

    public function test_la_ruta_sale_ordenada_por_bodega_ubicacion_pallet_y_bulto(): void
    {
        $segunda = $this->crearBodega();
        $a = $this->pallet(2);
        $b = $this->pallet(1, '10', $segunda);

        $orden = $this->orden([
            ['tipo' => 'COMPLETO', 'bulto_id' => $this->bulto($b)->id],
            ['tipo' => 'COMPLETO', 'bulto_id' => $this->bulto($a, 1)->id],
            ['tipo' => 'PARCIAL', 'linea_id' => $this->linea($this->bulto($a))->id, 'cantidad' => '2'],
        ]);

        $lineas = $this->apiGet($this->operario, "/api/v1/picking/{$orden->id}")->assertOk()->json('data.bls.0.lineas');

        $claves = array_map(fn (array $l) => $l['bodega'].'|'.$l['ubicacion'].'|'.$l['pallet'].'|'.$l['bulto'], $lineas);
        $ordenadas = $claves;
        sort($ordenadas);

        $this->assertCount(3, $lineas);
        $this->assertSame($ordenadas, $claves);
        $this->assertSame('2.000', collect($lineas)->firstWhere('tipo', 'PARCIAL')['cantidad_sugerida']);
    }

    // ------------------------------------------------------------ P5 escaneo y P7 despacho

    public function test_bulto_completo_se_confirma_escaneando_y_al_finalizar_sale_todo(): void
    {
        $pallet = $this->pallet();
        $bulto = $this->bulto($pallet);
        $orden = $this->tomada([['tipo' => 'COMPLETO', 'bulto_id' => $bulto->id]]);

        $this->finalizar($orden)->assertStatus(422)->assertJsonPath('codigo', 'ORDEN_INCOMPLETA');

        $this->escanear($orden, strtolower($bulto->codigo))
            ->assertOk()
            ->assertJsonPath('data.resultado', 'CONFIRMADO')
            ->assertJsonPath('data.tipo', 'BULTO')
            ->assertJsonPath('data.avance.puede_finalizar', true);

        $this->escanear($orden, $bulto->codigo)->assertStatus(422)->assertJsonPath('codigo', 'ESCANEO_YA_CONFIRMADO');

        $this->finalizar($orden)->assertOk()->assertJsonPath('data.estado', 'DESPACHADO')->assertJsonPath('data.nota_disponible', true);

        $this->assertSame(EstadoOrdenSalida::DESPACHADO, $orden->fresh()->estado);
        $this->assertSame(EstadoBulto::DESPACHADO, $bulto->fresh()->estado);
        $this->assertSame(EstadoPallet::DESPACHADO, $pallet->fresh()->estado);
        $this->assertSame(EstadoBl::CERRADO, $this->bl->fresh()->estado);
        $this->assertSame('-10.000', Movimiento::where('tipo', TipoMovimiento::DESPACHO->value)->sole()->cantidad);
        $this->assertSame($orden->consecutivo, Movimiento::where('tipo', TipoMovimiento::DESPACHO->value)->value('documento_ref'));
        $this->assertSame('0.000', $this->existencia()->cantidad_legalizada);
        $this->assertSame('0.000', $this->existencia()->cantidad_reservada);
        $this->assertSame('10.000', $orden->detalles()->value('cantidad_despachada'));
        $this->assertDatabaseHas('activity_log', ['log_name' => 'salida', 'description' => 'orden de salida despachada', 'subject_id' => $orden->id]);

        // RS-69: ya no se puede tocar.
        $this->escanear($orden, $bulto->codigo)->assertStatus(422)->assertJsonPath('codigo', 'ORDEN_ESTADO_INVALIDO');
    }

    public function test_pallet_completo_se_confirma_de_una_vez(): void
    {
        $pallet = $this->pallet(2);
        $orden = $this->tomada([
            ['tipo' => 'COMPLETO', 'bulto_id' => $this->bulto($pallet)->id],
            ['tipo' => 'COMPLETO', 'bulto_id' => $this->bulto($pallet, 1)->id],
        ]);

        $this->escanear($orden, $pallet->codigo)
            ->assertOk()
            ->assertJsonPath('data.tipo', 'PALLET')
            ->assertJsonCount(2, 'data.lineas')
            ->assertJsonPath('data.avance.lineas_completas', 2);
    }

    public function test_pallet_mixto_pide_escanear_los_bultos_uno_por_uno(): void
    {
        $pallet = $this->pallet(2);
        $sale = $this->bulto($pallet);
        $orden = $this->tomada([['tipo' => 'COMPLETO', 'bulto_id' => $sale->id]]);

        $this->escanear($orden, $pallet->codigo)
            ->assertStatus(422)
            ->assertJsonPath('codigo', 'PALLET_MIXTO')
            ->assertJsonPath('datos.bultos', [$sale->codigo]);

        $this->assertSame(0, $orden->detalles()->where('confirmada', true)->count());

        $this->escanear($orden, $sale->codigo)->assertOk()->assertJsonPath('data.resultado', 'CONFIRMADO');
        $this->finalizar($orden)->assertOk();

        // El otro bulto sigue en el pallet: el pallet no sale (P8).
        $this->assertSame(EstadoPallet::UBICADO, $pallet->fresh()->estado);
        $this->assertSame(EstadoBl::DESPACHADO_PARCIAL, $this->bl->fresh()->estado);
    }

    public function test_parcial_se_confirma_con_cantidad_y_corto_no_finaliza(): void
    {
        $pallet = $this->pallet();
        $bulto = $this->bulto($pallet);
        $orden = $this->tomada([['tipo' => 'PARCIAL', 'linea_id' => $this->linea($bulto)->id, 'cantidad' => '4']]);
        $detalle = $orden->detalles()->sole();

        $this->escanear($orden, $bulto->codigo)
            ->assertOk()
            ->assertJsonPath('data.resultado', 'SELECCIONAR')
            ->assertJsonPath('data.lineas.0.id', $detalle->id)
            ->assertJsonPath('data.lineas.0.cantidad_sugerida', '4.000');

        $this->confirmar($orden, $detalle->id, '5')->assertStatus(422)->assertJsonPath('codigo', 'CANTIDAD_SUPERA_SOLICITADA');
        $this->confirmar($orden, $detalle->id, '3')->assertOk()->assertJsonPath('data.linea.corta', true)->assertJsonPath('data.avance.lineas_cortas', 1);
        $this->finalizar($orden)->assertStatus(422)->assertJsonPath('codigo', 'ORDEN_INCOMPLETA');

        $this->confirmar($orden, $detalle->id, '4')->assertOk()->assertJsonPath('data.linea.completa', true);
        $this->finalizar($orden)->assertOk();

        $this->assertSame('4.000', $this->linea($bulto)->cantidad_despachada);
        $this->assertSame('6.000', $this->linea($bulto)->disponible);
        $this->assertSame(EstadoBulto::UBICADO, $bulto->fresh()->estado);   // RS-68
        $this->assertSame('6.000', $this->existencia()->cantidad_legalizada);
    }

    public function test_seriales_se_confirman_uno_por_uno(): void
    {
        $bulto = $this->bulto($this->pallet(1, '3'));
        $seriales = $this->serializar($bulto);
        $orden = $this->tomada([['tipo' => 'SERIAL', 'linea_id' => $this->linea($bulto)->id, 'seriales' => [$seriales[0]->id, $seriales[1]->id]]]);

        $this->escanear($orden, $seriales[0]->codigo)->assertOk()->assertJsonPath('data.tipo', 'SERIAL')->assertJsonPath('data.lineas.0.confirmada', '1.000');
        $this->escanear($orden, $seriales[0]->codigo)->assertStatus(422)->assertJsonPath('codigo', 'ESCANEO_YA_CONFIRMADO');
        $this->escanear($orden, $seriales[2]->codigo)->assertStatus(422)->assertJsonPath('codigo', 'ESCANEO_NO_EN_ORDEN');
        $this->finalizar($orden)->assertStatus(422)->assertJsonPath('codigo', 'ORDEN_INCOMPLETA');

        $this->escanear($orden, $seriales[1]->codigo)->assertOk()->assertJsonPath('data.lineas.0.completa', true);
        $this->finalizar($orden)->assertOk();

        $this->assertSame(EstadoSerial::DESPACHADO, $seriales[0]->fresh()->estado);
        $this->assertSame(EstadoSerial::DESPACHADO, $seriales[1]->fresh()->estado);
        $this->assertSame(EstadoSerial::DISPONIBLE, $seriales[2]->fresh()->estado);
    }

    public function test_completo_serializado_no_se_escanea_por_serial(): void
    {
        $bulto = $this->bulto($this->pallet(1, '2'));
        $seriales = $this->serializar($bulto);
        $orden = $this->tomada([['tipo' => 'COMPLETO', 'bulto_id' => $bulto->id]]);

        $this->escanear($orden, $seriales[0]->codigo)->assertStatus(422)->assertJsonPath('codigo', 'LINEA_TIPO_INVALIDO');
        $this->escanear($orden, $bulto->codigo)->assertOk();
        $this->finalizar($orden)->assertOk();

        $this->assertTrue($seriales->every(fn (Serial $s) => $s->fresh()->estado === EstadoSerial::DESPACHADO));
    }

    public function test_rechazos_por_codigo(): void
    {
        $pallet = $this->pallet(2);
        $enOrden = $this->bulto($pallet);
        $fuera = $this->bulto($pallet, 1);
        $orden = $this->orden([['tipo' => 'COMPLETO', 'bulto_id' => $enOrden->id]]);

        // Sin tomar todavía.
        $this->escanear($orden, $enOrden->codigo)->assertStatus(422)->assertJsonPath('codigo', 'ORDEN_ESTADO_INVALIDO');

        $this->apiPost($this->operario, "/api/v1/picking/{$orden->id}/tomar", [])->assertOk();

        $this->escanear($orden, 'NO-EXISTE-123')->assertStatus(422)->assertJsonPath('codigo', 'ESCANEO_NO_EN_ORDEN');
        $this->escanear($orden, $fuera->codigo)->assertStatus(422)->assertJsonPath('codigo', 'ESCANEO_NO_EN_ORDEN')->assertJsonPath('datos.codigo', $fuera->codigo);
        $this->escanear($orden, '')->assertStatus(422)->assertJsonPath('codigo', 'VALIDACION');

        $this->escanear($orden, $enOrden->codigo)->assertOk();
        $this->finalizar($orden)->assertOk();

        // En otra orden, el bulto ya despachado se reconoce como tal.
        $otra = $this->tomada([['tipo' => 'COMPLETO', 'bulto_id' => $fuera->id]]);
        $this->escanear($otra, $enOrden->codigo)->assertStatus(422)->assertJsonPath('codigo', 'ESCANEO_YA_DESPACHADO');
    }

    // ------------------------------------------------------------ P14 idempotencia

    public function test_un_reintento_con_la_misma_clave_no_confirma_dos_veces(): void
    {
        $bulto = $this->bulto($this->pallet());
        $orden = $this->tomada([['tipo' => 'COMPLETO', 'bulto_id' => $bulto->id]]);

        Sanctum::actingAs($this->operario);
        $clave = (string) Str::uuid();
        $url = "/api/v1/picking/{$orden->id}/escanear";

        $this->withHeaders(['Idempotency-Key' => $clave])->postJson($url, ['codigo' => $bulto->codigo])
            ->assertOk()->assertJsonPath('data.resultado', 'CONFIRMADO');

        $this->withHeaders(['Idempotency-Key' => $clave])->postJson($url, ['codigo' => $bulto->codigo])
            ->assertOk()->assertHeader('Idempotency-Replayed', 'true')->assertJsonPath('data.resultado', 'CONFIRMADO');

        $this->withHeaders(['Idempotency-Key' => ''])->postJson($url, ['codigo' => $bulto->codigo])->assertStatus(428);

        $this->assertSame(1, $orden->detalles()->where('confirmada', true)->count());
    }

    // ------------------------------------------------------------ I14 traslado con reservas

    public function test_un_pallet_con_reservas_no_se_traslada_de_bodega(): void
    {
        $pallet = $this->pallet();
        $this->orden([['tipo' => 'PARCIAL', 'linea_id' => $this->linea($this->bulto($pallet))->id, 'cantidad' => '1']]);
        $otra = $this->crearBodega();

        $this->apiPost($this->operario, '/api/v1/almacenamiento/ubicar', [
            'pallet' => $pallet->codigo, 'bodega' => $otra->codigo, 'escaneo' => $otra->codigo,
        ])->assertStatus(422)->assertJsonPath('codigo', CodigoError::PALLET_CON_RESERVA->value);

        $this->assertSame($this->bodega->id, $pallet->fresh()->bodega_id);
    }
}
