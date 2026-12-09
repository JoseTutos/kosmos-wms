<?php

namespace App\Services\Outbound;

use App\Enums\CodigoError;
use App\Enums\EstadoOrdenSalida;
use App\Enums\TipoLineaSalida;
use App\Exceptions\ReglaNegocioException;
use App\Models\OrdenSalida;
use App\Models\OrdenSalidaDetalle;
use App\Models\OrdenSalidaSerial;
use App\Models\User;
use App\Support\Milesimas;
use Barryvdh\DomPDF\Facade\Pdf;
use Illuminate\Support\Facades\Storage;
use LogicException;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * Documentos de salida (P11, P12, O13).
 *
 * - Nota de Entrega NOTA-OS-AAAA-00000.pdf: el único documento que ampara la salida (RS-63, RS-70).
 *   Se genera una sola vez, dentro de la transacción del despacho (PickingService), en
 *   storage/app/private/notas-entrega/AAAA/. En la BD solo queda la ruta. Reimprimir devuelve el mismo archivo.
 * - Lista de picking: PDF de apoyo, bajo demanda y sin guardar. Dice "No es documento de salida".
 */
final class NotaEntregaService
{
    public const CARPETA = 'notas-entrega';

    // ================================================================ Nota de Entrega

    /**
     * Escribe el PDF y devuelve la ruta. El llamador la guarda en la orden y, si su transacción falla, llama a borrar().
     * Un archivo que exista sin que la orden lo referencie es un resto de un intento fallido: se reemplaza.
     */
    public function generar(OrdenSalida $orden): string
    {
        if (filled($orden->nota_entrega_path)) {
            throw new LogicException("La Nota de {$orden->consecutivo} ya fue emitida: se reimprime, no se regenera (RS-70).");
        }

        if (! in_array($orden->estado, [EstadoOrdenSalida::DESPACHADO, EstadoOrdenSalida::DESPACHADO_PARCIAL], true)) {
            throw new LogicException("La Nota se emite al despachar; la orden {$orden->consecutivo} está {$orden->estado->value}.");
        }

        $ruta = self::ruta($orden);

        Storage::disk('local')->put($ruta, Pdf::loadView('pdf.nota-entrega', $this->datos($orden))->setPaper('letter')->output());

        return $ruta;
    }

    public function borrar(string $ruta): void
    {
        Storage::disk('local')->delete($ruta);
    }

    /** notas-entrega/AAAA/NOTA-OS-AAAA-00000.pdf (el año sale del consecutivo). */
    public static function ruta(OrdenSalida $orden): string
    {
        $anio = substr($orden->consecutivo, 3, 4);

        return self::CARPETA."/{$anio}/".self::nombre($orden);
    }

    public static function nombre(OrdenSalida $orden): string
    {
        return "NOTA-{$orden->consecutivo}.pdf";
    }

    /** P12, FA-04: el mismo archivo, sin regenerarlo. Queda en la bitácora quién lo descargó. */
    public function descargar(OrdenSalida $orden, User $usuario): StreamedResponse
    {
        $disco = Storage::disk('local');

        if (blank($orden->nota_entrega_path) || ! $disco->exists($orden->nota_entrega_path)) {
            throw new ReglaNegocioException(CodigoError::NOTA_NO_DISPONIBLE, datos: ['orden' => $orden->consecutivo]);
        }

        activity('salida')->performedOn($orden)->causedBy($usuario)
            ->withProperties(['consecutivo' => $orden->consecutivo, 'nota' => $orden->nota_entrega_path, 'ip' => request()->ip()])
            ->log('nota de entrega descargada');

        return $disco->download($orden->nota_entrega_path, self::nombre($orden), ['Content-Type' => 'application/pdf']);
    }

