<?php

namespace App\Models;

use App\Enums\CodigoError;
use App\Exceptions\ReglaNegocioException;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Serial de una línea de la orden «orden_salida_seriales». Llave primaria compuesta
 * (orden_salida_detalle_id, serial_id): un mismo serial puede estar en una orden anulada y en otra nueva.
 * Nunca se busca con find(): se consulta por la línea o por el serial.
 */
class OrdenSalidaSerial extends Model
{
    protected $table = 'orden_salida_seriales';

    protected $primaryKey = 'serial_id';

    public $incrementing = false;

    protected $keyType = 'int';

    protected $fillable = ['orden_salida_detalle_id', 'serial_id'];

    protected $attributes = [
        'confirmado' => false,
    ];

    protected function casts(): array
    {
        return [
            'orden_salida_detalle_id' => 'integer',
            'serial_id'               => 'integer',
            'confirmado'              => 'boolean',
        ];
    }

    /** save() y delete() filtran por las dos columnas de la llave. */
    protected function setKeysForSaveQuery($query): Builder
    {
        return $query
            ->where('orden_salida_detalle_id', $this->getOriginal('orden_salida_detalle_id') ?? $this->orden_salida_detalle_id)
            ->where('serial_id', $this->getOriginal('serial_id') ?? $this->serial_id);
    }

    public function detalle(): BelongsTo
    {
        return $this->belongsTo(OrdenSalidaDetalle::class, 'orden_salida_detalle_id');
    }

    public function serial(): BelongsTo
    {
        return $this->belongsTo(Serial::class);
    }

    // ---------------- Dominio ----------------

    public function confirmar(): void
    {
        if ($this->confirmado) {
            throw new ReglaNegocioException(CodigoError::ESCANEO_YA_CONFIRMADO, datos: ['serial_id' => $this->serial_id]);
        }

        $this->confirmado = true;
    }

    /** P10: devolver a picking. */
    public function devolver(): void
    {
        $this->confirmado = false;
    }
}
