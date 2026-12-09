<?php

namespace App\Services\Nucleo;

use App\Enums\CodigoError;
use App\Enums\EstadoLegal;
use App\Exceptions\ReglaNegocioException;
use App\Models\BultoDetalle;
use App\Models\Existencia;
use App\Support\Milesimas;

/**
 * Único que escribe en existencias (tabla totalizada de la triada cliente–producto–bodega + BL, CUS-015).
 * Solo lo llama MovimientoService, dentro de la misma transacción que el movimiento.
 */
final class InventarioService
{
    /** Suma (o resta) milésimas al estado legal indicado. Bloquea la fila de existencia (FOR UPDATE). */
    public function aplicar(BultoDetalle $linea, int $bodegaId, EstadoLegal $estado, int $deltaMilesimas): Existencia
    {
        $linea->loadMissing('bl:id,cliente_id,numero_bl');

        $clave = [
            'cliente_id'  => $linea->bl->cliente_id,
            'producto_id' => $linea->producto_id,
            'bodega_id'   => $bodegaId,
            'bl_id'       => $linea->bl_id,
        ];

        // Crea la fila en 0 si no existe; ON CONFLICT DO NOTHING no aborta la transacción en PostgreSQL.
        Existencia::query()->insertOrIgnore($clave + ['created_at' => now(), 'updated_at' => now()]);

        $existencia = Existencia::query()->where($clave)->lockForUpdate()->firstOrFail();

        $columna = match ($estado) {
            EstadoLegal::CUARENTENA => 'cantidad_cuarentena',
            EstadoLegal::LEGALIZADA => 'cantidad_legalizada',
        };

        $nuevo = Milesimas::de($existencia->{$columna}) + $deltaMilesimas;
        $minimo = $columna === 'cantidad_legalizada' ? Milesimas::de($existencia->cantidad_reservada) : 0;

        if ($nuevo < $minimo) {
            throw new ReglaNegocioException(CodigoError::EXISTENCIA_INSUFICIENTE, datos: [
                'bl'          => $linea->bl->numero_bl,
                'bodega_id'   => $bodegaId,
                'estado'      => $estado->value,
                'disponible'  => Milesimas::texto(Milesimas::de($existencia->{$columna}) - $minimo),
                'solicitado'  => Milesimas::texto(-$deltaMilesimas),
            ]);
        }

        $existencia->{$columna} = Milesimas::texto($nuevo);
        $existencia->save();

        return $existencia;
    }

    /**
     * Módulo 4 (N1, RS-49): suma (reserva) o resta (libera) milésimas en cantidad_reservada.
     * Bloquea la fila (FOR UPDATE). La reservada nunca baja de 0 ni supera la legalizada.
     * No crea fila: sin existencia legalizada no hay qué reservar.
     */
    public function reservar(BultoDetalle $linea, int $bodegaId, int $deltaMilesimas): Existencia
    {
        $linea->loadMissing('bl:id,cliente_id,numero_bl');

        $existencia = Existencia::query()->where([
            'cliente_id'  => $linea->bl->cliente_id,
            'producto_id' => $linea->producto_id,
            'bodega_id'   => $bodegaId,
            'bl_id'       => $linea->bl_id,
        ])->lockForUpdate()->first();

        $reservada = $existencia ? Milesimas::de($existencia->cantidad_reservada) : 0;
        $legalizada = $existencia ? Milesimas::de($existencia->cantidad_legalizada) : 0;
        $nueva = $reservada + $deltaMilesimas;

        if ($existencia === null || $nueva < 0 || $nueva > $legalizada) {
            throw new ReglaNegocioException(CodigoError::EXISTENCIA_INSUFICIENTE, datos: [
                'bl'         => $linea->bl->numero_bl,
                'bodega_id'  => $bodegaId,
                'estado'     => 'RESERVADA',
                'disponible' => Milesimas::texto($deltaMilesimas >= 0 ? $legalizada - $reservada : $reservada),
                'solicitado' => Milesimas::texto(abs($deltaMilesimas)),
            ]);
        }

        $existencia->cantidad_reservada = Milesimas::texto($nueva);
        $existencia->save();

        return $existencia;
    }

}
