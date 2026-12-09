<?php

namespace App\Models;

use App\Enums\CodigoError;
use App\Enums\EstadoOrdenSalida;
use App\Enums\TipoLineaSalida;
use App\Exceptions\ReglaNegocioException;
use App\Support\Milesimas;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasManyThrough;
use Illuminate\Support\Collection;
use LogicException;

/**
 * Orden de salida OS-AAAA-00000 «ordenes_salida» (CUS-013, CUS-014). Diagrama de estados 3.1.2 d).
 * Un solo cliente, uno o varios BL; se descuenta y cierra por BL (RS-58, RS-67).
 * El consecutivo lo asigna OrdenSalidaService con ConsecutivoService::ordenSalida() (N3).
 * Los métodos de dominio no persisten: el service hace save() dentro de su transacción (N4).
 */
class OrdenSalida extends Model
{
    protected $table = 'ordenes_salida';

    protected $fillable = [
        'consecutivo',
        'cliente_id',
        'destinatario',
        'fecha_estimada',
        'usuario_id',
    ];

    protected $attributes = [
        'estado' => 'PENDIENTE_PICKING',
    ];

    private const INMUTABLES = ['consecutivo', 'cliente_id', 'usuario_id'];

    protected function casts(): array
    {
        return [
            'cliente_id'               => 'integer',
            'usuario_id'               => 'integer',
            'operario_id'              => 'integer',
            'cierre_autorizado_por_id' => 'integer',
            'fecha_estimada'           => 'date',
            'estado'                   => EstadoOrdenSalida::class,
            'tomada_at'                => 'datetime',
            'despachado_at'            => 'datetime',
        ];
    }

    protected static function booted(): void
    {
        static::creating(function (OrdenSalida $orden) {
            if (blank($orden->consecutivo)) {
                throw new LogicException('El consecutivo lo asigna OrdenSalidaService con ConsecutivoService::ordenSalida().');
            }

            $cliente = $orden->cliente;

            if (! $cliente?->estaActivo()) {
                throw new ReglaNegocioException(CodigoError::CLIENTE_INACTIVO, datos: ['cliente' => $cliente?->razon_social]);
            }
        });

        static::updating(function (OrdenSalida $orden) {
            foreach (self::INMUTABLES as $campo) {
                if ($orden->isDirty($campo)) {
                    throw new LogicException("ordenes_salida.{$campo} no se modifica.");
                }
            }
        });

        static::deleting(fn () => throw new LogicException('Las órdenes de salida no se eliminan: se anulan (RS-64).'));
    }

    // ---------------- Relaciones ----------------

    public function cliente(): BelongsTo
    {
        return $this->belongsTo(Cliente::class);
    }

    /** Analista o Supervisor que la creó (O1). */
    public function usuario(): BelongsTo
    {
        return $this->belongsTo(User::class, 'usuario_id');
    }

    /** Operario que la tiene tomada (P2). Null en PENDIENTE_PICKING. */
    public function operario(): BelongsTo
    {
        return $this->belongsTo(User::class, 'operario_id');
    }

