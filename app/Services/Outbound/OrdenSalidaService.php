<?php

namespace App\Services\Outbound;

use App\Enums\CodigoError;
use App\Enums\EstadoActivo;
use App\Enums\EstadoBl;
use App\Enums\EstadoBulto;
use App\Enums\EstadoLegalSerial;
use App\Enums\EstadoPallet;
use App\Enums\EstadoSerial;
use App\Enums\TipoLineaSalida;
use App\Exceptions\ReglaNegocioException;
use App\Models\Bl;
use App\Models\Bulto;
use App\Models\BultoDetalle;
use App\Models\Cliente;
use App\Models\OrdenSalida;
use App\Models\OrdenSalidaDetalle;
use App\Models\OrdenSalidaSerial;
use App\Models\Serial;
use App\Models\User;
use App\Services\Nucleo\ConsecutivoService;
use App\Services\Nucleo\MovimientoService;
use App\Support\Milesimas;
use Carbon\CarbonImmutable;
use Closure;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * CUS-013 Crear y anular Orden de Salida (O1–O13).
 *
 *   Analista/Supervisor (web)  elige cliente → arma el carrito por BL (COMPLETO / PARCIAL / SERIAL) → destinatario y fecha → genera
 *
 * - Candado (O3): solo líneas con disponible > 0 de BL RECIBIDO o DESPACHADO_PARCIAL, en bultos no ANULADOS,
 *   EN_AFORO ni DESPACHADOS, de pallets UBICADOS. Una bodega INACTIVA sí despacha (RS-14 solo bloquea entradas).
 * - En una línea serializada lo disponible es el menor entre la cantidad y los seriales LEGALIZADOS y DISPONIBLES.
 * - El servidor no confía en el carrito: bloquea BL, líneas, bultos y seriales (FOR UPDATE) y revalida (O7, D8).
 * - Reservar no es un movimiento del kardex: línea + seriales + existencias (O9, N1).
 * - Bitácora "salida" (N5).
 */
final class OrdenSalidaService
{
    public const BL_DESPACHABLE = [EstadoBl::RECIBIDO, EstadoBl::DESPACHADO_PARCIAL];

    public const BULTO_NO_DESPACHABLE = [EstadoBulto::ANULADO, EstadoBulto::EN_AFORO, EstadoBulto::DESPACHADO];

    public function __construct(
        private readonly MovimientoService $movimientos,
        private readonly ConsecutivoService $consecutivos,
    ) {}

    /** O3: por qué no puede salir mercancía de un bulto ahora (null = puede). */
    public static function motivoBloqueo(Bulto $bulto): ?CodigoError
    {
        return match (true) {
            $bulto->estado === EstadoBulto::ANULADO    => CodigoError::BULTO_ANULADO,
            $bulto->estado === EstadoBulto::EN_AFORO   => CodigoError::BULTO_EN_AFORO,
            $bulto->estado === EstadoBulto::DESPACHADO => CodigoError::ESCANEO_YA_DESPACHADO,
            $bulto->pallet?->estado !== EstadoPallet::UBICADO,
            $bulto->pallet?->bodega_id === null        => CodigoError::PALLET_SIN_UBICAR,
            default                                    => null,
        };
    }

    // ================================================================ pantalla

    /** Paso 1: clientes ACTIVOS con algo disponible para despachar (O2). */
    public function clientesConDisponible(): Collection
    {
        return Cliente::query()
            ->where('estado', EstadoActivo::ACTIVO->value)
            ->whereHas('bls', fn (Builder $b) => $this->blDespachable($b)
                ->whereHas('bultoDetalles', fn (Builder $l) => $this->lineaDisponible($l)
                    ->whereHas('bulto', fn (Builder $q) => $this->bultoDespachable($q))))
            ->orderBy('razon_social')
            ->get(['id', 'codigo_corto', 'razon_social']);
    }

