<?php

namespace App\Enums;

use App\Enums\Concerns\ValidaTransiciones;
use App\Enums\Contracts\MaquinaEstados;

/**
 * ordenes_salida.estado — diagrama de estados 3.1.2 d) con las decisiones del Módulo 4:
 *   PENDIENTE_PICKING → EN_PICKING (tomar, P2) · → ANULADA (O11) · → DESPACHADO_PARCIAL (cierre parcial de una orden liberada con avance, P9)
 *   EN_PICKING → PENDIENTE_PICKING (liberar, P3) · → DESPACHADO (P7) · → DESPACHADO_PARCIAL (P9)
 */
enum EstadoOrdenSalida: string implements MaquinaEstados
{
    use ValidaTransiciones;

    case PENDIENTE_PICKING  = 'PENDIENTE_PICKING';
    case EN_PICKING         = 'EN_PICKING';
    case DESPACHADO         = 'DESPACHADO';
    case DESPACHADO_PARCIAL = 'DESPACHADO_PARCIAL';
    case ANULADA            = 'ANULADA';

    public function transicionesPermitidas(): array
    {
        return match ($this) {
            self::PENDIENTE_PICKING  => [self::EN_PICKING, self::ANULADA, self::DESPACHADO_PARCIAL],
            self::EN_PICKING         => [self::PENDIENTE_PICKING, self::DESPACHADO, self::DESPACHADO_PARCIAL],
            self::DESPACHADO         => [],
            self::DESPACHADO_PARCIAL => [],
            self::ANULADA            => [],
        };
    }

    public function etiqueta(): string
    {
        return match ($this) {
            self::PENDIENTE_PICKING  => 'Pendiente de picking',
            self::EN_PICKING         => 'En picking',
            self::DESPACHADO         => 'Despachada',
            self::DESPACHADO_PARCIAL => 'Despachada parcial',
            self::ANULADA            => 'Anulada',
        };
    }

    /** Estados en los que la orden todavía reserva mercancía. */
    public function reservaMercancia(): bool
    {
        return in_array($this, [self::PENDIENTE_PICKING, self::EN_PICKING], true);
    }

    /** @return array<string, string> valor => etiqueta, para filtros */
    public static function opciones(): array
    {
        $opciones = [];

        foreach (self::cases() as $caso) {
            $opciones[$caso->value] = $caso->etiqueta();
        }

        return $opciones;
    }
}
