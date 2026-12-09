# Manual de usuario - Administrador del Sistema

## 1. Introduccion al rol

Como Administrador del Sistema, usted gestiona las cuentas de usuario, sus roles y la seguridad del acceso. Su responsabilidad es critica: mantiene la segregacion de funciones y garantiza que cada usuario pueda operar unicamente dentro de las responsabilidades asignadas a su rol.

El modulo utiliza controles RBAC mediante el `RoleMiddleware`. El sistema dispone de seis roles excluyentes:

- `ADMIN_SISTEMA`: administra usuarios, roles y bitacora.
- `ADMIN_MAESTROS`: administra clientes, productos, bodegas y ubicaciones.
- `SUPERVISOR`: administra BL, aforos, ajustes y despacho.
- `ANALISTA`: registra legalizaciones y operaciones de salida.
- `OPERARIO`: utiliza unicamente la aplicacion movil.
- `GERENTE`: consulta informacion, reportes e historicos.

Usted no gestiona clientes, productos ni bodegas. Esas operaciones pertenecen exclusivamente al Administrador de Maestros.

Las cuentas que ya tengan movimientos, legalizaciones, ajustes o registros de auditoria no deben eliminarse, para conservar la trazabilidad.

## 2. Aspectos generales

### 2.1 GESTIONAR USUARIOS (ADMIN SISTEMA)

**Grafica 1. Vista[GestionarUsuarios] - AdminSistema**

Acceda desde **Administracion > Usuarios**.

La vista muestra nombre, correo, rol, estado, intentos fallidos de inicio de sesion y acciones disponibles.

Puede buscar por nombre o correo y filtrar por rol y estado.

Estados:

- `ACTIVO`
- `INACTIVO`
- `BLOQUEADO`

Botones disponibles:

- **Nuevo usuario**.
- **Filtrar**.
- **Limpiar**.
- **Editar**.
- **Desbloquear**.
- **Reactivar**.
- **Mas**.
- **Restablecer contrasena**.
- **Inactivar usuario**.
- **Bloquear usuario**.
- **Eliminar usuario**.

### 2.2 CREAR USUARIO (ADMIN SISTEMA)

**Grafica 2. Vista[CrearUsuario] - AdminSistema**

Acceda desde **Nuevo usuario**.

Campos:

| Campo | Validacion |
|---|---|
| Nombre completo | Obligatorio, texto, maximo 150 caracteres. |
| Correo | Obligatorio, formato de correo, maximo 150 caracteres y unico. Se guarda en minusculas. |
| Rol | Obligatorio. Debe ser uno de los seis roles predefinidos. |

El usuario nace `ACTIVO`. El sistema no permite asignar contrasena ni estado desde este formulario.

Al crear el usuario:

- Se genera una contrasena temporal.
- El usuario debe cambiarla en su primer ingreso.
- La contrasena se protege mediante bcrypt.
- El sistema configurado utiliza `BCRYPT_ROUNDS=12`, equivalente a costo 12.

Mensaje de exito:

- `Usuario {correo} creado. Debera cambiar la contrasena en su primer ingreso.`

El sistema muestra la contrasena temporal una sola vez.

La ventana muestra:

- **Contrasena temporal**
- **Copiar**
- **Listo, ya la copie**

Mensaje mostrado:

- `Se muestra una sola vez. Entreguela en persona y de forma confidencial. Debera cambiarse en el primer ingreso.`

No se registra ni revela la contrasena en texto plano.

### 2.3 EDITAR USUARIO (ADMIN SISTEMA)

**Grafica 3. Vista[EditarUsuario] - AdminSistema**

Puede modificar nombre completo, correo y rol.

El correo debe seguir siendo unico.

Al cambiar el rol:

- Debe seleccionar uno de los seis roles.
- El usuario debe volver a ingresar.
- Las sesiones o tokens activos pierden el rol anterior.

Usted no puede cambiar su propio rol.

La contrasena y el estado no se modifican desde esta vista.

Botones disponibles:

- **Cancelar**.
- **Guardar cambios**.

Mensajes literales:

- `Usuario actualizado.`
- `No puede cambiar el rol de su propio usuario.`
- `Debe quedar al menos un Administrador del Sistema activo.`

### 2.4 BLOQUEAR USUARIO (ADMIN SISTEMA)

**Grafica 4. Vista[BloquearUsuario] - AdminSistema**

Despues de cinco intentos fallidos de inicio de sesion, el sistema bloquea automaticamente la cuenta.

