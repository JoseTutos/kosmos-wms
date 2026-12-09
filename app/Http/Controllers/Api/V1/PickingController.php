<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\ConfirmarPickingRequest;
use App\Http\Requests\Api\V1\EscanearPickingRequest;
use App\Http\Resources\Api\V1\OrdenSalidaResource;
use App\Models\OrdenSalida;
use App\Models\OrdenSalidaDetalle;
use App\Enums\CodigoError;
use App\Exceptions\ReglaNegocioException;
use App\Services\Outbound\NotaEntregaService;
use App\Services\Outbound\PickingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\Gate;
use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * CUS-014 app (Operario): órdenes por recoger, ruta por BL, escaneo, cantidades y despacho.
 * Todos los POST pasan por el middleware de idempotencia (D13, P14). Un rechazo es 422 { codigo, mensaje, datos }.
 * finalizar devuelve nota_disponible: true; la app descarga el PDF con GET /picking/{orden}/nota.
 */
class PickingController extends Controller
{
    public function __construct(
        private readonly PickingService $picking,
        private readonly NotaEntregaService $notas,
    ) {}

    /** GET /picking → PENDIENTE_PICKING + las EN_PICKING del operario, con su avance. */
    public function index(Request $request): AnonymousResourceCollection
    {
        Gate::authorize('picking', OrdenSalida::class);

        return OrdenSalidaResource::collection($this->picking->pendientes($request->user())->paginate(30));
    }

    /** GET /picking/{orden} → tarjetas por BL en orden de ruta (P4). */
    public function show(Request $request, OrdenSalida $orden): OrdenSalidaResource
    {
        Gate::authorize('picking', $orden);
        $this->picking->exigirVisible($orden, $request->user());

        return OrdenSalidaResource::make($this->picking->cargar($orden));
    }

    /** POST /picking/{orden}/tomar → la orden queda EN_PICKING a nombre del operario (P2). */
    public function tomar(Request $request, OrdenSalida $orden): OrdenSalidaResource
    {
        Gate::authorize('picking', $orden);

        return OrdenSalidaResource::make($this->picking->cargar($this->picking->tomar($orden, $request->user())));
    }

    /**
     * POST /picking/{orden}/escanear { codigo }
     * → 200 { data: { resultado: CONFIRMADO | SELECCIONAR, tipo: PALLET | BULTO | SERIAL, codigo, mensaje, lineas[], avance } }
     */
    public function escanear(EscanearPickingRequest $request, OrdenSalida $orden): JsonResponse
    {
        Gate::authorize('picking', $orden);

        $resultado = $this->picking->escanear($orden, $request->validated('codigo'), $request->user());

        return response()->json(['data' => [
            'resultado' => $resultado['resultado'],
            'tipo'      => $resultado['tipo'],
            'codigo'    => $resultado['codigo'],
            'mensaje'   => $resultado['mensaje'],
            'lineas'    => $this->lineas($resultado['detalles']->pluck('id')->all()),
            'avance'    => $this->picking->avance($orden),
        ]]);
    }

    /** POST /picking/{orden}/confirmar { detalle_id, cantidad } → 200 { data: { linea, avance } } */
    public function confirmar(ConfirmarPickingRequest $request, OrdenSalida $orden): JsonResponse
    {
        Gate::authorize('picking', $orden);

        $detalle = $this->picking->confirmarCantidad($orden, (int) $request->validated('detalle_id'), (string) $request->validated('cantidad'), $request->user());

        return response()->json(['data' => [
            'linea'  => $this->lineas([$detalle->id])[0],
            'avance' => $this->picking->avance($orden),
        ]]);
    }

    /** POST /picking/{orden}/finalizar → 200 { data: orden DESPACHADO } (P7). */
    public function finalizar(Request $request, OrdenSalida $orden): OrdenSalidaResource
    {
        Gate::authorize('picking', $orden);

        return OrdenSalidaResource::make($this->picking->cargar($this->picking->finalizar($orden, $request->user())));
    }

    /** GET /picking/{orden}/nota → el PDF de la Nota, el mismo archivo siempre (P12). Solo el operario de la orden. */
    public function nota(Request $request, OrdenSalida $orden): StreamedResponse
    {
        Gate::authorize('picking', $orden);

        if ((int) $orden->operario_id !== (int) $request->user()->getKey()) {
            throw new ReglaNegocioException(CodigoError::ORDEN_NO_ASIGNADA, datos: ['orden' => $orden->consecutivo]);
        }

        return $this->notas->descargar($orden, $request->user());
    }

    /** @param list<int> $ids */
    private function lineas(array $ids): array
    {
        return OrdenSalidaDetalle::query()
            ->whereKey($ids)
            ->with([
                'bultoDetalle:id,bulto_id,producto_id',
                'bultoDetalle.producto:id,sku,descripcion,unidad_medida',
                'bultoDetalle.bulto:id,codigo,pallet_id',
                'bultoDetalle.bulto.pallet:id,codigo,bodega_id,ubicacion_id,referencia_ubicacion',
                'bultoDetalle.bulto.pallet.bodega:id,codigo',
                'bultoDetalle.bulto.pallet.ubicacion:id,codigo',
                'seriales.serial:id,codigo',
            ])
            ->get()
            ->sortBy(fn (OrdenSalidaDetalle $d) => PickingService::claveRuta($d))
            ->map(fn (OrdenSalidaDetalle $d) => OrdenSalidaResource::linea($d))
            ->values()
            ->all();
    }
}
