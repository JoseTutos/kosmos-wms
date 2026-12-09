<?php

namespace App\Services\Nucleo;

use App\Enums\CodigoError;
use App\Enums\EstadoLegal;
use App\Enums\TipoMovimiento;
use App\Exceptions\ReglaNegocioException;
use App\Models\BultoDetalle;
use App\Models\Movimiento;
use App\Models\User;
use App\Support\Milesimas;
use Illuminate\Support\Facades\DB;
use LogicException;
use App\Enums\TipoAjuste;

/**
 * Único que inserta en movimientos (kardex de solo inserción, SEG02) y, en la misma
 * transacción, actualiza existencias por medio de InventarioService.
 *
 * Bodega null = mercancía aún sin ubicar: el movimiento queda en el kardex pero no suma
 * existencia de bodega (existencias.bodega_id es obligatorio). Al ubicar el pallet, trasladar()
 * con origen null la lleva a la bodega y el saldo del kardex por línea se mantiene.
 */
final class MovimientoService
{
    public function __construct(private readonly InventarioService $inventario) {}

    /**
     * @param string|int $cantidad  con signo: positiva entra, negativa sale (nunca 0)
     */
    public function registrar(
        TipoMovimiento $tipo,
        BultoDetalle $linea,
        string|int $cantidad,
        ?int $bodegaId,
        ?EstadoLegal $estadoLegal,
        User $usuario,
        ?string $documentoRef = null,
    ): Movimiento {
        $this->exigirTransaccion();

        $milesimas = Milesimas::de($cantidad);

        if ($milesimas === 0) {
            throw new ReglaNegocioException(CodigoError::CANTIDAD_INVALIDA, 'Un movimiento no puede tener cantidad 0.');
        }
        if ($bodegaId !== null && $estadoLegal === null) {
            throw new LogicException('Un movimiento con bodega debe indicar el estado legal (CUARENTENA o LEGALIZADA).');
        }
        if ($documentoRef !== null && mb_strlen($documentoRef) > 20) {
            throw new LogicException('documento_ref admite máximo 20 caracteres.');
        }

        $movimiento = Movimiento::create([
            'tipo'             => $tipo,
            'bulto_detalle_id' => $linea->getKey(),
            'bodega_id'        => $bodegaId,
            'estado_legal'     => $estadoLegal,
            'cantidad'         => Milesimas::texto($milesimas),
            'documento_ref'    => $documentoRef,
            'usuario_id'       => $usuario->getKey(),
        ]);

        if ($bodegaId !== null) {
            $this->inventario->aplicar($linea, $bodegaId, $estadoLegal, $milesimas);
        }

        return $movimiento;
    }

    /**
     * Traslado = dos movimientos TRASLADO: salida del origen (−) y entrada al destino (+).
     * Origen null = primera ubicación de mercancía recibida sin bodega.
     *
     * @return array{0: Movimiento, 1: Movimiento}
     */
    public function trasladar(
        BultoDetalle $linea,
        ?int $origenId,
        int $destinoId,
        string|int $cantidad,
        EstadoLegal $estadoLegal,
        User $usuario,
        ?string $documentoRef = null,
    ): array {
        if ($origenId === $destinoId) {
            throw new ReglaNegocioException(CodigoError::TRASLADO_MISMA_BODEGA);
        }

        $milesimas = Milesimas::de($cantidad);

        if ($milesimas <= 0) {
            throw new ReglaNegocioException(CodigoError::CANTIDAD_INVALIDA);
        }

        return [
            $this->registrar(TipoMovimiento::TRASLADO, $linea, Milesimas::texto(-$milesimas), $origenId, $estadoLegal, $usuario, $documentoRef),
            $this->registrar(TipoMovimiento::TRASLADO, $linea, Milesimas::texto($milesimas), $destinoId, $estadoLegal, $usuario, $documentoRef),
        ];
    }