    /**
     * Datos del acordeón (O3, O12): BL del cliente por fecha de ingreso, con sus bultos despachables,
     * cada línea con lo disponible y sus seriales LEGALIZADOS y DISPONIBLES.
     * fifo = el BL más antiguo con ese producto (solo informa, O12).
     *
     * @return list<array<string, mixed>>
     */
    public function disponibles(Cliente $cliente): array
    {
        $bls = Bl::query()
            ->where('cliente_id', $cliente->id)
            ->tap(fn (Builder $b) => $this->blDespachable($b))
            ->orderBy('fecha_ingreso')
            ->orderBy('id')
            ->get(['id', 'numero_bl', 'fecha_ingreso', 'estado']);

        if ($bls->isEmpty()) {
            return [];
        }

        $bultos = Bulto::query()
            ->whereIn('bl_id', $bls->pluck('id'))
            ->tap(fn (Builder $q) => $this->bultoDespachable($q))
            ->whereHas('detalles', fn (Builder $l) => $this->lineaDisponible($l))
            ->with([
                'detalles'          => fn ($q) => $this->lineaDisponible($q)->orderBy('bulto_detalles.id'),
                'detalles.producto' => fn ($q) => $q->select('id', 'sku', 'descripcion', 'unidad_medida'),
                'detalles.seriales' => fn ($q) => $q
                    ->where('estado_legal', EstadoLegalSerial::LEGALIZADO->value)
                    ->where('estado', EstadoSerial::DISPONIBLE->value)
                    ->orderBy('codigo')->select('id', 'codigo', 'bulto_detalle_id'),
                'pallet:id,codigo,estado,bodega_id,ubicacion_id,referencia_ubicacion',
                'pallet.bodega:id,codigo',
                'pallet.ubicacion:id,codigo',
            ])
            ->orderBy('codigo')
            ->get()
            ->groupBy('bl_id');

        // Bultos completos: todas sus líneas (no solo las disponibles) intactas y legalizadas (O4).
        $incompletos = BultoDetalle::query()
            ->whereIn('bulto_detalles.bulto_id', $bultos->flatten()->pluck('id'))
            ->whereRaw('bulto_detalles.cantidad_legalizada - bulto_detalles.cantidad_reservada - bulto_detalles.cantidad_despachada <> bulto_detalles.cantidad_recibida')
            ->distinct()
            ->pluck('bulto_detalles.bulto_id')
            ->flip();

        $hoy = $this->hoy();
        $primerBlPorProducto = [];
        $resultado = [];

        foreach ($bls as $bl) {
            $delBl = $bultos->get($bl->id, collect());

            if ($delBl->isEmpty()) {
                continue;
            }

            $filas = $delBl->map(function (Bulto $bulto) use ($incompletos, $bl, &$primerBlPorProducto) {
                $lineas = $bulto->detalles->map(function (BultoDetalle $l) use ($bl, &$primerBlPorProducto) {
                    $primerBlPorProducto[$l->producto_id] ??= $bl->id;

                    $disponible = Milesimas::de($l->disponible);

                    if ($l->serializado) {
                        $disponible = min($disponible, $l->seriales->count() * 1000);
                    }

                    return [
                        'id'          => $l->id,
                        'bulto_id'    => $l->bulto_id,
                        'producto_id' => $l->producto_id,
                        'sku'         => $l->producto->sku,
                        'descripcion' => $l->producto->descripcion,
                        'unidad'      => $l->producto->unidad_medida->value,
                        'recibida'    => $l->cantidad_recibida,
                        'disponible'  => Milesimas::texto($disponible),
                        'serializado' => (bool) $l->serializado,
                        'fifo'        => $primerBlPorProducto[$l->producto_id] === $bl->id,
                        'seriales'    => $l->seriales->map(fn (Serial $s) => ['id' => $s->id, 'codigo' => $s->codigo])->values()->all(),
                    ];
                })->filter(fn (array $l) => Milesimas::de($l['disponible']) > 0)->values();

                $completo = ! $incompletos->has($bulto->id)
                    && $bulto->detalles->every(fn (BultoDetalle $l) => ! $l->serializado
                        || $l->seriales->count() * 1000 === Milesimas::de($l->cantidad_recibida));

                return [
                    'id'       => $bulto->id,
                    'codigo'   => $bulto->codigo,
                    'pallet'   => $bulto->pallet->codigo,
                    'bodega'   => $bulto->pallet->bodega?->codigo,
                    'lugar'    => $bulto->pallet->ubicacion?->codigo ?? $bulto->pallet->referencia_ubicacion,
                    'completo' => $completo,
                    'lineas'   => $lineas->all(),
                ];
            })->filter(fn (array $b) => $b['lineas'] !== [])->values();

            if ($filas->isEmpty()) {
                continue;
            }

            $resultado[] = [
                'id'            => $bl->id,
                'numero_bl'     => $bl->numero_bl,
                'fecha_ingreso' => $bl->fecha_ingreso->format('d/m/Y'),
                'dias'          => (int) CarbonImmutable::parse($bl->fecha_ingreso->toDateString(), $hoy->getTimezone())->diffInDays($hoy, true),
                'estado'        => $bl->estado->value,
                'fifo'          => $filas->contains(fn (array $b) => collect($b['lineas'])->contains('fifo', true)),
                'bultos'        => $filas->all(),
            ];
        }

        return $resultado;
    }

