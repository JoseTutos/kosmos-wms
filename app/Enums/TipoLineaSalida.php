<?php

namespace App\Enums;

/**
 * orden_salida_detalles.tipo_linea (RS-61, O4–O6).
 *   COMPLETO: el bulto entero (todas sus líneas y seriales), 100 % legalizado y sin reservas ni despachos.
 *   PARCIAL:  una cantidad de una línea sin seriales.
 *   SERIAL:   seriales LEGALIZADOS y DISPONIBLES de una línea serializada.
 */
enum TipoLineaSalida: string
{
    case COMPLETO = 'COMPLETO';
    case PARCIAL  = 'PARCIAL';
    case SERIAL   = 'SERIAL';

    public function etiqueta(): string
    {
        return match ($this) {
            self::COMPLETO => 'Bulto completo',
            self::PARCIAL  => 'Parcial por cantidad',
            self::SERIAL   => 'Por seriales',
        };
    }

    /** @return array<string, string> */
    public static function opciones(): array
    {
        $opciones = [];

        foreach (self::cases() as $caso) {
            $opciones[$caso->value] = $caso->etiqueta();
        }

        return $opciones;
    }
}