    /**
     * CUS-010 (L17): dos filas LEGALIZACION en la bodega del pallet, −q en CUARENTENA y +q en LEGALIZADA.
     * El saldo del kardex por línea no cambia (sigue igual a la recibida); la existencia pasa de cuarentena a legalizada.
     * El llamador ya aplicó BultoDetalle::legalizarPorCantidad() o legalizarSeriales() y guarda la línea.
     *
     * @return array{0: Movimiento, 1: Movimiento}
     */
    public function legalizar(
        BultoDetalle $linea,
        string|int $cantidad,
        int $bodegaId,
        User $usuario,
        ?string $documentoRef = null,
    ): array {
        $milesimas = Milesimas::de($cantidad);

        if ($milesimas <= 0) {
            throw new ReglaNegocioException(CodigoError::CANTIDAD_INVALIDA);
        }

        return [
            $this->registrar(TipoMovimiento::LEGALIZACION, $linea, Milesimas::texto(-$milesimas), $bodegaId, EstadoLegal::CUARENTENA, $usuario, $documentoRef),
            $this->registrar(TipoMovimiento::LEGALIZACION, $linea, Milesimas::texto($milesimas), $bodegaId, EstadoLegal::LEGALIZADA, $usuario, $documentoRef),
        ];
    }

    /**
     * CUS-019 (J8): una fila AJUSTE con signo en el estado afectado. La cantidad va sin signo (> 0).
     * El llamador ya aplicó BultoDetalle::ajustar() y guarda la línea.
     */
    public function ajustar(
        BultoDetalle $linea,
        TipoAjuste $tipo,
        string|int $cantidad,
        ?int $bodegaId,
        EstadoLegal $estado,
        User $usuario,
        ?string $documentoRef = null,
    ): Movimiento {
        $milesimas = Milesimas::de($cantidad);

        if ($milesimas <= 0) {
            throw new ReglaNegocioException(CodigoError::CANTIDAD_INVALIDA, 'La cantidad del ajuste va sin signo: el tipo indica si suma o resta.');
        }

        return $this->registrar(TipoMovimiento::AJUSTE, $linea, Milesimas::texto($tipo->signo() * $milesimas), $bodegaId, $estado, $usuario, $documentoRef);
    }

    /**
     * CUS-013 (N1, O9): reserva en existencias de la bodega del pallet. No es un movimiento del kardex.
     * El llamador ya aplicó BultoDetalle::reservar() y guarda la línea.
     */
    public function reservar(BultoDetalle $linea, int $bodegaId, string|int $cantidad): void
    {
        $this->exigirTransaccion();
        $this->inventario->reservar($linea, $bodegaId, $this->positiva($cantidad));
    }

    /** O11, P9: libera la reserva. El llamador ya aplicó BultoDetalle::liberarReserva() y guarda la línea. */
    public function liberarReserva(BultoDetalle $linea, int $bodegaId, string|int $cantidad): void
    {
        $this->exigirTransaccion();
        $this->inventario->reservar($linea, $bodegaId, -$this->positiva($cantidad));
    }

    /**
     * CUS-014 (N2, P7): libera la reserva y registra una fila DESPACHO (−q en LEGALIZADA) en la bodega del pallet.
     * Primero la reserva, para no chocar con la regla legalizada ≥ reservada.
     * El llamador ya aplicó BultoDetalle::despachar() y guarda la línea.
     */
    public function despachar(BultoDetalle $linea, string|int $cantidad, int $bodegaId, User $usuario, string $documentoRef): Movimiento
    {
        $this->exigirTransaccion();

        $q = $this->positiva($cantidad);
        $this->inventario->reservar($linea, $bodegaId, -$q);

        return $this->registrar(TipoMovimiento::DESPACHO, $linea, Milesimas::texto(-$q), $bodegaId, EstadoLegal::LEGALIZADA, $usuario, $documentoRef);
    }

    /** @return int milésimas (> 0) */
    private function positiva(string|int $cantidad): int
    {
        $milesimas = Milesimas::de($cantidad);

        if ($milesimas <= 0) {
            throw new ReglaNegocioException(CodigoError::CANTIDAD_INVALIDA);
        }

        return $milesimas;
    }

    private function exigirTransaccion(): void
    {
        if (DB::transactionLevel() === 0) {
            throw new LogicException('MovimientoService debe ejecutarse dentro de DB::transaction(): el movimiento y la existencia se guardan juntos.');
        }
    }
}