    /** Orden con todo lo que muestran el detalle web y la lista de picking. */
    public function cargarDetalle(OrdenSalida $orden): OrdenSalida
    {
        return $orden->load([
            'cliente:id,nit,codigo_corto,razon_social',
            'usuario:id,nombre',
            'operario:id,nombre',
            'cierreAutorizadoPor:id,nombre',
            'detalles' => fn ($q) => $q->orderBy('bl_id')->orderBy('id'),
            'detalles.bl:id,numero_bl,fecha_ingreso',
            'detalles.bultoDetalle:id,bulto_id,producto_id,serializado',
            'detalles.bultoDetalle.producto:id,sku,descripcion,unidad_medida',
            'detalles.bultoDetalle.bulto:id,codigo,pallet_id,estado',
            'detalles.bultoDetalle.bulto.pallet:id,codigo,bodega_id,ubicacion_id,referencia_ubicacion',
            'detalles.bultoDetalle.bulto.pallet.bodega:id,codigo',
            'detalles.bultoDetalle.bulto.pallet.ubicacion:id,codigo',
            'detalles.seriales.serial:id,codigo',
        ]);
    }

    // ================================================================ generar

    /**
     * @param array{destinatario: string, fecha_estimada: string} $datos
     * @param list<array{tipo: string, bulto_id?: int, linea_id?: int, cantidad?: string, seriales?: list<int>}> $items
     */
    public function generar(Cliente $cliente, array $datos, array $items, User $usuario): OrdenSalida
    {
        if ($items === []) {
            throw new ReglaNegocioException(CodigoError::ORDEN_SIN_LINEAS);
        }

        if (CarbonImmutable::parse($datos['fecha_estimada'])->toDateString() < $this->hoy()->toDateString()) {
            throw new ReglaNegocioException(CodigoError::FECHA_ESTIMADA_INVALIDA, campo: 'fecha_estimada');
        }

        return DB::transaction(fn () => $this->generarEnTransaccion($cliente, $datos, $items, $usuario));
    }

