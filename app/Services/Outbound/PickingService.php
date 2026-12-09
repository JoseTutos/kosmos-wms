<?php

namespace App\Services\Outbound;

use App\Enums\CodigoError;
use App\Enums\EstadoBulto;
use App\Enums\EstadoOrdenSalida;
use App\Enums\EstadoPallet;
use App\Enums\EstadoSerial;
use App\Enums\TipoLineaSalida;
use App\Exceptions\ReglaNegocioException;
use App\Models\Bl;
use App\Models\Bulto;
use App\Models\BultoDetalle;
use App\Models\OrdenSalida;
use App\Models\OrdenSalidaDetalle;
use App\Models\OrdenSalidaSerial;
use App\Models\Pallet;
use App\Models\Serial;
use App\Models\User;
use App\Services\Nucleo\MovimientoService;
use App\Services\Nucleo\OcupacionService;
use App\Support\Milesimas;
use Closure;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Throwable;

/**
 * CUS-014 Picking, descuento y despacho (P1–P10, P13, P14).
 *
 *   Operario (app)    tomar → recorrer la ruta (P4) → escanear PLT / BUL / serial (P5) → confirmar cantidades (P6) → finalizar (P7)
 *   Supervisor (web)  liberar (P3) · devolver líneas a picking (P10) · cierre parcial con motivo (P9)
 *
 * - "El escaneo es la confirmación": solo cuenta lo que el servidor confirmó (EX-02). La API exige Idempotency-Key (D13).
 * - Bloqueos en el mismo orden que el resto del sistema: orden → líneas de la orden → BL → líneas de bulto → bultos → pallets → seriales.
 * - El despacho es irreversible (RS-69): se corrige con un ajuste (CUS-019).
 * - La Nota de Entrega (P11) se emite dentro de la misma transacción del despacho; si algo falla, se borra el archivo.
 */
final class PickingService
{
    public function __construct(
        private readonly MovimientoService $movimientos,
        private readonly OcupacionService $ocupacion,
        private readonly OrdenSalidaService $ordenes,
        private readonly NotaEntregaService $notas,
    ) {}

    // ================================================================ consulta

    /** P2: lo que ve el operario: las PENDIENTE_PICKING y las EN_PICKING que son suyas. */
    public function pendientes(User $operario): Builder
    {
        return OrdenSalida::query()
            ->where(fn (Builder $q) => $q
                ->where('ordenes_salida.estado', EstadoOrdenSalida::PENDIENTE_PICKING->value)
                ->orWhere(fn (Builder $w) => $w
                    ->where('ordenes_salida.estado', EstadoOrdenSalida::EN_PICKING->value)
                    ->where('ordenes_salida.operario_id', $operario->getKey())))
            ->with('cliente:id,codigo_corto,razon_social', 'operario:id,nombre')
            ->withCount([
                'detalles',
                'detalles as completas_count' => fn ($q) => $q->whereColumn('cantidad_confirmada', 'cantidad_solicitada'),
            ])
            ->orderByRaw("CASE WHEN ordenes_salida.estado = 'EN_PICKING' THEN 0 ELSE 1 END")
            ->orderBy('ordenes_salida.fecha_estimada')
            ->orderBy('ordenes_salida.id');
    }

    /** La app puede ver una orden que está libre o que es suya. */
    public function exigirVisible(OrdenSalida $orden, User $operario): void
    {
        if (! $orden->estado->reservaMercancia()) {
            throw new ReglaNegocioException(CodigoError::ORDEN_ESTADO_INVALIDO, datos: ['orden' => $orden->consecutivo, 'estado' => $orden->estado->value]);
        }

        if ($orden->estado === EstadoOrdenSalida::EN_PICKING && (int) $orden->operario_id !== (int) $operario->getKey()) {
            throw new ReglaNegocioException(CodigoError::ORDEN_TOMADA, datos: ['orden' => $orden->consecutivo]);
        }
    }

