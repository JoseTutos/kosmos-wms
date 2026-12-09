<?php

namespace Tests\Feature\Web;

use App\Enums\CodigoError;
use App\Enums\EstadoLegal;
use App\Enums\EstadoOrdenSalida;
use App\Enums\Rol;
use App\Enums\TipoMovimiento;
use App\Models\Bl;
use App\Models\Bodega;
use App\Models\Bulto;
use App\Models\BultoDetalle;
use App\Models\Cliente;
use App\Models\Movimiento;
use App\Models\OrdenSalida;
use App\Models\Producto;
use App\Models\Serial;
use App\Models\User;
use App\Services\Nucleo\ConsecutivoService;
use App\Services\Nucleo\MovimientoService;
use App\Services\Outbound\NotaEntregaService;
use App\Services\Outbound\OrdenSalidaService;
use App\Services\Outbound\PickingService;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use LogicException;
use RuntimeException;
use Tests\Concerns\CreaEscenarioInbound;
use Tests\Concerns\UsaApi;
use Tests\TestCase;

/** P11, P12, O13: Nota de Entrega única e inmutable, reimpresión y lista de picking. */
final class NotaEntregaTest extends TestCase
{
    use CreaEscenarioInbound, RefreshDatabase, UsaApi;

    private User $analista;

    private User $supervisor;

    private User $operario;

    private Cliente $cliente;

    private Producto $producto;

    private Bodega $bodega;

    private Bl $bl;

    private PickingService $picking;

    private NotaEntregaService $notas;

    protected function setUp(): void
    {
        parent::setUp();

        Storage::fake('local');

        $this->analista = $this->crearUsuario(Rol::ANALISTA);
        $this->supervisor = $this->crearUsuario(Rol::SUPERVISOR);
        $this->operario = $this->crearUsuario(Rol::OPERARIO);
        $this->cliente = $this->crearCliente();
        $this->producto = $this->crearProducto($this->cliente);
        $this->bodega = $this->crearBodega();
        $this->picking = app(PickingService::class);
        $this->notas = app(NotaEntregaService::class);

        $this->bl = $this->crearBl($this->cliente, $this->producto);
        $this->bl->iniciarRecepcion();
        $this->bl->finalizarRecepcion(null);
        $this->bl->save();
    }

    // ------------------------------------------------------------ escenario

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

    private function enPicking(array $items): OrdenSalida
    {
        $orden = app(OrdenSalidaService::class)->generar($this->cliente, [
            'destinatario'   => 'Ferretería Central S.A.S.',
            'fecha_estimada' => CarbonImmutable::now(config('kosmos.zona_horaria', 'America/Bogota'))->toDateString(),
        ], $items, $this->analista);

        return $this->picking->tomar($orden, $this->operario);
    }

    /** Orden de un bulto COMPLETO, escaneada y finalizada por el operario. */
    private function despachada(): OrdenSalida
    {
        $bulto = $this->bulto();
        $orden = $this->enPicking([['tipo' => 'COMPLETO', 'bulto_id' => $bulto->id]]);
        $this->picking->escanear($orden, $bulto->codigo, $this->operario);

        return $this->picking->finalizar($orden, $this->operario);
    }

    // ------------------------------------------------------------ P11

    public function test_finalizar_emite_una_nota_unica_e_inmutable(): void
    {
        $orden = $this->despachada();

        $this->assertSame("notas-entrega/{$this->anio($orden)}/NOTA-{$orden->consecutivo}.pdf", $orden->nota_entrega_path);
        Storage::disk('local')->assertExists($orden->nota_entrega_path);
        $this->assertStringStartsWith('%PDF', Storage::disk('local')->get($orden->nota_entrega_path));
        $this->assertDatabaseHas('activity_log', ['log_name' => 'salida', 'description' => 'orden de salida despachada', 'subject_id' => $orden->id]);

        $this->expectException(LogicException::class);
        $this->notas->generar($orden->fresh());
    }

    public function test_si_la_transaccion_falla_no_queda_nota_ni_despacho(): void
    {
        $bulto = $this->bulto();
        $orden = $this->enPicking([['tipo' => 'COMPLETO', 'bulto_id' => $bulto->id]]);
        $this->picking->escanear($orden, $bulto->codigo, $this->operario);

        // Falla justo al guardar la ruta de la Nota, con el PDF ya escrito.
        OrdenSalida::saving(function (OrdenSalida $o) {
            if (filled($o->nota_entrega_path)) {
                throw new RuntimeException('Fallo simulado al guardar la orden.');
            }
        });

        try {
            $this->picking->finalizar($orden, $this->operario);
            $this->fail('Se esperaba el fallo simulado.');
        } catch (RuntimeException $e) {
            $this->assertSame('Fallo simulado al guardar la orden.', $e->getMessage());
        }

        $this->assertSame([], Storage::disk('local')->allFiles(NotaEntregaService::CARPETA));
        $this->assertSame(EstadoOrdenSalida::EN_PICKING, $orden->fresh()->estado);
        $this->assertNull($orden->fresh()->nota_entrega_path);
        $this->assertSame(0, Movimiento::where('tipo', TipoMovimiento::DESPACHO->value)->count());
        $this->assertSame('10.000', $this->linea($bulto)->cantidad_reservada);
    }

