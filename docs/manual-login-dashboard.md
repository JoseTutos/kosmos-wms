# Manual de usuario - Login y Dashboard general

## 1. Login del Sistema

**Grafica 1. Vista[Login] - Kosmos**

La pantalla de ingreso es comun para todos los usuarios administrativos y es la unica puerta de entrada web. Permite autenticarse con el correo corporativo y la contrasena asignada.

Acceso:

1. Abra la direccion web de Kosmos WMS.
2. Digite el correo en el campo **Correo**.
3. Digite la contraseña en **Contrasena**.
4. Si lo necesita, seleccione el boton del ojo para mostrar o ocultar la contrasena.
5. Seleccione **Ingresar**.

Campos:

| Campo | Validacion |
|---|---|
| Correo | Obligatorio. Debe tener formato de correo y maximo 150 caracteres. Se elimina el espacio inicial o final y se convierte a minusculas. |
| Contrasena | Obligatoria. Texto, maximo 255 caracteres. |

Mensajes:

- Las credenciales invalidas usan el mensaje generado por el sistema: `Credenciales invalidas`.
- Si la cuenta esta bloqueada: `Usuario bloqueado`.
- Si la cuenta esta inactiva: `Usuario inactivo`.
- Si el rol no tiene acceso al canal utilizado: `Su rol no tiene acceso a la aplicación movil.` o `Su rol solo tiene acceso desde la aplicación movil.` segun corresponda.
- Si olvido la contrasena o la cuenta esta bloqueada, la pantalla indica: `Olvido su contrasena o su cuenta esta bloqueada? Contacte al Administrador del Sistema.`

Seguridad:

- Una cuenta alcanza el bloqueo despues de cinco intentos fallidos.
- Solo el Administrador del Sistema puede desbloquear manualmente la cuenta.
- La contrasena se almacena con bcrypt y una configuracion de costo 12.
- No existe opcion recordar sesion ni recuperacion por correo en el MVP.
- Al iniciar sesion correctamente, se regenera la sesion.
- Al cerrar sesion, la sesion se invalida y se regenera el token CSRF.

Si la cuenta requiere cambio de contrasena temporal, el sistema no permite continuar al dashboard hasta que el usuario complete el cambio.

El sistema aplica la segregacion de funciones desde el login:

- Los roles web admitidos son ADMIN_SISTEMA, ADMIN_MAESTROS, SUPERVISOR, ANALISTA y GERENTE.
- El rol OPERARIO solo puede ingresar por la aplicacion movil.
- El menu y las rutas posteriores siguen el rol asignado al usuario.

Después de ingresar con una contrasena definitiva, el sistema redirige al dashboard correspondiente al rol.

## 2. Dashboard por rol

**Grafica 2. Vista[Dashboard] - Kosmos**

El dashboard web se presenta en la vista Inicio. El sistema construye las tarjetas a partir del rol del usuario y solamente muestra enlaces cuya ruta exista.

El panel muestra:

- El nombre del usuario.
- El nombre completo del rol.
- La accion principal disponible para ese rol.
- Tarjetas agrupadas por modulo.

No se muestran contadores dinámicos en esta vista. `[REVISAR]` La vista contiene una nota de implementacion indicando que contadores como “BL en cuarentena” se añadiran cuando exista la consulta correspondiente.

### 2.1 DASHBOARD - ADMIN_MAESTROS

**Grafica 3. VistaDashboard - AdminMaestros**

Accion principal:

- **Nuevo cliente**.

Tarjetas disponibles en la sección Maestros:

| Tarjeta | Acceso |
|---|---|
| Clientes | Importadores, NIT y codigo corto. |
| Productos | SKU automatico e importacion CSV. |
| Bodegas | Bodegas, ubicaciones y ocupacion. |

El Administrador de Maestros no puede acceder a los modulos exclusivos de Administracion del Sistema, Entrada, Control y salida.

### 2.2 DASHBOARD - ADMIN_SISTEMA

**Grafica 4. VistaDashboard - AdminSistema**

Accion principal:

- **Nuevo usuario**.

Tarjetas disponibles en la sección Administracion:

| Tarjeta | Acceso |
|---|---|
| Usuarios | Cuentas, roles y accesos. |

El Administrador del Sistema no gestiona clientes, productos ni bodegas.

El menu tambien define la tarjeta **Bitacora del sistema**, compartida conceptualmente con el Gerente, pero la ruta de bitacora no aparece registrada actualmente en las rutas web analizadas.

### 2.3 DASHBOARD - SUPERVISOR

**Grafica 5. VistaDashboard - Supervisor**

Accion principal:

- **Registrar BL**.

Tarjetas disponibles:

#### Entrada

| Tarjeta | Acceso |
|---|---|
| BL | Registrar y consultar manifiestos. |
| Aforos | Activar y cerrar conteos detallados. |
| Etiquetas | Reimprimir con motivo. |

#### Control y legalizacion

| Tarjeta | Acceso |
|---|---|
| Legalizaciones | Por bulto, cantidad o serial. |
| Históricos | Legalizaciones registradas y soportes. |
| Ajustes de inventario | Correccion de inventario con motivo. |

`[REVISAR]` La tarjeta Cuarentena aparece en la configuracion del menu, pero su ruta no está registrada en el archivo web analizado. Por ello no se mostrará si `Route::has('cuarentena.index')` devuelve falso.