    private function generarEnTransaccion(Cliente $cliente, array $datos, array $items, User $usuario): OrdenSalida
    {
        $cliente = Cliente::query()->whereKey($cliente->getKey())->firstOrFail();

        if (! $cliente->estaActivo()) {
            throw new ReglaNegocioException(CodigoError::CLIENTE_INACTIVO, datos: ['cliente' => $cliente->razon_social]);
        }

        // ---- 1. Qué toca el carrito
        $bultoIds = [];
        $lineaIds = [];
        $serialIds = [];

        foreach ($items as $item) {
            match ($item['tipo']) {
                'COMPLETO' => $bultoIds[] = (int) $item['bulto_id'],
                'PARCIAL'  => $lineaIds[] = (int) $item['linea_id'],
                'SERIAL'   => [$lineaIds[] = (int) $item['linea_id'], array_push($serialIds, ...array_map('intval', $item['seriales']))],
            };
        }

        // ---- 2. Bloquear en orden: BL → líneas → bultos → seriales (mismo orden que legalización y aforo)
        $blIds = BultoDetalle::query()
            ->where(fn (Builder $q) => $q->whereIn('bulto_detalles.bulto_id', $bultoIds)->orWhereIn('bulto_detalles.id', $lineaIds))
            ->distinct()
            ->pluck('bulto_detalles.bl_id');

        $bls = Bl::query()->whereIn('id', $blIds)->orderBy('id')->lockForUpdate()->get()->keyBy('id');

        $lineas = BultoDetalle::query()
            ->where(fn (Builder $q) => $q->whereIn('bulto_detalles.bulto_id', $bultoIds)->orWhereIn('bulto_detalles.id', $lineaIds))
            ->with('producto:id,sku,unidad_medida')
            ->orderBy('bulto_detalles.id')
            ->lockForUpdate()
            ->get()
            ->keyBy('id');

        foreach (array_unique($lineaIds) as $id) {
            $lineas->has($id) || throw new ReglaNegocioException(CodigoError::CODIGO_NO_ENCONTRADO, 'Alguna de las líneas del carrito no existe.');
        }

        $bultos = Bulto::query()
            ->whereIn('id', $lineas->pluck('bulto_id')->merge($bultoIds)->unique()->values())
            ->with('pallet:id,codigo,estado,bodega_id')
            ->orderBy('id')
            ->lockForUpdate()
            ->get()
            ->keyBy('id');

        foreach (array_unique($bultoIds) as $id) {
            $bultos->has($id) || throw new ReglaNegocioException(CodigoError::CODIGO_NO_ENCONTRADO, 'Alguno de los bultos del carrito no existe.');
        }

        foreach ($bultos as $bulto) {
            $bl = $bls[$bulto->bl_id];

            if ((int) $bl->cliente_id !== (int) $cliente->id) {
                throw new ReglaNegocioException(CodigoError::ORDEN_OTRO_CLIENTE, "{$bulto->codigo}: ".CodigoError::ORDEN_OTRO_CLIENTE->mensaje(), ['bulto' => $bulto->codigo]);
            }
            if (! in_array($bl->estado, self::BL_DESPACHABLE, true)) {
                throw new ReglaNegocioException(CodigoError::BL_ESTADO_INVALIDO, "BL {$bl->numero_bl}: solo sale mercancía de un BL RECIBIDO o DESPACHADO_PARCIAL.", ['bl' => $bl->numero_bl]);
            }
            if ($motivo = self::motivoBloqueo($bulto)) {
                throw new ReglaNegocioException($motivo, "{$bulto->codigo}: {$motivo->mensaje()}", ['bulto' => $bulto->codigo]);
            }
        }

        foreach ($lineas as $linea) {
            $linea->setRelation('bulto', $bultos[$linea->bulto_id]);
            $linea->setRelation('bl', $bls[$linea->bl_id]);
        }

        $serialIds = array_values(array_unique($serialIds));
        $completas = $lineas->filter(fn (BultoDetalle $l) => $l->serializado && in_array($l->bulto_id, $bultoIds, true))->keys()->all();

        $seriales = Serial::query()
            ->where(fn (Builder $q) => $q->whereIn('id', $serialIds)->orWhereIn('bulto_detalle_id', $completas))
            ->orderBy('id')
            ->lockForUpdate()
            ->get()
            ->keyBy('id');

        foreach ($serialIds as $id) {
            $seriales->has($id) || throw new ReglaNegocioException(CodigoError::CODIGO_NO_ENCONTRADO, 'Alguno de los seriales del carrito no existe.');
        }

        // ---- 3. Una fila por línea (unique orden + línea): COMPLETO se expande a todas las líneas del bulto
        /** @var array<int, array{tipo: TipoLineaSalida, cantidad: ?string, seriales: list<int>}> $porLinea */
        $porLinea = [];
        $tomar = function (BultoDetalle $linea, TipoLineaSalida $tipo, ?string $cantidad, array $ids) use (&$porLinea): void {
            if (isset($porLinea[$linea->id])) {
                throw new ReglaNegocioException(CodigoError::ORDEN_LINEA_REPETIDA, $this->prefijo($linea).CodigoError::ORDEN_LINEA_REPETIDA->mensaje(), ['linea' => $linea->id]);
            }

            $porLinea[$linea->id] = ['tipo' => $tipo, 'cantidad' => $cantidad, 'seriales' => $ids];
        };

        foreach ($items as $item) {
            if ($item['tipo'] === 'COMPLETO') {
                foreach ($lineas->where('bulto_id', (int) $item['bulto_id']) as $linea) {
                    $ids = $linea->serializado ? $seriales->where('bulto_detalle_id', $linea->id)->keys()->all() : [];
                    $tomar($linea, TipoLineaSalida::COMPLETO, null, $ids);
                }

                continue;
            }

            $linea = $lineas[(int) $item['linea_id']];

            if ($item['tipo'] === 'PARCIAL') {
                $tomar($linea, TipoLineaSalida::PARCIAL, (string) $item['cantidad'], []);
            } else {
                $ids = array_values(array_unique(array_map('intval', $item['seriales'])));
                $tomar($linea, TipoLineaSalida::SERIAL, (string) count($ids), $ids);
            }
        }

        // ---- 4. Crear la orden, sus líneas y las reservas (O9)
        $orden = OrdenSalida::create([
            'consecutivo'    => $this->consecutivos->ordenSalida(),
            'cliente_id'     => $cliente->id,
            'destinatario'   => trim($datos['destinatario']),
            'fecha_estimada' => $datos['fecha_estimada'],
            'usuario_id'     => $usuario->getKey(),
        ]);

        $unidades = 0;
        $totalSeriales = 0;

        foreach ($porLinea as $lineaId => $seleccion) {
            $linea = $lineas[$lineaId];
            $tipo = $seleccion['tipo'];
            $ids = $seleccion['seriales'];

            if ($ids !== [] || ($linea->serializado && $tipo === TipoLineaSalida::COMPLETO)) {
                $this->exigirSeriales($linea, $tipo, $ids, $seriales);
            }

            $detalle = $this->conContexto($linea, fn () => $orden->agregarLinea($linea, $tipo, $seleccion['cantidad']));
            $detalle->save();

            $cantidad = $detalle->cantidad_solicitada;

            $this->conContexto($linea, fn () => $linea->reservar($cantidad));
            $linea->save();
            $this->movimientos->reservar($linea, (int) $linea->bulto->pallet->bodega_id, $cantidad);

            if ($ids !== []) {
                Serial::query()->whereIn('id', $ids)->update(['estado' => EstadoSerial::RESERVADO->value, 'updated_at' => now()]);

                foreach (array_chunk($ids, 500) as $lote) {
                    OrdenSalidaSerial::insert(array_map(fn (int $id) => [
                        'orden_salida_detalle_id' => $detalle->id,
                        'serial_id'               => $id,
                        'confirmado'              => false,
                        'created_at'              => now(),
                        'updated_at'              => now(),
                    ], $lote));
                }

                $totalSeriales += count($ids);
            }

            $unidades += Milesimas::de($cantidad);
        }

        activity('salida')->performedOn($orden)->causedBy($usuario)
            ->withProperties([
                'consecutivo'  => $orden->consecutivo,
                'cliente'      => $cliente->codigo_corto,
                'destinatario' => $orden->destinatario,
                'bls'          => $lineas->whereIn('id', array_keys($porLinea))->map(fn (BultoDetalle $l) => $l->bl->numero_bl)->unique()->values()->all(),
                'lineas'       => count($porLinea),
                'unidades'     => Milesimas::texto($unidades),
                'seriales'     => $totalSeriales,
                'ip'           => request()->ip(),
            ])
            ->log('orden de salida creada');

        return $orden;
    }

