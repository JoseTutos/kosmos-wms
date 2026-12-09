<?php

namespace App\Http\Resources\Api\V1;

use App\Enums\TipoLineaSalida;
use App\Models\OrdenSalida;
use App\Models\OrdenSalidaDetalle;
use App\Models\OrdenSalidaSerial;
use App\Services\Outbound\PickingService;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * CUS-014 · contrato JSON de la orden para la app (P2, P4).
 * Listado: resumen con avance (withCount). Detalle (con detalles cargados por PickingService::cargar): tarjetas por BL en orden de ruta.
 *
 * @mixin OrdenSalida
 */
class OrdenSalidaResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $conDetalle = $this->relationLoaded('detalles');

        $total = $conDetalle ? $this->detalles->count() : (int) ($this->detalles_count ?? 0);
        $completas = $conDetalle ? $this->detalles->filter->estaCompleta()->count() : (int) ($this->completas_count ?? 0);

        return [
            'id'              => $this->id,
            'consecutivo'     => $this->consecutivo,
            'estado'          => $this->estado->value,
            'estado_etiqueta' => $this->estado->etiqueta(),
            'cliente'         => [
                'codigo_corto' => $this->cliente?->codigo_corto,
                'razon_social' => $this->cliente?->razon_social,
            ],
            'destinatario'    => $this->destinatario,
            'fecha_estimada'  => $this->fecha_estimada?->toDateString(),
            'operario'        => $this->operario ? ['id' => $this->operario->id, 'nombre' => $this->operario->nombre] : null,
            'tomada_at'       => $this->tomada_at?->toIso8601String(),
            'despachado_at'   => $this->despachado_at?->toIso8601String(),
            'nota_disponible' => filled($this->nota_entrega_path),
            'avance'          => [
                'lineas_total'     => $total,
                'lineas_completas' => $completas,
                'lineas_cortas'    => $conDetalle ? $this->detalles->filter->estaCorta()->count() : null,
                'puede_finalizar'  => $total > 0 && $completas === $total,
            ],
            'bls' => $this->when($conDetalle, fn () => PickingService::ruta($this->resource)->map(fn (array $tarjeta) => [
                'bl_id'            => $tarjeta['bl']->id,
                'numero_bl'        => $tarjeta['bl']->numero_bl,
                'lineas_total'     => $tarjeta['detalles']->count(),
                'lineas_completas' => $tarjeta['detalles']->filter->estaCompleta()->count(),
                'lineas'           => $tarjeta['detalles']->map(fn (OrdenSalidaDetalle $d) => self::linea($d))->values(),
            ])->values()),
        ];
    }

    /** Una línea con su lugar en la bodega y lo que falta (P4, P5). */
    public static function linea(OrdenSalidaDetalle $d): array
    {
        $linea = $d->bultoDetalle;
        $pallet = $linea?->bulto?->pallet;
        $seriales = $d->relationLoaded('seriales') ? $d->seriales : null;

        return [
            'id'                 => $d->id,
            'tipo'               => $d->tipo_linea->value,
            'bulto'              => $linea?->bulto?->codigo,
            'pallet'             => $pallet?->codigo,
            'bodega'             => $pallet?->bodega?->codigo,
            'ubicacion'          => $pallet?->ubicacion?->codigo ?? $pallet?->referencia_ubicacion,
            'sku'                => $linea?->producto?->sku,
            'descripcion'        => $linea?->producto?->descripcion,
            'unidad'             => $linea?->producto?->unidad_medida?->value,
            'solicitada'         => $d->cantidad_solicitada,
            'confirmada'         => $d->cantidad_confirmada,
            'pendiente'          => $d->pendiente,
            'completa'           => $d->estaCompleta(),
            'corta'              => $d->estaCorta(),
            // PARCIAL: la app precarga lo que falta; el operario corrige si encuentra menos (P6).
            'cantidad_sugerida'  => $d->tipo_linea === TipoLineaSalida::PARCIAL ? $d->cantidad_solicitada : null,
            'seriales'           => $seriales === null || $d->tipo_linea !== TipoLineaSalida::SERIAL ? null : $seriales->map(fn (OrdenSalidaSerial $s) => [
                'codigo'     => $s->serial?->codigo,
                'confirmado' => $s->confirmado,
            ])->values(),
            'seriales_total'     => $seriales?->count(),
        ];
    }
}