#### Salida

| Tarjeta | Acceso |
|---|---|
| Órdenes de salida | Crear, anular y cerrar parcial. |

El Supervisor no ejecuta el picking desde el dashboard web. El picking corresponde al Operario desde la aplicación movil.

### 2.4 DASHBOARD - ANALISTA

**Grafica 6. VistaDashboard - Analista**

En la implementación actual, no existe una accion principal definida para el rol ANALISTA.

Tarjetas disponibles según las rutas registradas:

#### Control y legalizacion

| Tarjeta | Acceso |
|---|---|
| Legalizaciones | Por bulto, cantidad o serial. |
| Históricos | Legalizaciones registradas y soportes. |

`[REVISAR]` La tarjeta Cuarentena aparece en la configuracion del menu, pero su ruta no está registrada actualmente.

#### Salida

| Tarjeta | Acceso |
|---|---|
| Ordenes de salida | Crear, consultar y anular. |

Las tarjetas de Consultas que aparecen en la configuracion del menu no se muestran si sus rutas no existen. Entre ellas están Inventario, Kardex e Historial de despachos.

### 2.5 DASHBOARD - OPERARIO

**Grafica 7. VistaDashboard - Operario**

El rol OPERARIO no tiene acceso al dashboard web.

El ingreso web rechaza al rol Operario y muestra que su acceso corresponde a la aplicación móvil.

En la aplicación móvil Flutter, el Inicio del Operario presenta cinco tarjetas:

| Tarjeta | Acceso |
|---|---|
| Recepcion | BL, bultos, pallets y cierre. |
| Ubicar o trasladar | Asistente de tres pasos por pallet. |
| Aforo | Conteo por linea y seriales. |
| Picking y despacho | Ruta por BL, escaneo y Nota de Entrega. |
| Reimprimir etiqueta | Etiquetas ZPL de bulto o pallet. |

La pantalla móvil tambien incluye el escaneo general de etiquetas.

### 2.6 DASHBOARD - GERENTE

**Grafica 8. VistaDashboard - Gerente**

En la implementación actual, no existe una accion principal definida para el rol GERENTE.

Tarjetas disponibles según las rutas registradas:

#### Control y legalizacion

| Tarjeta | Acceso |
|---|---|
| Legalizaciones | Consulta de legalizaciones. |
| Históricos | Legalizaciones registradas y soportes. |

La pantalla define acceso de consulta. La ruta de Estado legal permite mostrar solamente informacion vigente de cuarentena y sus bultos.

`[REVISAR]` Las tarjetas Cuarentena, Inventario, Kardex, Historial de despachos y Bitacora del sistema dependen de rutas que no están todas registradas actualmente. Por ello el dashboard solo puede mostrar las rutas que existen.

## 3. Comportamiento transversal

### 3.1 Inicio de sesion

1. El sistema valida el formato del correo y la contrasena.
2. El servicio de autenticacion busca la cuenta.
3. Se validan las credenciales.
4. Se verifica el estado ACTIVO.
5. Se verifica el acceso segun el canal web o móvil.
6. Si existe contrasena temporal, el usuario debe cambiarla.
7. El sistema inicia la sesion y redirige al dashboard.

### 3.2 Error de credenciales

Un correo inexistente y una contrasena incorrecta producen una respuesta equivalente para evitar revelar qué cuentas existen.

Las cuentas inactivas o bloqueadas solo muestran su estado después de ingresar una contrasena correcta.

### 3.3 Acceso por rol

El dashboard usa el rol guardado en el usuario. Los modulos visibles tambien se protegen con middleware de rol en las rutas.

Ocultar una tarjeta no reemplaza la autorizacion: si el usuario intenta acceder directamente a una ruta no permitida, el middleware rechaza la accion con estado HTTP 403.

Mensaje de acceso no autorizado:

- `Su rol no tiene permiso para esta accion.`

### 3.4 Cambio de contrasena temporal

Mientras el usuario tenga `debe_cambiar_password = true`, el sistema lo redirige a la pantalla de cambio de contrasena.

La nueva contrasena debe:

- Tener minimo 8 caracteres.
- Incluir letras.
- Incluir numeros.
- Tener maximo 72 caracteres.
- Ser distinta de la contrasena actual.
- Coincidir con la confirmacion.

Mensajes:

- `La contraseña actual no es correcta.`
- `Contraseña actualizada.`

### 3.5 Cuenta bloqueada o inactivada durante una sesion

Si el Administrador del Sistema bloquea o inactiva una cuenta mientras esta abierta:

- La sesion web se cierra.
- El usuario vuelve a la pantalla de login.
- La API revoca los tokens activos.

## 4. Resumen de segregacion

| Rol | Interfaz principal | Modulos principales |
|---|---|---|
| ADMIN_SISTEMA | Web | Usuarios y administracion. |
| ADMIN_MAESTROS | Web | Clientes, productos y bodegas. |
| SUPERVISOR | Web | BL, aforos, legalizacion y salida. |
| ANALISTA | Web | Legalizacion y salida. |
| OPERARIO | Aplicacion movil | Recepcion, ubicacion, aforo y picking. |
| GERENTE | Web | Consultas e historicos disponibles. |

El dashboard no otorga permisos por sí mismo. El login identifica al usuario y el middleware asigna el acceso permitido a cada ruta.
