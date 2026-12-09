<?php

namespace App\Models;

use App\Enums\CodigoError;
use App\Enums\TipoLineaSalida;
use App\Exceptions\ReglaNegocioException;
use App\Support\Milesimas;
use BackedEnum;
use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Línea de la orden de salida «orden_salida_detalles»: una línea de bulto con su tipo (RS-61).
 *   cantidad_solicitada: lo reservado al crear la orden.
 *   cantidad_confirmada: lo recogido en el picking (P5, P6). Puede quedar corta en una PARCIAL.
 *   cantidad_despachada: se llena solo al finalizar (P7) o en el cierre parcial (P9).
 *   confirmada: el operario terminó la línea (aunque sea corta).
 * Los métodos no persisten: el service hace save() y actualiza los seriales.
 */
class OrdenSalidaDetalle extends Model
{
    protected $table = 'orden_salida_detalles';

    protected $fillable = [
        'orden_salida_id',
        'bl_id',
        'bulto_detalle_id',
        'tipo_linea',
        'cantidad_solicitada',
    ];

    protected $attributes = [
        'cantidad_confirmada' => 0,
        'cantidad_despachada' => 0,
        'confirmada'          => false,
    ];

    protected function casts(): array
    {
        return [
            'orden_salida_id'     => 'integer',
            'bl_id'               => 'integer',
            'bulto_detalle_id'    => 'integer',
            'tipo_linea'          => TipoLineaSalida::class,
            'cantidad_solicitada' => 'decimal:3',
            'cantidad_confirmada' => 'decimal:3',
            'cantidad_despachada' => 'decimal:3',
            'confirmada'          => 'boolean',
        ];
    }

    // ---------------- Relaciones ----------------

    public function ordenSalida(): BelongsTo
    {
        return $this->belongsTo(OrdenSalida::class);
    }

    public function bl(): BelongsTo
    {
        return $this->belongsTo(Bl::class);
    }

    public function bultoDetalle(): BelongsTo
    {
        return $this->belongsTo(BultoDetalle::class);
    }

    public function seriales(): HasMany
    {
        return $this->hasMany(OrdenSalidaSerial::class);
    }

    // ---------------- Derivados ----------------

    /** Lo que falta por recoger: solicitada − confirmada. */
    protected function pendiente(): Attribute
    {
        return Attribute::get(fn () => Milesimas::texto($this->m('cantidad_solicitada') - $this->m('cantidad_confirmada')));
    }

    // ---------------- Dominio ----------------

    /** P5: escaneo de un bulto o pallet COMPLETO. */
    public function confirmarCompleto(): void
    {
        $this->exigirTipo(TipoLineaSalida::COMPLETO);
        $this->exigirNoConfirmada();

        $this->fijar('cantidad_confirmada', $this->m('cantidad_solicitada'));
        $this->confirmada = true;
    }

    /** P5, P6: el operario confirma la cantidad de una PARCIAL. Puede ser menor (queda corta) y puede corregirla antes de finalizar. */
    public function confirmarCantidad(string|int $cantidad): void
    {
        $this->exigirTipo(TipoLineaSalida::PARCIAL);

        $q = Milesimas::de($cantidad);

        if ($q <= 0) {
            throw new ReglaNegocioException(CodigoError::CANTIDAD_INVALIDA, datos: $this->contexto());
        }
        if ($q > $this->m('cantidad_solicitada')) {
            throw new ReglaNegocioException(CodigoError::CANTIDAD_SUPERA_SOLICITADA, datos: $this->contexto() + [
                'confirmada' => Milesimas::texto($q), 'solicitada' => $this->cantidad_solicitada,
            ]);
        }

        $this->loadMissing('bultoDetalle.producto');
        self::exigirFraccion($this->bultoDetalle, $q, TipoLineaSalida::PARCIAL);

        $this->fijar('cantidad_confirmada', $q);
        $this->confirmada = true;
    }

    /** P5: un serial escaneado de una línea SERIAL. La línea queda confirmada cuando están todos. */
    public function confirmarSerial(): void
    {
        $this->exigirTipo(TipoLineaSalida::SERIAL);
        $this->exigirNoConfirmada();

        $this->fijar('cantidad_confirmada', $this->m('cantidad_confirmada') + 1000);
        $this->confirmada = $this->estaCompleta();
    }

    public function estaCompleta(): bool
    {
        return $this->m('cantidad_confirmada') === $this->m('cantidad_solicitada');
    }

    /** P6: confirmada con menos de lo solicitado. Exige cierre parcial. */
    public function estaCorta(): bool
    {
        return $this->confirmada && ! $this->estaCompleta();
    }

    /** P10 (Supervisor): vuelve a pendiente. El service desmarca sus seriales. */
    public function devolver(): void
    {
        if ($this->m('cantidad_despachada') > 0) {
            throw new ReglaNegocioException(CodigoError::ESCANEO_YA_DESPACHADO, datos: $this->contexto());
        }

        $this->fijar('cantidad_confirmada', 0);
        $this->confirmada = false;
    }

    /**
     * P7, P9: lo confirmado pasa a despachado.
     *
     * @return string cantidad a despachar ("0.000" si no se recogió nada)
     */
    public function registrarDespacho(): string
    {
        $this->fijar('cantidad_despachada', $this->m('cantidad_confirmada'));

        return $this->cantidad_despachada;
    }

    /**
     * RS-46: UND solo admite enteros; un SERIAL siempre cuenta unidades enteras.
     * La usan OrdenSalida::agregarLinea() y confirmarCantidad().
     */
    public static function exigirFraccion(BultoDetalle $linea, int $milesimas, TipoLineaSalida $tipo): void
    {
        $unidad = $linea->producto?->unidad_medida;
        $unidad = $unidad instanceof BackedEnum ? $unidad->value : $unidad;

        if (($tipo === TipoLineaSalida::SERIAL || $unidad === 'UND') && $milesimas % 1000 !== 0) {
            throw new ReglaNegocioException(CodigoError::CANTIDAD_NO_ENTERA, datos: [
                'linea' => $linea->getKey(), 'solicitada' => Milesimas::texto($milesimas),
            ]);
        }
    }

    // ---------------- Apoyo ----------------

    private function exigirTipo(TipoLineaSalida $tipo): void
    {
        if ($this->tipo_linea !== $tipo) {
            throw new ReglaNegocioException(CodigoError::LINEA_TIPO_INVALIDO, datos: $this->contexto() + [
                'esperado' => $tipo->value,
            ]);
        }
    }

    private function exigirNoConfirmada(): void
    {
        if ($this->confirmada) {
            throw new ReglaNegocioException(CodigoError::ESCANEO_YA_CONFIRMADO, datos: $this->contexto());
        }
    }

    private function m(string $columna): int
    {
        return Milesimas::de($this->getAttribute($columna));
    }

    private function fijar(string $columna, int $milesimas): void
    {
        $this->setAttribute($columna, Milesimas::texto($milesimas));
    }

    /** @return array<string, mixed> */
    private function contexto(): array
    {
        return ['detalle' => $this->getKey(), 'bulto_detalle_id' => $this->bulto_detalle_id, 'tipo' => $this->tipo_linea?->value];
    }
}