Tambien puede bloquear manualmente un usuario desde **Mas > Bloquear usuario**.

Al bloquear:

- El usuario no puede ingresar.
- Su sesion activa se cierra.
- Sus tokens se revocan.
- Los intentos fallidos conservan su contador hasta desbloquearlo.

Mensaje literal:

- `Usuario bloqueado.`

No puede bloquearse a si mismo.

### 2.5 DESBLOQUEAR USUARIO (ADMIN SISTEMA)

**Grafica 5. Vista[DesbloquearUsuario] - AdminSistema**

Para un usuario `BLOQUEADO`, utilice **Desbloquear**.

Al desbloquear:

- El estado vuelve a `ACTIVO`.
- Los intentos fallidos vuelven a cero.
- El usuario puede ingresar nuevamente.

Mensaje literal:

- `Usuario activado.`

Este rol es el unico autorizado para desbloquear cuentas manualmente desde el listado.

### 2.6 INACTIVAR Y REACTIVAR USUARIO (ADMIN SISTEMA)

**Grafica 6. Vista[GestionarEstadoUsuario] - AdminSistema**

Para inactivar a un usuario:

1. Seleccione **Mas**.
2. Seleccione **Inactivar usuario**.
3. Confirme la accion.

Al inactivar:

- El usuario no puede ingresar por la web ni por la aplicacion movil.
- La sesion activa se cierra.
- Los tokens se revocan.
- El historial se conserva.
- Puede reactivarlo posteriormente.

Mensaje literal:

- `Usuario inactivado.`

Para reactivar:

1. Encuentre el usuario inactivo.
2. Seleccione **Reactivar**.

Mensaje literal:

- `Usuario activado.`

No puede inactivarse a si mismo.

Debe existir al menos un Administrador del Sistema activo.

RN-18 establece que el Administrador del Sistema no puede inactivarse a si mismo.

### 2.7 RESTABLECER CONTRASENA (ADMIN SISTEMA)

**Grafica 7. Vista[RestablecerContrasena] - AdminSistema**

Desde **Mas > Restablecer contrasena** puede asignar nuevamente la contrasena temporal configurada.

Al restablecer:

- La contrasena actual deja de funcionar.
- La cuenta requiere cambiar la contrasena en el siguiente ingreso.
- Los intentos fallidos vuelven a cero.
- Las sesiones anteriores se cierran.
- Los tokens se revocan.
- Se presenta la contrasena temporal una sola vez.

Mensaje literal:

- `Contrasena de {correo} restablecida exitosamente.`

Al cambiarla voluntariamente o por primera vez, la nueva contrasena debe cumplir:

- Mínimo 8 caracteres.
- Debe incluir letras.
- Debe incluir números.
- Máximo 72 caracteres.
- Debe ser distinta de la contrasena actual.
- Debe confirmarse.

Mensaje literal si la contrasena actual no es correcta:

- `La contrasena actual no es correcta.`

Mensaje literal de cambio exitoso:

- `Contrasena actualizada.`

### 2.8 ELIMINAR USUARIO (ADMIN SISTEMA)

**Grafica 8. Vista[EliminarUsuario] - AdminSistema**

Solo puede eliminar fisicamente un usuario que este `BLOQUEADO` y no tenga operaciones registradas.

Si tiene movimientos, legalizaciones, ajustes o auditoria relevante, el sistema impide la eliminacion.

Mensaje literal:

- `Este usuario tiene operaciones registradas. Por trazabilidad no se puede eliminar: dejelo bloqueado o inactívelo.`

Tambien debe escribir el correo del usuario para confirmar.

Mensajes literales:

- `El correo escrito no coincide con el del usuario.`
- `Usuario {correo} eliminado.`

## 3. Matriz RBAC

| Rol | Acceso principal |
|---|---|
| ADMIN_SISTEMA | Usuarios, roles y bitacora. |
| ADMIN_MAESTROS | Clientes, productos, bodegas y ubicaciones. |
| SUPERVISOR | BL, aforos, ajustes y despacho. |
| ANALISTA | Legalizaciones, ordenes de salida y consultas. |
| OPERARIO | Recepcion, ubicacion, aforo y picking desde la aplicacion movil. |
| GERENTE | Consultas, reportes e historicos con acceso de lectura. |

El acceso web esta restringido a los roles distintos de `OPERARIO`. El canal movil esta restringido a `OPERARIO`.

Este rol no ejecuta CUS-001, CUS-002 ni CUS-003. Estas responsabilidades corresponden al Administrador de Maestros.

## 4. Proteccion del administrador