    /** Todo lo que pintan la app, la web, la Nota y la lista de picking. */
    public static function cargar(OrdenSalida $orden): OrdenSalida
    {
        return $orden->load([
            'cliente:id,nit,codigo_corto,razon_social',
            'usuario:id,nombre',
            'operario:id,nombre',
            'cierreAutorizadoPor:id,nombre',
            'detalles' => fn ($q) => $q->orderBy('id'),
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

    /**
     * P4: tarjetas por BL; dentro de cada una, las líneas en el orden en que se recorre la bodega
     * (bodega → ubicación o referencia → pallet → bulto → línea). Requiere cargar().
     *
     * @return Collection<int, array{bl: Bl, detalles: Collection<int, OrdenSalidaDetalle>}>
     */
    public static function ruta(OrdenSalida $orden): Collection
    {
        return $orden->detalles
            ->groupBy('bl_id')
            ->map(fn (Collection $detalles) => [
                'bl'       => $detalles->first()->bl,
                'detalles' => $detalles->sortBy(fn (OrdenSalidaDetalle $d) => self::claveRuta($d))->values(),
            ])
            ->sortBy(fn (array $tarjeta) => self::claveRuta($tarjeta['detalles']->first()))
            ->values();
    }

    public static function claveRuta(OrdenSalidaDetalle $d): string
    {
        $pallet = $d->bultoDetalle?->bulto?->pallet;

        return implode('|', [
            $pallet?->bodega?->codigo ?? '~',
            $pallet?->ubicacion?->codigo ?? $pallet?->referencia_ubicacion ?? '~',
            $pallet?->codigo ?? '~',
            $d->bultoDetalle?->bulto?->codigo ?? '~',
            str_pad((string) $d->id, 12, '0', STR_PAD_LEFT),
        ]);
    }

    /** @return array{lineas_total: int, lineas_completas: int, lineas_cortas: int, puede_finalizar: bool} */
    public function avance(OrdenSalida $orden): array
    {
        $detalles = $orden->detalles()->get(['id', 'cantidad_solicitada', 'cantidad_confirmada', 'confirmada']);
        $completas = $detalles->filter->estaCompleta()->count();

        return [
            'lineas_total'     => $detalles->count(),
            'lineas_completas' => $completas,
            'lineas_cortas'    => $detalles->filter->estaCorta()->count(),
            'puede_finalizar'  => $detalles->isNotEmpty() && $completas === $detalles->count(),
        ];
    }

    // ================================================================ operario (API)

    /** P2: un operario por orden. */
    public function tomar(OrdenSalida $orden, User $operario): OrdenSalida
    {
        return DB::transaction(function () use ($orden, $operario) {
            $orden = $this->bloquear($orden);
            $yaEraSuya = $orden->estado === EstadoOrdenSalida::EN_PICKING;

            $orden->tomar($operario);
            $orden->save();

            if (! $yaEraSuya) {
                $this->bitacora($orden, $operario, 'orden de salida tomada', []);
            }

            return $orden;
        });
    }

    /**
     * P5. PLT: confirma de una vez si todos sus bultos salen COMPLETOS en esta orden; si no, PALLET_MIXTO con la lista (FA-01).
     *     BUL: COMPLETO confirma todas sus líneas y seriales; PARCIAL o SERIAL devuelven las líneas para que el operario siga.
     *     Serial: confirma ese serial; la línea queda completa cuando están todos.
     *
     * @return array{resultado: string, tipo: string, codigo: string, mensaje: string, detalles: Collection<int, OrdenSalidaDetalle>}
     */
    public function escanear(OrdenSalida $orden, string $codigo, User $operario): array
    {
        $codigo = mb_strtoupper(trim($codigo));

        return DB::transaction(function () use ($orden, $codigo, $operario) {
            $orden = $this->bloquear($orden);
            $orden->exigirOperario($operario);

            if ($pallet = Pallet::query()->where('codigo', $codigo)->first()) {
                return $this->escanearPallet($orden, $pallet);
            }

            if ($bulto = Bulto::query()->where('codigo', $codigo)->first()) {
                return $this->escanearBulto($orden, $bulto);
            }

            if ($serial = Serial::query()->where('codigo', $codigo)->first()) {
                return $this->escanearSerial($orden, $serial);
            }

            throw new ReglaNegocioException(CodigoError::ESCANEO_NO_EN_ORDEN, "El código {$codigo} no existe en Kosmos.", ['codigo' => $codigo]);
        });
    }

    /** P5, P6: cantidad de una línea PARCIAL (puede ser menor; se corrige confirmando de nuevo). */
    public function confirmarCantidad(OrdenSalida $orden, int $detalleId, string $cantidad, User $operario): OrdenSalidaDetalle
    {
        return DB::transaction(function () use ($orden, $detalleId, $cantidad, $operario) {
            $orden = $this->bloquear($orden);
            $orden->exigirOperario($operario);

            $detalle = $orden->detalles()->whereKey($detalleId)->lockForUpdate()->first()
                ?? throw new ReglaNegocioException(CodigoError::ESCANEO_NO_EN_ORDEN, 'La línea no pertenece a esta orden.', ['detalle_id' => $detalleId]);

            $detalle->confirmarCantidad($cantidad);
            $detalle->save();

            return $detalle;
        });
    }

    /** P7: el operario finaliza con todo confirmado. Emite la Nota de Entrega (P11). */
    public function finalizar(OrdenSalida $orden, User $operario): OrdenSalida
    {
        return $this->conNota(function (Closure $emitirNota) use ($orden, $operario) {
            $orden = $this->bloquear($orden);
            $orden->exigirOperario($operario);

            $orden->finalizar();
            $resumen = $this->despachar($orden, $operario);
            $orden->save();
            $emitirNota($orden);

            $this->bitacora($orden, $operario, 'orden de salida despachada', $resumen + ['nota' => $orden->nota_entrega_path]);

            return $orden;
        });
    }

    // ================================================================ supervisor (web)

    /** P3: vuelve a PENDIENTE_PICKING sin dueño; conserva el avance. */
    public function liberar(OrdenSalida $orden, User $supervisor): OrdenSalida
    {
        return DB::transaction(function () use ($orden, $supervisor) {
            $orden = $this->bloquear($orden);
            $anterior = $orden->liberar();
            $orden->save();

            $this->bitacora($orden, $supervisor, 'orden de salida liberada', ['operario_anterior_id' => $anterior]);

            return $orden;
        });
    }

    /**
     * P10: las líneas elegidas vuelven a pendiente (cantidad confirmada 0 y seriales sin confirmar).
     *
     * @param list<int> $detalleIds
     */
    public function devolver(OrdenSalida $orden, array $detalleIds, User $supervisor): OrdenSalida
    {
        return DB::transaction(function () use ($orden, $detalleIds, $supervisor) {
            $orden = $this->bloquear($orden);

            if (! $orden->estado->reservaMercancia()) {
                throw new ReglaNegocioException(CodigoError::ORDEN_ESTADO_INVALIDO, datos: ['orden' => $orden->consecutivo]);
            }

            $detalles = $orden->detalles()->whereKey($detalleIds)->orderBy('id')->lockForUpdate()->get();

            if ($detalles->count() !== count(array_unique($detalleIds))) {
                throw new ReglaNegocioException(CodigoError::ESCANEO_NO_EN_ORDEN, 'Alguna de las líneas elegidas no pertenece a esta orden.');
            }

            foreach ($detalles as $detalle) {
                $detalle->devolver();
                $detalle->save();
            }

            OrdenSalidaSerial::query()
                ->whereIn('orden_salida_detalle_id', $detalles->pluck('id'))
                ->where('confirmado', true)
                ->update(['confirmado' => false, 'updated_at' => now()]);

            $this->bitacora($orden, $supervisor, 'líneas devueltas a picking', ['detalles' => $detalles->pluck('id')->all()]);

            return $orden;
        });
    }

    /** P9: finaliza con lo confirmado y libera la reserva de lo no recogido. Emite la Nota (solicitado frente a despachado). */
    public function cierreParcial(OrdenSalida $orden, ?string $motivo, User $supervisor): OrdenSalida
    {
        return $this->conNota(function (Closure $emitirNota) use ($orden, $motivo, $supervisor) {
            $orden = $this->bloquear($orden);

            $orden->cerrarParcial($motivo, $supervisor);
            $resumen = $this->despachar($orden, $supervisor);
            $orden->save();
            $emitirNota($orden);

            $this->bitacora($orden, $supervisor, 'orden de salida con cierre parcial', $resumen + [
                'motivo' => $orden->motivo_cierre_parcial, 'nota' => $orden->nota_entrega_path,
            ]);

            return $orden;
        });
    }

    /**
     * P11: la transacción del despacho y la Nota van juntas. Si algo falla después de escribir el PDF
     * (o en el commit), se borra el archivo: no queda una Nota sin despacho ni un despacho sin Nota.
     *
     * @param Closure(Closure(OrdenSalida): void): OrdenSalida $trabajo
     */
    private function conNota(Closure $trabajo): OrdenSalida
    {
        $ruta = null;

        try {
            // Closure normal (no fn): una arrow function copia $ruta por valor y el catch no vería la ruta escrita.
            return DB::transaction(function () use ($trabajo, &$ruta) {
                return $trabajo(function (OrdenSalida $orden) use (&$ruta) {
                    $ruta = $this->notas->generar($orden);
                    $orden->nota_entrega_path = $ruta;
                    $orden->save();
                });
            });
        } catch (Throwable $e) {
            if ($ruta !== null) {
                $this->notas->borrar($ruta);
            }

            throw $e;
        }
    }

    // ================================================================ escaneo

    private function escanearPallet(OrdenSalida $orden, Pallet $pallet): array
    {
        $detalles = $this->detallesDe($orden, fn (Builder $q) => $q->where('bultos.pallet_id', $pallet->id));

        if ($detalles->isEmpty()) {
            $this->noEstaEnLaOrden($pallet->codigo, $pallet->estado === EstadoPallet::DESPACHADO);
        }

        $bultosEnOrden = $detalles->pluck('bultoDetalle.bulto_id')->unique();
        $quedanEnPallet = $pallet->bultos()
            ->whereNotIn('estado', [EstadoBulto::ANULADO->value, EstadoBulto::DESPACHADO->value])
            ->pluck('id');

        $todoCompleto = $detalles->every(fn (OrdenSalidaDetalle $d) => $d->tipo_linea === TipoLineaSalida::COMPLETO)
            && $quedanEnPallet->diff($bultosEnOrden)->isEmpty();

        if (! $todoCompleto) {
            $codigos = $detalles->pluck('bultoDetalle.bulto.codigo')->unique()->sort()->values()->all();

            throw new ReglaNegocioException(CodigoError::PALLET_MIXTO, datos: ['pallet' => $pallet->codigo, 'bultos' => $codigos]);
        }

        return $this->confirmarCompletos($detalles, 'PALLET', $pallet->codigo);
    }

    private function escanearBulto(OrdenSalida $orden, Bulto $bulto): array
    {
        $detalles = $this->detallesDe($orden, fn (Builder $q) => $q->where('bultos.id', $bulto->id));

        if ($detalles->isEmpty()) {
            $this->noEstaEnLaOrden($bulto->codigo, $bulto->estado === EstadoBulto::DESPACHADO);
        }

        if ($detalles->every(fn (OrdenSalidaDetalle $d) => $d->tipo_linea === TipoLineaSalida::COMPLETO)) {
            return $this->confirmarCompletos($detalles, 'BULTO', $bulto->codigo);
        }

        // PARCIAL / SERIAL: la app muestra las líneas; el operario confirma la cantidad o escanea los seriales.
        return [
            'resultado' => 'SELECCIONAR',
            'tipo'      => 'BULTO',
            'codigo'    => $bulto->codigo,
            'mensaje'   => "{$bulto->codigo}: confirme la cantidad o escanee los seriales de cada línea.",
            'detalles'  => $detalles,
        ];
    }

    private function escanearSerial(OrdenSalida $orden, Serial $serial): array
    {
        $fila = OrdenSalidaSerial::query()
            ->where('serial_id', $serial->id)
            ->whereIn('orden_salida_detalle_id', $orden->detalles()->select('id'))
            ->lockForUpdate()
            ->first();

        if (! $fila) {
            $this->noEstaEnLaOrden($serial->codigo, $serial->estado === EstadoSerial::DESPACHADO);
        }

        $detalle = OrdenSalidaDetalle::query()->whereKey($fila->orden_salida_detalle_id)->lockForUpdate()->firstOrFail();

        if ($detalle->tipo_linea === TipoLineaSalida::COMPLETO) {
            $codigoBulto = $detalle->bultoDetalle->bulto->codigo;

            throw new ReglaNegocioException(CodigoError::LINEA_TIPO_INVALIDO, "El serial {$serial->codigo} sale con el bulto completo: escanee el bulto {$codigoBulto}.", [
                'serial' => $serial->codigo, 'bulto' => $codigoBulto,
            ]);
        }

        $fila->confirmar();
        $fila->save();
        $detalle->confirmarSerial();
        $detalle->save();

        return [
            'resultado' => 'CONFIRMADO',
            'tipo'      => 'SERIAL',
            'codigo'    => $serial->codigo,
            'mensaje'   => "Serial {$serial->codigo} confirmado.",
            'detalles'  => collect([$detalle]),
        ];
    }

    /** @param Collection<int, OrdenSalidaDetalle> $detalles */
    private function confirmarCompletos(Collection $detalles, string $tipo, string $codigo): array
    {
        $pendientes = $detalles->reject->confirmada;

        if ($pendientes->isEmpty()) {
            throw new ReglaNegocioException(CodigoError::ESCANEO_YA_CONFIRMADO, "{$codigo}: ".CodigoError::ESCANEO_YA_CONFIRMADO->mensaje(), ['codigo' => $codigo]);
        }

        foreach ($pendientes as $detalle) {
            $detalle->confirmarCompleto();
            $detalle->save();
        }

        // Un COMPLETO serializado lleva sus seriales sin escanearlos uno por uno.
        OrdenSalidaSerial::query()
            ->whereIn('orden_salida_detalle_id', $pendientes->pluck('id'))
            ->update(['confirmado' => true, 'updated_at' => now()]);

        $bultos = $detalles->pluck('bultoDetalle.bulto.codigo')->unique()->count();

        return [
            'resultado' => 'CONFIRMADO',
            'tipo'      => $tipo,
            'codigo'    => $codigo,
            'mensaje'   => $tipo === 'PALLET' ? "{$codigo} confirmado: {$bultos} bulto(s) completos." : "{$codigo} confirmado completo.",
            'detalles'  => $detalles,
        ];
    }

    /** Líneas de la orden que cumplen el filtro sobre el bulto, bloqueadas. */
    private function detallesDe(OrdenSalida $orden, Closure $filtroBulto): Collection
    {
        return $orden->detalles()
            ->whereHas('bultoDetalle.bulto', $filtroBulto)
            ->with('bultoDetalle:id,bulto_id,producto_id', 'bultoDetalle.bulto:id,codigo,pallet_id,estado', 'bultoDetalle.producto:id,sku,descripcion,unidad_medida')
            ->orderBy('id')
            ->lockForUpdate()
            ->get();
    }

    private function noEstaEnLaOrden(string $codigo, bool $despachado): never
    {
        $error = $despachado ? CodigoError::ESCANEO_YA_DESPACHADO : CodigoError::ESCANEO_NO_EN_ORDEN;

        throw new ReglaNegocioException($error, "{$codigo}: {$error->mensaje()}", ['codigo' => $codigo]);
    }

    // ================================================================ despacho (P7, P8, P9)

    /**
     * Despacha lo confirmado de cada línea y libera la reserva de lo no recogido.
     * Por BL: DESPACHO en el kardex (−q LEGALIZADA en la bodega del pallet, ref = OS), existencias, estados físicos,
     * ocupación y saldo del BL. Todo en la transacción del llamador.
     *
     * @return array{bls: list<string>, lineas: int, unidades: string, seriales: int}
     */
    private function despachar(OrdenSalida $orden, User $usuario): array
    {
        $detalles = $orden->detalles()->orderBy('id')->lockForUpdate()->get();

        $bls = Bl::query()->whereIn('id', $detalles->pluck('bl_id')->unique())->orderBy('id')->lockForUpdate()->get()->keyBy('id');

        $lineas = BultoDetalle::query()
            ->whereIn('bulto_detalles.id', $detalles->pluck('bulto_detalle_id'))
            ->orderBy('bulto_detalles.id')
            ->lockForUpdate()
            ->get()
            ->keyBy('id');

        $bultos = Bulto::query()->whereIn('id', $lineas->pluck('bulto_id')->unique())->orderBy('id')->lockForUpdate()->get()->keyBy('id');
        $pallets = Pallet::query()->whereIn('id', $bultos->pluck('pallet_id')->filter()->unique())->orderBy('id')->lockForUpdate()->get()->keyBy('id');

        $despachados = [];
        $pendientes = [];
        $unidades = 0;

        foreach ($detalles as $detalle) {
            $pendientes[$detalle->id] = $detalle->pendiente;
            $cantidad = $detalle->registrarDespacho();
            $detalle->save();

            if (Milesimas::de($cantidad) <= 0) {
                continue;
            }

            $linea = $lineas[$detalle->bulto_detalle_id];
            $linea->setRelation('bl', $bls[$linea->bl_id]);
            $pallet = $pallets[$bultos[$linea->bulto_id]->pallet_id];

            $linea->despachar($cantidad);
            $linea->save();
            $this->movimientos->despachar($linea, $cantidad, (int) $pallet->bodega_id, $usuario, $orden->consecutivo);

            $despachados[$linea->bulto_id] = true;
            $unidades += Milesimas::de($cantidad);
        }

        // Seriales confirmados: salen. Los no confirmados vuelven a DISPONIBLE con la liberación.
        $confirmados = OrdenSalidaSerial::query()
            ->whereIn('orden_salida_detalle_id', $detalles->pluck('id'))
            ->where('confirmado', true)
            ->pluck('serial_id');

        foreach (Serial::query()->whereIn('id', $confirmados)->orderBy('id')->lockForUpdate()->get() as $serial) {
            $serial->despachar();
            $serial->save();
        }

        // P9: lo no recogido se libera (en una orden completa no queda nada pendiente).
        $this->ordenes->liberarReservas($detalles, $pendientes);

        // P8: bulto sin saldo → DESPACHADO; pallet sin bultos → DESPACHADO (libera espacio).
        $bodegas = [];

        foreach (array_keys($despachados) as $bultoId) {
            $bulto = $bultos[$bultoId];
            $bulto->despachar();
            $bulto->save();
        }

        foreach ($bultos->only(array_keys($despachados))->pluck('pallet_id')->unique() as $palletId) {
            $pallet = $pallets[$palletId];

            if ($pallet->despachar()) {
                $pallet->save();
                $bodegas[$pallet->bodega_id] = true;
            }
        }

        foreach (array_keys($bodegas) as $bodegaId) {
            $this->ocupacion->recalcular($bodegaId);
        }

        foreach ($bls as $bl) {
            $bl->actualizarSaldo();
            $bl->save();
        }

        return [
            'bls'      => $bls->pluck('numero_bl')->values()->all(),
            'lineas'   => $detalles->filter(fn (OrdenSalidaDetalle $d) => Milesimas::de($d->cantidad_despachada) > 0)->count(),
            'unidades' => Milesimas::texto($unidades),
            'seriales' => $confirmados->count(),
        ];
    }

    // ================================================================ apoyo

    private function bloquear(OrdenSalida $orden): OrdenSalida
    {
        return OrdenSalida::query()->whereKey($orden->getKey())->lockForUpdate()->firstOrFail();
    }

    private function bitacora(OrdenSalida $orden, User $usuario, string $accion, array $datos): void
    {
        activity('salida')->performedOn($orden)->causedBy($usuario)
            ->withProperties(['consecutivo' => $orden->consecutivo, 'estado' => $orden->estado->value] + $datos + ['ip' => request()->ip()])
            ->log($accion);
    }
}