    // ================================================================ anular

    /** O11: solo PENDIENTE_PICKING y sin nada confirmado. Libera línea, seriales y existencias. */
    public function anular(OrdenSalida $orden, ?string $motivo, User $usuario): OrdenSalida
    {
        return DB::transaction(function () use ($orden, $motivo, $usuario) {
            $orden = OrdenSalida::query()->whereKey($orden->getKey())->lockForUpdate()->firstOrFail();

            $orden->anular($motivo);

            $detalles = $orden->detalles()->orderBy('id')->get();
            $this->liberarReservas($detalles, $detalles->mapWithKeys(fn (OrdenSalidaDetalle $d) => [$d->id => $d->cantidad_solicitada])->all());

            $orden->save();

            activity('salida')->performedOn($orden)->causedBy($usuario)
                ->withProperties([
                    'consecutivo' => $orden->consecutivo,
                    'motivo'      => $orden->motivo_anulacion,
                    'lineas'      => $detalles->count(),
                    'ip'          => request()->ip(),
                ])
                ->log('orden de salida anulada');

            return $orden;
        });
    }

    /**
     * Libera la reserva de cada línea por la cantidad indicada (anular: lo solicitado; cierre parcial, P9: lo no recogido).
     * Los seriales no confirmados vuelven a DISPONIBLE. La usará también PickingService.
     *
     * @param Collection<int, OrdenSalidaDetalle> $detalles
     * @param array<int, string> $cantidades  detalle_id => cantidad a liberar
     */
    public function liberarReservas(Collection $detalles, array $cantidades): void
    {
        $lineas = BultoDetalle::query()
            ->whereIn('bulto_detalles.id', $detalles->pluck('bulto_detalle_id'))
            ->with('bulto.pallet:id,bodega_id')
            ->orderBy('bulto_detalles.id')
            ->lockForUpdate()
            ->get()
            ->keyBy('id');

        foreach ($detalles as $detalle) {
            $cantidad = $cantidades[$detalle->id] ?? '0';

            if (Milesimas::de($cantidad) <= 0) {
                continue;
            }

            $linea = $lineas[$detalle->bulto_detalle_id];
            $linea->liberarReserva($cantidad);
            $linea->save();
            $this->movimientos->liberarReserva($linea, (int) $linea->bulto->pallet->bodega_id, $cantidad);
        }

        $serialIds = OrdenSalidaSerial::query()
            ->whereIn('orden_salida_detalle_id', $detalles->pluck('id'))
            ->where('confirmado', false)
            ->pluck('serial_id');

        if ($serialIds->isNotEmpty()) {
            Serial::query()
                ->whereIn('id', $serialIds)
                ->where('estado', EstadoSerial::RESERVADO->value)
                ->update(['estado' => EstadoSerial::DISPONIBLE->value, 'updated_at' => now()]);
        }
    }