La cuenta Administrador del Sistema no puede:

- Cambiarse su propio rol.
- Bloquearse a si misma.
- Inactivarse a si misma.
- Eliminarse a si misma.

Debe existir al menos un Administrador del Sistema activo.

Las contrasenas se protegen mediante bcrypt. La configuracion de usuarios utiliza el costo 12.

Los intentos fallidos bloquean la cuenta despues de cinco intentos fallidos, salvo configuracion administrativa no visible en esta pantalla.

RN-18 establece que el ADMIN_SISTEMA no puede inactivarse a si mismo.

## 5. Bitacora de auditoria

### 5.1 CONSULTAR BITACORA (ADMIN SISTEMA)

**Grafica 9. Vista[ConsultarBitacora] - AdminSistema**

La bitacora esta diseñada como un registro de solo insercion.

El modelo `Auditoria` impide actualizaciones y eliminaciones.

La base de datos tambien implementa bloqueos SQL contra UPDATE, DELETE y TRUNCATE.

La retencion diseñada es de cinco años.

Eventos registrados:

- Inicio de sesion.
- Inicio de sesion fallido.
- Usuario bloqueado por intentos fallidos.
- Cambio de contrasena.
- Contrasena restablecida.
- Cambios de nombre.
- Cambios de correo.
- Cambios de rol.
- Cambios de estado.
- Altas, modificaciones e inactivaciones de registros operativos.

RN-55 a RN-57 indican la consulta de auditoria con filtros por fecha, usuario y accion.

`[REVISAR]` No existe actualmente una ruta, controlador, vista, exportador o consulta web implementados para consultar o exportar la bitacora en la seccion actual del proyecto.

Aunque el menu contiene el elemento **Bitacora del sistema**, no existe en `routes/web.php` la ruta `auditoria.index`.

Por lo tanto:

- No se puede documentar una vista implementada de filtros.
- No se puede documentar un archivo Excel descargable.
- No existe evidencia implementada de exportacion XLS.

### 5.2 EXPORTAR BITACORA (ADMIN SISTEMA)

**[REVISAR]**

La funcionalidad de exportar la bitacora a Excel no esta implementada en las rutas, controladores o vistas analizadas.

Solo se documenta el histórico de legalizaciones como exportacion disponible:

- Excel.
- CSV.

No se debe presentar esa funcionalidad como parte de CUS-018 hasta que exista su implementacion.

## 6. Explicacion por caso de uso

### CUS-004: Administrar usuarios y roles

#### Crear usuario

1. Ingrese a **Administracion > Usuarios**.
2. Seleccione **Nuevo usuario**.
3. Digite el nombre completo.
4. Digite el correo.
5. Seleccione uno de los seis roles.
6. Seleccione **Crear usuario**.
7. Copie la contrasena temporal mostrada una sola vez.
8. Entreguela al usuario de forma confidencial.

#### Asignar rol

1. Seleccione **Editar**.
2. Cambie el nombre, correo o rol.
3. Seleccione **Guardar cambios**.
4. El usuario debera volver a ingresar si cambia de rol.

#### Activar usuario

1. Encuentre el usuario inactivo o bloqueado.
2. Seleccione **Reactivar** o **Desbloquear**.
3. El sistema cambia el estado a `ACTIVO`.
4. Los intentos fallidos se reinician.

#### Bloquear usuario

1. Seleccione **Mas**.
2. Seleccione **Bloquear usuario**.
3. Confirme la accion.

Una cuenta tambien se bloquea automaticamente al alcanzar cinco intentos fallidos.

#### Inactivar usuario

1. Seleccione **Mas**.
2. Seleccione **Inactivar usuario**.
3. Confirme la accion.

No puede inactivarse a si mismo ni eliminar al ultimo Administrador del Sistema activo.

#### Restablecer contrasena

1. Seleccione **Mas**.
2. Seleccione **Restablecer contrasena**.
3. Confirme la accion.
4. Copie la contrasena temporal mostrada una sola vez.
5. Entreguela al usuario de forma confidencial.

### CUS-018: Bitacora de auditoria

La bitacora conserva los eventos operativos y administrativos.

Es de append-only:

- No permite edición.
- No permite eliminacion.
- No permite purga manual.
- Los registros se conservan por cinco años segun el diseño.

Los eventos incluyen usuario causante, sujeto afectado, accion, propiedades e IP.

`[REVISAR]` La consulta web, los filtros por fecha, usuario y accion, y la exportacion a Excel no estan implementados en el codigo actual.
