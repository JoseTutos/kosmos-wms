<?php

namespace App\Http\Controllers\Web;

use App\Enums\EstadoOrdenSalida;
use App\Http\Controllers\Controller;
use App\Http\Requests\Web\StoreOrdenSalidaRequest;
use App\Models\Cliente;
use App\Models\OrdenSalida;
use App\Services\Outbound\NotaEntregaService;
use App\Services\Outbound\OrdenSalidaService;
use App\Services\Outbound\PickingService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\View\View;
use Symfony\Component\HttpFoundation\Response;

/**
 * CUS-013 Crear y anular Orden de Salida (Analista y Supervisor) y, de CUS-014, las acciones web del Supervisor:
 * liberar (P3), devolver líneas a picking (P10) y cierre parcial (P9). Documentos: Nota de Entrega (P12) y lista de picking (O13).
 * Controlador delgado: valida, autoriza y delega.
 */
class OrdenSalidaController extends Controller
{
    public function __construct(
        private readonly OrdenSalidaService $ordenes,
        private readonly PickingService $picking,
        private readonly NotaEntregaService $notas,
    ) {}

    public function index(Request $request): View
    {
        Gate::authorize('viewAny', OrdenSalida::class);

        $texto = $request->string('q')->trim()->substr(0, 60)->value();
        $estado = EstadoOrdenSalida::tryFrom((string) $request->input('estado'));

        $ordenes = OrdenSalida::query()
            ->with(['cliente:id,codigo_corto,razon_social', 'usuario:id,nombre', 'operario:id,nombre'])
            ->withCount('detalles')
            ->when($texto, fn ($q) => $q->where(fn ($w) => $w
                ->where('ordenes_salida.consecutivo', 'ilike', "%{$texto}%")
                ->orWhere('ordenes_salida.destinatario', 'ilike', "%{$texto}%")
                ->orWhereHas('bls', fn ($b) => $b->where('bls.numero_bl', 'ilike', "%{$texto}%"))))
            ->when($request->integer('cliente_id'), fn ($q, $id) => $q->where('ordenes_salida.cliente_id', $id))
            ->when($estado, fn ($q, $e) => $q->where('ordenes_salida.estado', $e->value))
            ->orderByDesc('ordenes_salida.id')
            ->paginate(20)
            ->withQueryString();

        return view('ordenes-salida.index', [
            'ordenes'  => $ordenes,
            'clientes' => Cliente::orderBy('razon_social')->get(['id', 'codigo_corto', 'razon_social']),
            'estados'  => EstadoOrdenSalida::opciones(),
        ]);
    }

    /** Paso 1 elige el cliente por GET (?cliente=); el carrito es Alpine en la misma página (O7). */
    public function create(Request $request): View
    {
        Gate::authorize('create', OrdenSalida::class);

        $clientes = $this->ordenes->clientesConDisponible();
        $cliente = $request->filled('cliente') ? $clientes->firstWhere('id', $request->integer('cliente')) : null;

        return view('ordenes-salida.create', [
            'clientes'        => $clientes,
            'cliente'         => $cliente,
            'clienteNoValido' => $request->filled('cliente') && ! $cliente, // inactivo o sin disponible (O2, EX-04)
            'bls'             => $cliente ? $this->ordenes->disponibles($cliente) : [],
            'hoy'             => now(config('kosmos.zona_horaria', 'America/Bogota'))->toDateString(),
        ]);
    }

    public function store(StoreOrdenSalidaRequest $request): RedirectResponse
    {
        $cliente = Cliente::findOrFail($request->integer('cliente_id'));

        $orden = $this->ordenes->generar($cliente, $request->datos(), $request->items(), $request->user());

        return redirect()->route('ordenes-salida.show', $orden)
            ->with('ok', "Orden de salida {$orden->consecutivo} generada: la mercancía quedó reservada.")
            ->with('limpiar_carrito', $cliente->id);
    }

    public function show(OrdenSalida $ordenSalida): View
    {
        Gate::authorize('view', $ordenSalida);

        $this->ordenes->cargarDetalle($ordenSalida);

        return view('ordenes-salida.show', [
            'orden'     => $ordenSalida,
            'conAvance' => $ordenSalida->tieneAvance(),
        ]);
    }

    public function anular(Request $request, OrdenSalida $ordenSalida): RedirectResponse
    {
        Gate::authorize('anular', $ordenSalida);

        $request->validate(['motivo' => ['required', 'string', 'max:500']], [], ['motivo' => 'motivo de la anulación']);

        $orden = $this->ordenes->anular($ordenSalida, $request->string('motivo')->trim()->value(), $request->user());

        return redirect()->route('ordenes-salida.show', $orden)->with('ok', "Orden {$orden->consecutivo} anulada: se liberaron las reservas.");
    }

    /** P3: la orden vuelve a PENDIENTE_PICKING sin operario y conserva el avance. */
    public function liberar(Request $request, OrdenSalida $ordenSalida): RedirectResponse
    {
        Gate::authorize('liberar', $ordenSalida);

        $orden = $this->picking->liberar($ordenSalida, $request->user());

        return redirect()->route('ordenes-salida.show', $orden)->with('ok', "Orden {$orden->consecutivo} liberada: otro operario puede tomarla y continuar.");
    }

    /** P12, FA-04: reimprimir es descargar el mismo archivo; nunca se regenera. */
    public function nota(Request $request, OrdenSalida $ordenSalida): Response
    {
        Gate::authorize('view', $ordenSalida);

        return $this->notas->descargar($ordenSalida, $request->user());
    }

    /** O13: PDF de apoyo para recorrer la bodega. No es documento de salida. */
    public function listaPicking(Request $request, OrdenSalida $ordenSalida): Response
    {
        Gate::authorize('view', $ordenSalida);

        return $this->notas->listaPicking($ordenSalida, $request->user());
    }

    /** P10: solo las líneas marcadas vuelven a pendiente. */
    public function devolver(Request $request, OrdenSalida $ordenSalida): RedirectResponse
    {
        Gate::authorize('devolver', $ordenSalida);

        $datos = $request->validate(
            ['detalles' => ['required', 'array', 'min:1'], 'detalles.*' => ['integer', 'distinct']],
            ['detalles.required' => 'Marque al menos una línea para devolver a picking.'],
        );

        $orden = $this->picking->devolver($ordenSalida, array_map('intval', $datos['detalles']), $request->user());

        return redirect()->route('ordenes-salida.show', $orden)->with('ok', count($datos['detalles']).' línea(s) devueltas a picking.');
    }

    /** P9: despacha lo confirmado y libera la reserva de lo no recogido. */
    public function cerrarParcial(Request $request, OrdenSalida $ordenSalida): RedirectResponse
    {
        Gate::authorize('cerrarParcial', $ordenSalida);

        $request->validate(['motivo_cierre' => ['required', 'string', 'max:500']], [], ['motivo_cierre' => 'motivo del cierre parcial']);

        $orden = $this->picking->cierreParcial($ordenSalida, $request->string('motivo_cierre')->trim()->value(), $request->user());

        return redirect()->route('ordenes-salida.show', $orden)->with('ok', "Orden {$orden->consecutivo} despachada parcialmente: se liberó la reserva de lo no recogido.");
    }
}