    public function cierreAutorizadoPor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'cierre_autorizado_por_id');
    }

    public function detalles(): HasMany
    {
        return $this->hasMany(OrdenSalidaDetalle::class);
    }

    public function seriales(): HasManyThrough
    {
        return $this->hasManyThrough(OrdenSalidaSerial::class, OrdenSalidaDetalle::class, 'orden_salida_id', 'orden_salida_detalle_id');
    }

    public function bls(): BelongsToMany
    {
        return $this->belongsToMany(Bl::class, 'orden_salida_detalles', 'orden_salida_id', 'bl_id')->distinct();
    }

    // ---------------- Dominio: creación (CUS-013) ----------------

    /**
     * Crea (sin guardar) una línea de la orden (RS-59, RS-61, O4, O5). Valida a nivel de línea:
     * que COMPLETO cubra todo el bulto lo revisa el service con todas las líneas del bulto.
     * El service la guarda y luego reserva (BultoDetalle::reservar + MovimientoService::reservar).
     *
     * @param string|int|null $cantidad  PARCIAL: la cantidad; SERIAL: el número de seriales; COMPLETO: se ignora
     */
    public function agregarLinea(BultoDetalle $linea, TipoLineaSalida $tipo, string|int|null $cantidad = null): OrdenSalidaDetalle
    {
        $this->exigirEstado(EstadoOrdenSalida::PENDIENTE_PICKING);

        $linea->loadMissing('bl:id,cliente_id,numero_bl', 'producto');
        $contexto = ['orden' => $this->consecutivo, 'bl' => $linea->bl->numero_bl, 'linea' => $linea->getKey(), 'sku' => $linea->producto?->sku];

        if ((int) $linea->bl->cliente_id !== (int) $this->cliente_id) {
            throw new ReglaNegocioException(CodigoError::ORDEN_OTRO_CLIENTE, datos: $contexto);
        }
        if ($tipo === TipoLineaSalida::PARCIAL && $linea->serializado) {
            throw new ReglaNegocioException(CodigoError::LINEA_TIPO_INVALIDO, 'La línea tiene seriales: sáquela por SERIAL o con el bulto COMPLETO (O5).', $contexto);
        }
        if ($tipo === TipoLineaSalida::SERIAL && ! $linea->serializado) {
            throw new ReglaNegocioException(CodigoError::LINEA_TIPO_INVALIDO, 'La línea no tiene seriales: sáquela por cantidad (PARCIAL) o con el bulto COMPLETO.', $contexto);
        }

        $disponible = Milesimas::de($linea->disponible);

        if ($tipo === TipoLineaSalida::COMPLETO) {
            if ($disponible !== Milesimas::de($linea->cantidad_recibida)) {
                throw new ReglaNegocioException(CodigoError::BULTO_NO_COMPLETO, datos: $contexto + [
                    'recibida' => $linea->cantidad_recibida, 'disponible' => $linea->disponible,
                ]);
            }

            $q = $disponible;
        } else {
            $q = Milesimas::de($cantidad ?? 0);

            if ($q <= 0) {
                throw new ReglaNegocioException(CodigoError::CANTIDAD_INVALIDA, datos: $contexto);
            }

            OrdenSalidaDetalle::exigirFraccion($linea, $q, $tipo);

            if ($q > $disponible) {
                throw new ReglaNegocioException(CodigoError::CANTIDAD_SUPERA_DISPONIBLE, datos: $contexto + [
                    'solicitada' => Milesimas::texto($q), 'disponible' => Milesimas::texto($disponible),
                ]);
            }
        }

        if ($this->exists && $this->detalles()->where('bulto_detalle_id', $linea->getKey())->exists()) {
            throw new ReglaNegocioException(CodigoError::ORDEN_LINEA_REPETIDA, datos: $contexto);
        }

        return $this->detalles()->make([
            'bl_id'               => $linea->bl_id,
            'bulto_detalle_id'    => $linea->getKey(),
            'tipo_linea'          => $tipo,
            'cantidad_solicitada' => Milesimas::texto($q),
        ]);
    }

    /** O11: solo PENDIENTE_PICKING y sin nada confirmado. El service libera las reservas de cada línea. */
    public function anular(?string $motivo): void
    {
        $this->exigirEstado(EstadoOrdenSalida::PENDIENTE_PICKING);
        $motivo = $this->exigirMotivo($motivo);

        if ($this->tieneAvance()) {
            throw new ReglaNegocioException(CodigoError::ORDEN_CON_AVANCE, datos: ['orden' => $this->consecutivo]);
        }

        $this->motivo_anulacion = $motivo;
        $this->transicionar(EstadoOrdenSalida::ANULADA);
    }

    // ---------------- Dominio: picking (CUS-014) ----------------

    /** P2: un operario por orden. Tomarla de nuevo el mismo operario no cambia nada. */
    public function tomar(User $operario): void
    {
        if ($this->estado === EstadoOrdenSalida::EN_PICKING) {
            if ((int) $this->operario_id === (int) $operario->getKey()) {
                return;
            }

            throw new ReglaNegocioException(CodigoError::ORDEN_TOMADA, datos: ['orden' => $this->consecutivo, 'operario_id' => $this->operario_id]);
        }

        $this->exigirEstado(EstadoOrdenSalida::PENDIENTE_PICKING);

        if (! $this->detalles()->exists()) {
            throw new ReglaNegocioException(CodigoError::ORDEN_SIN_LINEAS, datos: ['orden' => $this->consecutivo]);
        }

        $this->operario_id = (int) $operario->getKey();
        $this->tomada_at = now();
        $this->transicionar(EstadoOrdenSalida::EN_PICKING);
    }

    /**
     * P3 (Supervisor): vuelve a PENDIENTE_PICKING sin dueño y conserva el avance.
     *
     * @return int|null operario que la tenía, para la bitácora
     */
    public function liberar(): ?int
    {
        $this->exigirEstado(EstadoOrdenSalida::EN_PICKING);

        $anterior = $this->operario_id;

        $this->operario_id = null;
        $this->tomada_at = null;
        $this->transicionar(EstadoOrdenSalida::PENDIENTE_PICKING);

        return $anterior;
    }

    /** Toda acción de picking por la API: la orden está EN_PICKING y es de ese operario. */
    public function exigirOperario(User $operario): void
    {
        $this->exigirEstado(EstadoOrdenSalida::EN_PICKING);

        if ((int) $this->operario_id !== (int) $operario->getKey()) {
            throw new ReglaNegocioException(CodigoError::ORDEN_NO_ASIGNADA, datos: ['orden' => $this->consecutivo]);
        }
    }

    /** Hay alguna cantidad confirmada en el picking. */
    public function tieneAvance(): bool
    {
        return $this->exists && $this->detalles()->where('cantidad_confirmada', '>', 0)->exists();
    }

    /** RS-65: cada línea tiene confirmado todo lo solicitado. */
    public function estaCompleta(): bool
    {
        return $this->detalles()->exists()
            && $this->detalles()->whereColumn('cantidad_confirmada', '<', 'cantidad_solicitada')->doesntExist();
    }

    /** P7: el operario finaliza con todo confirmado. El service registra el despacho por BL. */
    public function finalizar(): void
    {
        $this->exigirEstado(EstadoOrdenSalida::EN_PICKING);

        if (! $this->estaCompleta()) {
            throw new ReglaNegocioException(CodigoError::ORDEN_INCOMPLETA, datos: ['orden' => $this->consecutivo]);
        }

        $this->despachado_at = now();
        $this->transicionar(EstadoOrdenSalida::DESPACHADO);
    }

    /** P9 (Supervisor, web): finaliza con lo confirmado. El service libera la reserva de lo no recogido. */
    public function cerrarParcial(?string $motivo, User $supervisor): void
    {
        $this->exigirEstado(EstadoOrdenSalida::EN_PICKING, EstadoOrdenSalida::PENDIENTE_PICKING);
        $motivo = $this->exigirMotivo($motivo);

        if (! $this->tieneAvance()) {
            throw new ReglaNegocioException(CodigoError::ORDEN_SIN_CONFIRMADOS, datos: ['orden' => $this->consecutivo]);
        }

        $this->motivo_cierre_parcial = $motivo;
        $this->cierre_autorizado_por_id = (int) $supervisor->getKey();
        $this->despachado_at = now();
        $this->transicionar(EstadoOrdenSalida::DESPACHADO_PARCIAL);
    }

    /** @return Collection<int, \Illuminate\Database\Eloquent\Collection<int, OrdenSalidaDetalle>> */
    public function lineasPorBl(): Collection
    {
        return $this->detalles()->with(['bl', 'bultoDetalle.bulto', 'bultoDetalle.producto'])->get()->groupBy('bl_id');
    }

    // ---------------- Apoyo ----------------

    private function exigirEstado(EstadoOrdenSalida ...$permitidos): void
    {
        if (! in_array($this->estado, $permitidos, true)) {
            throw new ReglaNegocioException(CodigoError::ORDEN_ESTADO_INVALIDO, datos: [
                'orden' => $this->consecutivo, 'estado' => $this->estado->value,
            ]);
        }
    }

    private function exigirMotivo(?string $motivo): string
    {
        $motivo = trim((string) $motivo);

        if ($motivo === '') {
            throw new ReglaNegocioException(CodigoError::MOTIVO_REQUERIDO, campo: 'motivo');
        }

        return mb_substr($motivo, 0, 500);
    }

    private function transicionar(EstadoOrdenSalida $nuevo): void
    {
        if (! in_array($nuevo, $this->estado->transicionesPermitidas(), true)) {
            throw new ReglaNegocioException(
                CodigoError::ORDEN_ESTADO_INVALIDO,
                "La orden {$this->consecutivo} no puede pasar de {$this->estado->value} a {$nuevo->value}.",
                ['orden' => $this->consecutivo, 'de' => $this->estado->value, 'a' => $nuevo->value],
            );
        }

        $this->estado = $nuevo;
    }
}