    /**
     * Datos de la vista pdf.nota-entrega: por BL, cada línea con lo despachado (y lo solicitado si fue cierre parcial),
     * los seriales que salieron, subtotales por unidad y total.
     */
    public function datos(OrdenSalida $orden): array
    {
        PickingService::cargar($orden);

        $tz = config('kosmos.zona_horaria', 'America/Bogota');
        $parcial = $orden->estado === EstadoOrdenSalida::DESPACHADO_PARCIAL;
        $totalSolicitado = [];
        $totalDespachado = [];

        $bls = $orden->detalles->groupBy('bl_id')->map(function ($detalles) use ($parcial, &$totalSolicitado, &$totalDespachado) {
            $solicitado = [];
            $despachado = [];

            $lineas = $detalles
                ->filter(fn (OrdenSalidaDetalle $d) => $parcial || Milesimas::de($d->cantidad_despachada) > 0)
                ->sortBy(fn (OrdenSalidaDetalle $d) => ($d->bultoDetalle?->bulto?->codigo ?? '').'|'.str_pad((string) $d->id, 12, '0', STR_PAD_LEFT))
                ->map(function (OrdenSalidaDetalle $d) use (&$solicitado, &$despachado, &$totalSolicitado, &$totalDespachado) {
                    $unidad = $d->bultoDetalle?->producto?->unidad_medida?->value ?? '';

                    $s = Milesimas::de($d->cantidad_solicitada);
                    $q = Milesimas::de($d->cantidad_despachada);
                    $solicitado[$unidad] = ($solicitado[$unidad] ?? 0) + $s;
                    $despachado[$unidad] = ($despachado[$unidad] ?? 0) + $q;
                    $totalSolicitado[$unidad] = ($totalSolicitado[$unidad] ?? 0) + $s;
                    $totalDespachado[$unidad] = ($totalDespachado[$unidad] ?? 0) + $q;

                    return [
                        'bulto'       => $d->bultoDetalle?->bulto?->codigo,
                        'pallet'      => $d->bultoDetalle?->bulto?->pallet?->codigo,
                        'sku'         => $d->bultoDetalle?->producto?->sku,
                        'descripcion' => $d->bultoDetalle?->producto?->descripcion,
                        'tipo'        => $d->tipo_linea === TipoLineaSalida::COMPLETO ? 'Bulto completo' : ($d->tipo_linea === TipoLineaSalida::PARCIAL ? 'Parcial' : 'Seriales'),
                        'unidad'      => $unidad,
                        'solicitado'  => $d->cantidad_solicitada,
                        'despachado'  => $d->cantidad_despachada,
                        'falto'       => Milesimas::de($d->cantidad_despachada) < Milesimas::de($d->cantidad_solicitada),
                        'seriales'    => $d->seriales->where('confirmado', true)->map(fn (OrdenSalidaSerial $s) => $s->serial?->codigo)->filter()->sort()->values()->all(),
                    ];
                })
                ->values();

            return [
                'numero_bl'  => $detalles->first()->bl->numero_bl,
                'lineas'     => $lineas->all(),
                'solicitado' => self::porUnidad($solicitado),
                'despachado' => self::porUnidad($despachado),
            ];
        })->filter(fn (array $bl) => $bl['lineas'] !== [])->values();

        return [
            'orden'      => $orden,
            'nota'       => 'NOTA-'.$orden->consecutivo,
            'parcial'    => $parcial,
            'operador'   => [
                'nombre' => config('kosmos.operador.nombre', config('app.name')),
                'nit'    => config('kosmos.operador.nit'),
            ],
            'fecha'      => $orden->despachado_at?->copy()->setTimezone($tz)->format('d/m/Y H:i'),
            'entrega'    => $orden->operario?->nombre,
            'autorizo'   => $orden->cierreAutorizadoPor?->nombre,
            'bls'        => $bls->all(),
            'solicitado' => self::porUnidad($totalSolicitado),
            'despachado' => self::porUnidad($totalDespachado),
            'seriales'   => $orden->detalles->sum(fn (OrdenSalidaDetalle $d) => $d->seriales->where('confirmado', true)->count()),
        ];
    }

    // ================================================================ Lista de picking (O13)

    /** PDF bajo demanda con la ruta (P4). Solo mientras la orden reserva mercancía. */
    public function listaPicking(OrdenSalida $orden, User $usuario): Response
    {
        if (! $orden->estado->reservaMercancia()) {
            throw new ReglaNegocioException(CodigoError::ORDEN_ESTADO_INVALIDO, 'La lista de picking solo se imprime mientras la orden está pendiente o en picking.', ['orden' => $orden->consecutivo]);
        }

        return Pdf::loadView('pdf.lista-picking', $this->datosLista($orden, $usuario))
            ->setPaper('letter', 'landscape')
            ->download("LISTA-PICKING-{$orden->consecutivo}.pdf");
    }

    public function datosLista(OrdenSalida $orden, User $usuario): array
    {
        PickingService::cargar($orden);

        return [
            'orden'    => $orden,
            'tarjetas' => PickingService::ruta($orden)->all(),
            'impreso'  => now(config('kosmos.zona_horaria', 'America/Bogota'))->format('d/m/Y H:i'),
            'usuario'  => $usuario->nombre,
        ];
    }

    /** @param array<string, int> $milesimas  unidad => milésimas → "14.000 UND · 2.500 KG" */
    private static function porUnidad(array $milesimas): string
    {
        ksort($milesimas);

        return collect($milesimas)->map(fn (int $m, string $u) => Milesimas::texto($m).' '.$u)->implode(' · ');
    }
}