    public function test_nota_de_cierre_parcial_muestra_solicitado_frente_a_despachado(): void
    {
        $a = $this->bulto();
        $b = $this->bulto('2');
        $linea = $this->linea($b);
        $linea->serializado = true;
        $linea->save();
        $seriales = collect(range(1, 2))->map(fn () => Serial::forceCreate([
            'codigo' => app(ConsecutivoService::class)->serial($this->producto->sku), 'bulto_detalle_id' => $linea->id, 'estado_legal' => 'LEGALIZADO',
        ]));

        $orden = $this->enPicking([
            ['tipo' => 'PARCIAL', 'linea_id' => $this->linea($a)->id, 'cantidad' => '4'],
            ['tipo' => 'SERIAL', 'linea_id' => $linea->id, 'seriales' => $seriales->pluck('id')->all()],
        ]);
        $this->picking->confirmarCantidad($orden, $orden->detalles()->orderBy('id')->value('id'), '3', $this->operario);
        $this->picking->escanear($orden, $seriales[0]->codigo, $this->operario);

        $orden = $this->picking->cierreParcial($orden, 'Faltó una caja en la ubicación', $this->supervisor);
        Storage::disk('local')->assertExists($orden->nota_entrega_path);

        $datos = $this->notas->datos($orden->fresh());
        $this->assertTrue($datos['parcial']);
        $this->assertSame('6.000 UND', $datos['solicitado']);
        $this->assertSame('4.000 UND', $datos['despachado']);
        $this->assertSame(1, $datos['seriales']);

        $lineas = collect($datos['bls'][0]['lineas']);
        $this->assertSame(['4.000', '2.000'], $lineas->pluck('solicitado')->all());
        $this->assertSame(['3.000', '1.000'], $lineas->pluck('despachado')->all());
        $this->assertSame([$seriales[0]->codigo], $lineas[1]['seriales']);

        $html = view('pdf.nota-entrega', $datos)->render();
        $this->assertStringContainsString('Cierre parcial', $html);
        $this->assertStringContainsString('Faltó una caja en la ubicación', $html);
        $this->assertStringContainsString('Solicitado', $html);
        $this->assertStringContainsString($this->supervisor->nombre, $html);
        $this->assertStringContainsString('Placa del vehículo', $html);
    }

    // ------------------------------------------------------------ P12 reimprimir

    public function test_reimprimir_por_la_web_y_la_app_devuelve_el_mismo_archivo(): void
    {
        $orden = $this->despachada();
        $original = Storage::disk('local')->get($orden->nota_entrega_path);

        foreach ([$this->analista, $this->supervisor] as $usuario) {
            $respuesta = $this->actingAs($usuario)->get(route('ordenes-salida.nota', $orden))->assertOk();
            $this->assertStringContainsString("NOTA-{$orden->consecutivo}.pdf", $respuesta->headers->get('content-disposition'));
            $this->assertSame($original, $respuesta->streamedContent());
        }

        $api = $this->apiGet($this->operario, "/api/v1/picking/{$orden->id}/nota")->assertOk();
        $this->assertSame($original, $api->streamedContent());

        $this->apiGet($this->crearUsuario(Rol::OPERARIO), "/api/v1/picking/{$orden->id}/nota")
            ->assertStatus(422)->assertJsonPath('codigo', 'ORDEN_NO_ASIGNADA');

        $this->assertSame($original, Storage::disk('local')->get($orden->nota_entrega_path));
        $this->assertCount(1, Storage::disk('local')->allFiles(NotaEntregaService::CARPETA));
        $this->assertSame(3, DB::table('activity_log')->where('description', 'nota de entrega descargada')->count());

        $this->actingAs($this->supervisor)->get(route('ordenes-salida.show', $orden))->assertOk()->assertSee('Nota de Entrega');
    }

    public function test_sin_despacho_no_hay_nota(): void
    {
        $orden = $this->enPicking([['tipo' => 'COMPLETO', 'bulto_id' => $this->bulto()->id]]);

        $this->actingAs($this->analista)->get(route('ordenes-salida.nota', $orden))
            ->assertRedirect()->assertSessionHasErrors('negocio');
        $this->assertStringContainsString(CodigoError::NOTA_NO_DISPONIBLE->mensaje(), session('errors')->first('negocio'));

        $this->apiGet($this->operario, "/api/v1/picking/{$orden->id}/nota")->assertStatus(422)->assertJsonPath('codigo', 'NOTA_NO_DISPONIBLE');
    }

    // ------------------------------------------------------------ O13 lista de picking

    public function test_lista_de_picking_en_pdf_solo_mientras_hay_picking(): void
    {
        $bulto = $this->bulto();
        $orden = $this->enPicking([['tipo' => 'PARCIAL', 'linea_id' => $this->linea($bulto)->id, 'cantidad' => '4']]);

        $respuesta = $this->actingAs($this->analista)->get(route('ordenes-salida.lista-picking', $orden))->assertOk();
        $this->assertSame('application/pdf', $respuesta->headers->get('content-type'));
        $this->assertStringStartsWith('%PDF', $respuesta->getContent());

        $html = view('pdf.lista-picking', $this->notas->datosLista($orden->fresh(), $this->analista))->render();
        $this->assertStringContainsString('No es documento de salida', $html);
        $this->assertStringContainsString($bulto->codigo, $html);
        $this->assertStringContainsString('4.000', $html);

        $this->assertSame([], Storage::disk('local')->allFiles(), 'La lista de picking no se guarda.');

        $this->actingAs($this->analista)->get(route('ordenes-salida.show', $orden))->assertOk()->assertSee('Lista de picking (PDF)');

        // Despachada: ya no hay lista de picking.
        $this->picking->confirmarCantidad($orden, $orden->detalles()->value('id'), '4', $this->operario);
        $this->picking->finalizar($orden, $this->operario);

        $this->actingAs($this->analista)->get(route('ordenes-salida.lista-picking', $orden))->assertRedirect()->assertSessionHasErrors('negocio');
    }

    private function anio(OrdenSalida $orden): string
    {
        return substr($orden->consecutivo, 3, 4);
    }
}
