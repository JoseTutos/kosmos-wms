<?php

namespace App\Policies;

use App\Enums\EstadoOrdenSalida;
use App\Enums\Rol;
use App\Models\OrdenSalida;
use App\Models\User;

/**
 * CUS-013 (O1, RS-62): crean, consultan y anulan ANALISTA y SUPERVISOR desde la web.
 * CUS-014 (P1, RS-71): el picking es solo del OPERARIO, por la API.
 * El SUPERVISOR libera, devuelve a picking y autoriza el cierre parcial (P3, P9, P10). No hay update ni delete.
 */
class OrdenSalidaPolicy
{
    private const ROLES_WEB = [Rol::ANALISTA, Rol::SUPERVISOR];

    public function viewAny(User $user): bool
    {
        return $user->tieneRol(...self::ROLES_WEB);
    }

    public function view(User $user, OrdenSalida $orden): bool
    {
        return $user->tieneRol(...self::ROLES_WEB);
    }

    public function create(User $user): bool
    {
        return $user->tieneRol(...self::ROLES_WEB);
    }

    /** O11: el estado se valida aquí para el botón; que no haya avance lo valida el dominio. */
    public function anular(User $user, OrdenSalida $orden): bool
    {
        return $user->tieneRol(...self::ROLES_WEB) && $orden->estado === EstadoOrdenSalida::PENDIENTE_PICKING;
    }

    /** P3 */
    public function liberar(User $user, OrdenSalida $orden): bool
    {
        return $user->tieneRol(Rol::SUPERVISOR) && $orden->estado === EstadoOrdenSalida::EN_PICKING;
    }

    /** P10 */
    public function devolver(User $user, OrdenSalida $orden): bool
    {
        return $user->tieneRol(Rol::SUPERVISOR) && $orden->estado->reservaMercancia();
    }

    /** P9 */
    public function cerrarParcial(User $user, OrdenSalida $orden): bool
    {
        return $user->tieneRol(Rol::SUPERVISOR) && $orden->estado->reservaMercancia();
    }

    /** P1, P2: la app lista y toma órdenes; las acciones exigen además ser el dueño (OrdenSalida::exigirOperario). */
    public function picking(User $user, ?OrdenSalida $orden = null): bool
    {
        return $user->tieneRol(Rol::OPERARIO);
    }
}