    // ================================================================ apoyo

    /**
     * SERIAL: los elegidos son de la línea, LEGALIZADOS y DISPONIBLES.
     * COMPLETO en línea serializada: todos sus seriales, y tantos como unidades (O4).
     *
     * @param list<int> $ids
     * @param Collection<int, Serial> $seriales
     */
    private function exigirSeriales(BultoDetalle $linea, TipoLineaSalida $tipo, array $ids, Collection $seriales): void
    {
        foreach ($ids as $id) {
            $serial = $seriales[$id];
            $datos = ['linea' => $linea->id, 'serial' => $serial->codigo];

            if ((int) $serial->bulto_detalle_id !== (int) $linea->id) {
                throw new ReglaNegocioException(CodigoError::SERIAL_OTRA_LINEA, $this->prefijo($linea)."{$serial->codigo}: ".CodigoError::SERIAL_OTRA_LINEA->mensaje(), $datos);
            }
            if ($serial->estado_legal !== EstadoLegalSerial::LEGALIZADO || $serial->estado !== EstadoSerial::DISPONIBLE) {
                $codigo = $tipo === TipoLineaSalida::COMPLETO ? CodigoError::BULTO_NO_COMPLETO : CodigoError::SERIAL_NO_DISPONIBLE;

                throw new ReglaNegocioException($codigo, $this->prefijo($linea)."{$serial->codigo}: ".$codigo->mensaje(), $datos);
            }
        }

        if ($tipo === TipoLineaSalida::COMPLETO && count($ids) * 1000 !== Milesimas::de($linea->cantidad_recibida)) {
            throw new ReglaNegocioException(CodigoError::BULTO_NO_COMPLETO, $this->prefijo($linea).CodigoError::BULTO_NO_COMPLETO->mensaje(), ['linea' => $linea->id]);
        }
    }

    private function blDespachable(Builder $q): Builder
    {
        return $q->whereIn('bls.estado', array_map(fn (EstadoBl $e) => $e->value, self::BL_DESPACHABLE));
    }

    private function bultoDespachable(Builder $q): Builder
    {
        return $q->whereNotIn('bultos.estado', array_map(fn (EstadoBulto $e) => $e->value, self::BULTO_NO_DESPACHABLE))
            ->whereHas('pallet', fn (Builder $p) => $p->where('pallets.estado', EstadoPallet::UBICADO->value)->whereNotNull('pallets.bodega_id'));
    }

    /** disponible = legalizada − reservada − despachada > 0. Sirve para whereHas (Builder) y para with (Relation). */
    private function lineaDisponible($q)
    {
        return $q->whereRaw('bulto_detalles.cantidad_legalizada - bulto_detalles.cantidad_reservada - bulto_detalles.cantidad_despachada > 0');
    }

    private function hoy(): CarbonImmutable
    {
        return CarbonImmutable::now(config('kosmos.zona_horaria', 'America/Bogota'))->startOfDay();
    }

    private function prefijo(BultoDetalle $linea): string
    {
        return "{$linea->bulto->codigo} · {$linea->producto->sku}: ";
    }

    /** Las reglas del dominio no conocen el bulto: se antepone "BUL-… · SKU:" al mensaje para el usuario. */
    private function conContexto(BultoDetalle $linea, Closure $accion): mixed
    {
        try {
            return $accion();
        } catch (ReglaNegocioException $e) {
            throw new ReglaNegocioException($e->codigo, $this->prefijo($linea).$e->getMessage(), $e->datos, $e->campo);
        }
    }
}
