# Manual de usuario - Rol Supervisor

## 1. Introduccion al rol

Como Supervisor, usted dirige la operacion diaria de la bodega desde la interfaz web de Kosmos WMS. Sus responsabilidades principales son registrar los manifiestos de los BL, activar los aforos, supervisar la cuarentena, registrar legalizaciones y crear ordenes de salida. Usted supervisa el estado de la mercancia desde su recepcion hasta su disponibilidad para despacho.

Usted accede desde los modulos **Entrada**, **Control y legalizacion** y **Salida** del menu lateral. En **Entrada** puede administrar BL, aforos y etiquetas. En **Control y legalizacion** puede registrar legalizaciones, consultar el estado legal activo y revisar los historicos. En **Salida** puede crear y supervisar ordenes de salida.

La estructura operativa se interpreta desde la unidad hasta el cliente:

**Unidad -> Bulto -> Pallet -> BL -> Cliente**

La unidad o cantidad pertenece a una linea de producto dentro de un bulto. El bulto puede estar organizado dentro de un pallet. El pallet pertenece a una ubicacion de una bodega. El bulto y el pallet forman parte de un BL, y el BL pertenece a un cliente importador.

El Supervisor no ejecuta el picking. El Operario realiza la asignacion, cuenta, confirma y finaliza el picking desde la aplicacion movil. Usted puede supervisar el avance, liberar una orden, devolver lineas a picking o autorizar un cierre parcial desde la interfaz web.

El sistema aplica un candado: **solo la mercancia en estado LEGALIZADA puede reservarse y salir de la bodega**. La mercancia en cuarentena no puede aparecer como disponible en una orden de salida.

## 2. Aspectos generales

### 2.1 GESTIONAR BL (SUPERVISOR)

**Grafica 1. Vista[GestionarBL] - Supervisor**

Acceda desde **Entrada > BL**.

La vista muestra los BL registrados con:

- Numero de BL.
- Codigo y razon social del cliente.
- Fecha de ingreso.
- Factura comercial.
- Numero de productos del manifiesto.
- Bultos esperados.
- Estado.
- Acciones disponibles.

Puede buscar por numero de BL o factura comercial, filtrar por cliente y filtrar por estado.

Los estados mostrados por el sistema son `PROGRAMADO`, `EN_RECEPCION`, `RECIBIDO`, `DESPACHADO_PARCIAL` y `CERRADO`.

Botones disponibles:

- **Nuevo BL**: abre el formulario de registro.
- **Filtrar**: aplica los filtros.
- **Limpiar**: elimina los filtros.
- **Ver**: abre el detalle del BL.
- **Editar**: disponible mientras el BL esta `PROGRAMADO`.
- **Eliminar**: disponible solo mientras el BL esta `PROGRAMADO` y aun no tiene bultos ni pallets.

### 2.2 CREAR BL (SUPERVISOR)

**Grafica 2. Vista[CrearBL] - Supervisor**

Acceda desde **Nuevo BL** en la vista de BL.

Campos de la cabecera:

| Campo | Validacion |
|---|---|
| Numero de BL | Obligatorio, minimo 4 caracteres y maximo 30. Se convierte a mayusculas y se eliminan los espacios. Solo admite letras, numeros, guion, barra y punto. Debe ser unico. |
| Cliente | Obligatorio. Debe estar activo. |
| Fecha de ingreso | Obligatoria. Campo de fecha. |
| Factura comercial | Obligatoria, maximo 50 caracteres. |

Mensaje literal de validacion:

- `El numero de BL solo admite letras, numeros, guion, barra y punto (sin espacios).`

#### Preinspeccion

| Campo | Validacion |
|---|---|
| Fecha | Opcional. No puede ser posterior a hoy. |
| Acta | Opcional. Debe ser PDF, JPG, JPEG o PNG. Maximo 10 MB. |

#### Manifiesto

Debe existir al menos un producto. Puede registrar desde uno hasta 200 productos en el manifiesto.

| Campo | Validacion |
|---|---|
| Producto | Obligatorio. Debe pertenecer al cliente seleccionado y estar activo. Un mismo producto no puede repetirse en el manifiesto. |
| Bultos esperados | Obligatorio, numero entero entre 1 y 99999. |
| Unidades esperadas | Obligatorio, numerico, mayor que cero, maximo 3 decimales. |
| Peso bruto (kg) | Obligatorio, numerico, mayor que cero, maximo 3 decimales. |

Mensajes literales:

- `Agregue al menos un producto al manifiesto.`
- `El producto del renglon :position esta repetido: use un solo renglon por producto.`
- `El producto del renglon :position no esta activo o no es de este cliente.`

Los decimales pueden ingresarse con coma o punto.

Botones disponibles:

- **Agregar producto**: agrega un renglon al manifiesto.
- **Quitar**: elimina un renglon.
- **Cancelar**: vuelve a la lista sin guardar.
- **Registrar BL**: crea el BL y el manifiesto.

Mensaje literal de exito:

- `BL {numero} registrado.`

El nuevo BL nace en estado `PROGRAMADO`. Solo comienza la recepcion cuando el Operario inicia la recepcion desde la aplicacion movil.

### 2.3 DETALLE Y EDICION DE BL (SUPERVISOR)

**Grafica 3. Vista[DetalleBL] - Supervisor**

Acceda desde el numero de BL en la lista.

La vista muestra el numero y estado del BL, el cliente, la fecha de ingreso, la factura comercial, el NIT del cliente, la cantidad de bultos y pallets recibidos, la observacion de recepcion si existe, el manifiesto y la preinspeccion.

El manifiesto presenta SKU, descripcion, bultos esperados, unidades esperadas y peso bruto.

Botones disponibles:

- **Editar**: disponible solo mientras el BL esta `PROGRAMADO`.
- **Eliminar**: disponible solo si todavia no tiene bultos ni pallets.
- **Descargar**: descarga el acta de preinspeccion privada.
- **Guardar preinspeccion**: guarda la fecha y el acta cuando el estado permite modificarla.

Mensajes literales de exito:

- `BL {numero} actualizado.`
- `Preinspeccion guardada.`
- `BL {numero} eliminado.`

Reglas aplicables:

- **RN-19:** el BL contiene una cabecera y un manifiesto de productos. `[REVISAR: el codigo identifica esta estructura dentro de CUS-005.]`
- **RN-20:** el BL debe pertenecer a un cliente activo y los productos deben pertenecer a ese cliente. `[REVISAR: el identificador RN-20 no aparece literalmente en el proyecto.]`
- **RN-21:** el BL nace `PROGRAMADO` y solo puede modificarse o eliminarse antes de comenzar o finalizar la recepcion. `[REVISAR: el codigo identifica esta restriccion como B2/B6/FA-03.]`

### 2.4 GESTIONAR AFOROS (SUPERVISOR)

**Grafica 4. Vista[GestionarAforos] - Supervisor**

Acceda desde **Entrada > Aforos**.

La vista muestra el identificador `AFO-{id}`, BL, cliente, lineas contadas, fecha de activacion, estado y accion **Ver**.

Puede buscar por numero de BL y filtrar por estado.

Botones disponibles:

- **Activar aforo**: abre la seleccion de BL y bultos.
- **Filtrar**.
- **Limpiar**.
- **Ver**.

### 2.5 ACTIVAR AFORO (SUPERVISOR)

**Grafica 5. Vista[ActivarAforo] - Supervisor**

Acceda desde **Activar aforo**.

El sistema permite seleccionar unicamente BL en estado `RECIBIDO` o `DESPACHADO_PARCIAL`, sin otro aforo `EN_PROCESO`.

Paso 1:

1. Seleccione el BL.
2. Seleccione **Ver bultos**.

Paso 2:

- El sistema muestra los bultos `UBICADOS` del BL.
- Todos los bultos elegibles aparecen seleccionados de forma predeterminada.
- Puede marcar o desmarcar bultos individualmente.
- Puede seleccionar **Todos**.
- Los bultos con unidades reservadas aparecen deshabilitados.

Al activar el aforo:

- El BL queda asociado al aforo.
- Los bultos seleccionados pasan a estado `EN_AFORO`.
- Los Operarios pueden contar las lineas desde la aplicacion movil.
- Los bultos quedan bloqueados para movimientos y legalizacion mientras dure el aforo.

Validaciones:

- Debe elegir al menos un bulto.
- Maximo 2000 bultos en la solicitud.
- Los bultos deben pertenecer al BL elegido.
- Los bultos deben estar `UBICADOS`.
- No pueden tener unidades reservadas.

Mensaje literal:

- `Elija al menos un bulto para el aforo.`

Mensaje literal de exito:

- `Aforo AFO-{id} activado. Los Operarios ya pueden contar desde la app.`

### 2.6 DETALLE DE AFORO (SUPERVISOR)

**Grafica 6. Vista[DetalleAforo] - Supervisor**

Acceda desde el identificador del aforo en la lista.

La vista muestra estado del aforo, BL y cliente, lineas contadas y pendientes, lineas con diferencia, seriales generados y el detalle de bulto, pallet, bodega, producto, manifiesto, conteo y diferencia.

Botones disponibles:

- **Reporte PDF**: disponible cuando el aforo fue cerrado.
- **Reporte Excel**: disponible cuando el aforo fue cerrado.
- **Cancelar aforo**.
- **Cerrar aforo**.

**Cerrar aforo** solo se habilita cuando todas las lineas estan contadas.

Al cerrar:

- Se aplican los conteos.
- Se genera un movimiento `AFORO` en cuarentena cuando existe diferencia.
- Se genera el reporte de diferencias en PDF y Excel.
- Los bultos pasan de `EN_AFORO` a `AFORADO`.

Mensaje literal de exito:

- `Aforo cerrado: las cantidades quedaron corregidas y el reporte de diferencias esta listo.`

Al cancelar:

- Los conteos no se aplican.
- Los seriales generados por ese aforo se eliminan.
- Los bultos vuelven a `UBICADO` o `RECIBIDO`, segun tengan pallet ubicado.
- Los resultados quedan registrados en la bitacora.

Mensaje literal de exito:

- `Aforo cancelado: los conteos no se aplicaron y los bultos volvieron a UBICADO.`

Si el conteo es menor que la cantidad ya legalizada, el sistema bloquea el cierre. En ese caso, el sistema ofrece la opcion **Registrar ajuste** cuando esta habilitada.

Reglas aplicables:

- **RN-31:** solo se puede iniciar aforo en BL `RECIBIDO` o `DESPACHADO_PARCIAL`. `[REVISAR: el identificador RN-31 no aparece literalmente en el proyecto.]`
- **RN-32:** solo participan bultos `UBICADOS` y sin unidades reservadas. `[REVISAR: el proyecto identifica estas restricciones como A1-A4.]`
- **RN-33:** cerrar requiere contar todas las lineas; cancelar descarta los conteos. `[REVISAR: el identificador RN-33 no aparece literalmente en el proyecto.]`

### 2.7 GESTIONAR LEGALIZACIONES (SUPERVISOR)

**Grafica 7. Vista[GestionarLegalizaciones] - Supervisor**

Acceda desde **Control y legalizacion > Legalizaciones**.

La vista muestra consecutivo `LEG-...`, fecha y hora, BL y cliente, tipo y numero de autorizacion, lineas legalizadas y usuario que registro la operacion.

Puede buscar por consecutivo, numero de autorizacion o numero de BL y filtrar por cliente.

Botones disponibles:

- **Nueva legalizacion**.
- **Filtrar**.
- **Limpiar**.
- **Descargar soporte** desde el detalle.

La legalizacion es inmutable. No puede editarla ni eliminarla. Un error se corrige mediante un ajuste de inventario.

### 2.8 CREAR LEGALIZACION - ASISTENTE DE CUATRO PASOS

**Grafica 8. Vista[CrearLegalizacion] - Supervisor**

Acceda desde **Nueva legalizacion** o desde **Legalizar este BL** en el detalle del estado legal.

El asistente tiene estos pasos:

1. **BL**
2. **Carrito**
3. **Autorizacion**
4. **Confirmar**

#### Paso 1: seleccionar BL

El sistema muestra solo BL en estado `RECIBIDO` o `DESPACHADO_PARCIAL`, con unidades en cuarentena y con bultos que no estan anulados.

Mensajes:

- `No hay BL recibidos con unidades en cuarentena.`
- `El BL elegido no esta RECIBIDO o DESPACHADO_PARCIAL, o ya no tiene unidades en cuarentena.`

Seleccione el BL y **Cargar bultos**.

#### Paso 2: carrito de legalizacion

**Grafica 9. Vista[CarritoLegalizacion] - Supervisor**

El asistente permite legalizar por tres modos:

##### Modo A - Bulto completo

Agrega toda la cuarentena de un bulto.

- Todas las lineas del bulto pasan a legalizadas.
- Si una linea tiene seriales, tambien se legalizan todos sus seriales en cuarentena.

No puede usar este modo si el bulto esta `ANULADO`, esta en aforo, el pallet no esta ubicado o ya agrego unidades del mismo bulto al carrito.

##### Modo B - Cantidad

Agrega una cantidad de una linea no serializada.

- `UND`: la cantidad debe ser un numero entero.
- `KG` y `LT`: admite hasta 3 decimales.
- La cantidad debe ser mayor que cero.
- La cantidad no puede superar lo libre en cuarentena.

##### Modo C - Serial

Agrega seriales individuales de una linea serializada.

- La linea debe tener seriales.
- Puede elegir seriales individualmente.
- Puede usar **Elegir todos**.
- Puede escanear o escribir los codigos.

Mensajes literales del carrito:

- `Escriba una cantidad mayor que cero, con maximo 3 decimales.`
- `El producto se maneja en unidades (UND): la cantidad debe ser entera.`
- `La cantidad supera lo que esta en cuarentena`
- `La linea tiene seriales: legalice el bulto completo o escanee los seriales (Modo C).`
- `El codigo no esta en cuarentena en este BL.`
- `Agregue al menos un bulto, una cantidad o un serial.`

El **Carrito** muestra los items agregados, permite quitar uno individualmente, permite **Vaciar** y se guarda temporalmente en el navegador.

El carrito acepta maximo 500 items.

Boton disponible:

- **Siguiente: autorizacion**.

#### Paso 3: datos de autorizacion

**Grafica 10. Vista[AutorizacionLegalizacion] - Supervisor**

Campos obligatorios:

| Campo | Validacion |
|---|---|
| Tipo de documento | Obligatorio. |
| Numero de autorizacion | Obligatorio, maximo 60 caracteres. |
| Fecha de autorizacion | Obligatoria. |
| Soporte | Obligatorio. PDF, JPG o PNG. Maximo 10 MB. |

Tipos disponibles:

- Resolucion de nacionalizacion.
- Visto bueno (VoBo).
- Declaracion de importacion.
- Otro.

El sistema verifica si el numero de autorizacion ya fue usado. Esta repeticion no impide continuar.

Mensajes literales:

- `Este numero ya se uso en ... Puede continuar si es correcto.`
- `Adjunte el soporte de la autorizacion (PDF, JPG o PNG, maximo 10 MB).`
- `El soporte debe ser PDF, JPG o PNG.`
- `El soporte no puede superar 10 MB.`

#### Paso 4: confirmar

La vista muestra el BL, las lineas incluidas, las unidades por unidad de medida, el tipo de documento, el numero de autorizacion, la fecha y el nombre del soporte.

Botones:

- **Volver**.
- **Registrar legalizacion**.

Mensaje literal de exito:

- `Legalizacion {consecutivo} registrada.`

Al registrar:

- Se crea una legalizacion inmutable.
- Se genera el consecutivo.
- La mercancia pasa de cuarentena a legalizada.
- Se registran los movimientos en el kardex.
- El numero de autorizacion se conserva para el historico.

Reglas aplicables:

- **RN-34:** una legalizacion puede cubrir un solo BL y usar bulto completo, cantidad o serial. `[REVISAR: el proyecto identifica estos modos como L4, L5 y L6.]`
- **RN-35:** solo puede legalizarse mercancia ubicada y no anulada. `[REVISAR: el proyecto identifica esta regla como L3.]`
- **RN-36:** el soporte es obligatorio y el numero repetido genera aviso no bloqueante. `[REVISAR: el proyecto identifica esta regla como L12 y L14.]`

### 2.9 DETALLE DE LEGALIZACION (SUPERVISOR)

**Grafica 11. Vista[DetalleLegalizacion] - Supervisor**

La vista muestra consecutivo, BL y cliente, tipo y numero de autorizacion, fecha de autorizacion, usuario y fecha de registro, lineas y numero de seriales, bulto, pallet, bodega, SKU, cantidad y seriales.

Botones disponibles:

- **Descargar soporte**.
- **Soporte** desde el historico.

Mensaje si el numero fue utilizado previamente:

- `Este numero de autorizacion tambien aparece en: {legalizaciones}.`

Esta vista es de solo lectura.

### 2.10 ESTADO LEGAL ACTIVO / CUARENTENA (SUPERVISOR)

**Grafica 12. Vista[EstadoLegal] - Supervisor**

Acceda desde **Control y legalizacion > Estado legal**.

La vista muestra unicamente BL que todavia tienen unidades en cuarentena.

Puede filtrar por cliente, numero de BL, dias desde y dias hasta.

Los indicadores son:

- Rojo: `Cuarentena total`; no hay cantidad legalizada.
- Amarillo: `Cuarentena parcial`; existe una parte ya legalizada.
- Azul: `En aforo`; el BL tiene un aforo en proceso.

La tabla muestra estado, cliente, BL, fecha de ingreso, dias desde el ingreso, preinspeccion, discrepancia de bultos y cuarentena frente a cantidad recibida.

Mensaje cuando no hay resultados:

- `No hay BL con unidades en cuarentena con estos filtros.`

Botones:

- **Filtrar**.
- **Limpiar**.
- El numero de BL abre el detalle.

**Nota:** `[REVISAR] el menu de codigo contiene un acceso llamado “Cuarentena”, pero su ruta no aparece registrada en el archivo web analizado. La vista implementada se encuentra registrada como “Estado legal”.`

### 2.11 DETALLE DE CUARENTENA POR BL (SUPERVISOR)

**Grafica 13. Vista[DetalleEstadoLegal] - Supervisor**

La vista muestra BL, cliente e ingreso, dias desde el ingreso, estado del BL, cuarentena, cantidad legalizada, cantidad recibida, preinspeccion y discrepancia de bultos.

El detalle presenta bulto, estado del bulto, pallet, lugar, producto, cantidad recibida, cantidad legalizada y cantidad en cuarentena.

Botones disponibles:

- **Legalizar este BL**: disponible si el BL esta `RECIBIDO` o `DESPACHADO_PARCIAL` y todavia tiene cuarentena.

Mensajes de estado:

- `Hay un aforo en proceso.`
- `Nada legalizado todavia.`
- `Legalizacion parcial.`
- `Todo legalizado: el BL ya no aparece en el estado legal activo.`

Regla aplicable:

- **RN-37:** el dashboard muestra solo BL pendientes con unidades en cuarentena y permite filtros por cliente, BL y antiguedad. `[REVISAR: el identificador RN-37 no aparece literalmente en el proyecto.]`

### 2.12 HISTORICO DE LEGALIZACIONES (SUPERVISOR)

**Grafica 14. Vista[HistoricoLegalizaciones] - Supervisor**

Acceda desde **Control y legalizacion > Historicos**.

El historico es de solo lectura. No permite modificar ni borrar legalizaciones.

Puede filtrar por desde, hasta, cliente, BL y numero de autorizacion.

Puede exportar los resultados a **Excel** o **CSV**.

Los filtros aplicados a la lista se utilizan tambien en la exportacion.

La tabla muestra fecha y hora, consecutivo, usuario, BL y cliente, numero de bultos, unidades y seriales, tipo y numero de autorizacion y accion **Soporte**.

Mensaje de la vista:

- `Registro de solo lectura para auditoria. Nada se borra: se conserva al menos 5 anos.`

Al abrir una legalizacion desde el historico, aparece la misma informacion detallada que en CUS-010, pero sin acciones de modificacion.

Reglas aplicables:

- **RN-38:** el historico conserva las legalizaciones y sus datos. `[REVISAR: el identificador RN-38 no aparece literalmente en el proyecto.]`
- **RN-39:** los filtros son rango de fechas, cliente, BL y numero de autorizacion. `[REVISAR: el proyecto identifica estos filtros como H1-H3.]`
- **RN-40:** la exportacion conserva los mismos filtros que la consulta. `[REVISAR: el proyecto identifica la exportacion como H2.]`

### 2.13 GESTIONAR ORDENES DE SALIDA (SUPERVISOR)

**Grafica 15. Vista[GestionarOrdenesSalida] - Supervisor**

Acceda desde **Salida > Ordenes de salida**.

La vista muestra consecutivo, fecha de creacion, usuario creador, cliente, destinatario, fecha estimada, lineas, estado y Operario asignado.

Estados disponibles:

- `PENDIENTE_PICKING`
- `EN_PICKING`
- `DESPACHADO`
- `DESPACHADO_PARCIAL`
- `ANULADA`

Puede buscar por numero de orden, destinatario o BL, filtrar por cliente y filtrar por estado.

Botones disponibles:

- **Nueva orden de salida**.
- **Filtrar**.
- **Limpiar**.
- Seleccionar el consecutivo para abrir el detalle.

### 2.14 CREAR ORDEN DE SALIDA (SUPERVISOR)

**Grafica 16. Vista[CrearOrdenSalida] - Supervisor**

Acceda desde **Nueva orden de salida**.

#### Paso 1: seleccionar cliente

Solo se muestran clientes activos con mercancia legalizada disponible.

Si no hay clientes disponibles, el sistema muestra:

- `Ningun cliente activo tiene mercancia legalizada disponible para despachar.`
- `El cliente esta inactivo o no tiene mercancia legalizada disponible para despachar (EX-04).`

Seleccione el cliente y **Cargar mercancia**.

**Candado del sistema:** unicamente puede seleccionarse mercancia legalizada disponible. No pueden salir mercancia en cuarentena, reservada, despachada, de bultos anulados, de bultos en aforo o de pallets que no estan ubicados.

#### Paso 2: seleccionar mercancia

**Grafica 17. Vista[SeleccionarMercanciaSalida] - Supervisor**

La mercancia se organiza por BL. Los BL se presentan por fecha de ingreso.

Botones disponibles:

- **Agregar todo el BL**.
- **Completo**.
- **Agregar** para cantidades parciales.
- **Elegir seriales**.
- Lector de codigos.

El sistema puede sugerir FIFO mediante el indicador `FIFO · mas antiguo`. Esta marca es una sugerencia y no obliga a utilizar el BL mas antiguo.

##### Tres modos de seleccion

**Modo completo - Bulto completo**

Selecciona todo el bulto cuando todas sus lineas estan legalizadas, no tiene reservas ni despachos y esta en un pallet ubicado.

**Modo parcial - Cantidad**

Selecciona una cantidad de una linea que no tiene seriales.

Validaciones:

- Mayor que cero.
- Maximo 3 decimales.
- `UND` debe ser entero.
- No puede superar lo disponible.
- No puede combinarse con el bulto completo si ya fue agregado.

Mensajes literales:

- `Escriba una cantidad mayor que cero, con maximo 3 decimales.`
- `El producto se maneja en unidades (UND): la cantidad debe ser entera.`
- `La cantidad supera lo disponible legalizado. Saldo: {cantidad} {unidad} (EX-01).`

**Modo serial**

Selecciona seriales individuales de una linea serializada.

- Solo incluye seriales `LEGALIZADO` y `DISPONIBLE`.
- Puede elegirlos individualmente.
- Puede usar **Elegir todos**.
- Puede escanear el serial.

Si escanea un bulto, puede agregarlo completo. Si escanea un serial, puede agregarlo individualmente.

##### Agregar todo el BL

**Agregar todo el BL** procesa todo el BL disponible:

- Agrega bultos completos cuando pueden salir completos.
- Agrega cantidades disponibles en lineas parciales.
- Agrega los seriales disponibles en lineas serializadas.

Mensaje literal:

- `BL {numero}: {cantidad} item(s) agregados al carrito.`

#### Paso 3: datos y carrito

**Grafica 18. Vista[CarritoOrdenSalida] - Supervisor**

El carrito muestra el tipo `COMPLETO`, `PARCIAL` o `SERIAL`, el bulto, el producto, el BL, la cantidad o seriales y el total por unidad de medida.

Puede quitar cada item o seleccionar **Vaciar**.

Campos finales:

| Campo | Validacion |
|---|---|
| Destinatario | Obligatorio, maximo 255 caracteres. |
| Fecha estimada de salida | Obligatoria. Debe ser igual o posterior a hoy. |

Mensaje literal:

- `La fecha estimada no puede ser anterior a hoy.`

Botones disponibles:

- **Vaciar**.
- **Generar orden de salida**.

Al generar la orden:

- Se crea el consecutivo.
- Se reservan las cantidades o seriales seleccionados.
- La orden queda en estado `PENDIENTE_PICKING`.
- No se genera todavia una salida fisica.

Mensaje literal de exito:

- `Orden de salida {consecutivo} generada: la mercancia quedo reservada.`

Mensajes literales del carrito:

- `Agregue al menos un bulto, una cantidad o un serial al carrito.`
- `Agregue mercancia al carrito y complete el destinatario y la fecha estimada (desde hoy).`

Reglas aplicables:

- **RN-41:** solo se puede crear una orden para un cliente activo con mercancia legalizada disponible. `[REVISAR: el identificador RN-41 no aparece literalmente en el proyecto.]`
- **RN-42:** se puede seleccionar bulto completo, cantidad parcial o serial. `[REVISAR: el proyecto identifica estos modos como O4 y O5.]`
- **RN-43:** generar una orden reserva la mercancia y no representa todavia el despacho fisico. `[REVISAR: el proyecto identifica esta reserva como O9/N1.]`
- **RN-44:** la fecha estimada no puede ser anterior a hoy. `[REVISAR: el identificador RN-44 no aparece literalmente en el proyecto.]`

### 2.15 DETALLE DE ORDEN DE SALIDA (SUPERVISOR)

**Grafica 19. Vista[DetalleOrdenSalida] - Supervisor**

La vista muestra consecutivo y estado, cliente y NIT, destinatario, fecha estimada, usuario creador, Operario asignado, fecha de despacho, avance del picking y lineas agrupadas por BL.

Por cada linea se muestra bulto, pallet, bodega y ubicacion, producto, tipo, cantidad solicitada, cantidad confirmada, cantidad despachada y seriales.

Botones disponibles segun el estado:

- **Nota de Entrega**.
- **Lista de picking (PDF)**.
- **Liberar orden**.
- **Devolver lineas marcadas**.
- **Cierre parcial**.
- **Anular orden**.

#### Liberar orden

Disponible en `EN_PICKING`.

- Devuelve la orden a `PENDIENTE_PICKING`.
- Libera al Operario actual.
- Conserva el avance confirmado.

Mensaje literal:

- `Orden {consecutivo} liberada: otro operario puede tomarla y continuar.`

#### Devolver lineas a picking

Permite marcar lineas con cantidad confirmada y devolverlas a estado pendiente.

Validacion:

- Debe marcar al menos una linea.

Mensajes literales:

- `Marque al menos una linea para devolver a picking.`
- `{cantidad} linea(s) devueltas a picking.`

#### Cierre parcial

Disponible si existe avance confirmado.

El Supervisor debe indicar un motivo de maximo 500 caracteres.

Al autorizar:

- Se despacha solo lo confirmado.
- Se libera la reserva de lo no recogido.
- La orden pasa a `DESPACHADO_PARCIAL`.
- Se conserva la Nota de Entrega solicitada frente a lo realmente despachado.

Mensaje literal:

- `Orden {consecutivo} despachada parcialmente: se libero la reserva de lo no recogido.`

#### Anular orden

Solo puede anularse una orden `PENDIENTE_PICKING` sin avance confirmado.

Debe indicar un motivo de maximo 500 caracteres.

Al anular:

- Se liberan todas las reservas.
- La orden queda `ANULADA`.
- No puede reabrirse.

Mensaje literal:

- `Orden {consecutivo} anulada: se liberaron las reservas.`

#### Documentos

- **Nota de Entrega**: corresponde a la salida despachada.
- **Lista de picking (PDF)**: documento interno de apoyo para recorrer la bodega. No sustituye la Nota de Entrega ni autoriza el despacho.

## 3. Explicacion por caso de uso

### CUS-005: Registrar BL

1. Ingrese a **Entrada > BL**.
2. Seleccione **Nuevo BL**.
3. Seleccione el cliente activo.
4. Digite el numero de BL, la fecha de ingreso y la factura comercial.
5. Si corresponde, registre la fecha de preinspeccion y adjunte el acta.
6. Agregue al menos un producto al manifiesto.
7. Para cada producto indique bultos esperados, unidades esperadas y peso bruto.
8. Seleccione **Registrar BL**.

El resultado esperado es un BL creado en estado `PROGRAMADO` con el mensaje `BL {numero} registrado.` y el manifiesto asociado al cliente seleccionado.

Puede editar el BL mientras permanezca `PROGRAMADO`. Puede eliminarlo solo si todavia no tiene bultos ni pallets.

### CUS-009: Autorizar aforo

1. Ingrese a **Entrada > Aforos**.
2. Seleccione **Activar aforo**.
3. Seleccione un BL `RECIBIDO` o `DESPACHADO_PARCIAL`.
4. Seleccione **Ver bultos**.
5. Marque los bultos `UBICADOS` que deben contar.
6. Seleccione **Activar aforo**.
7. Entregue el conteo al Operario desde la aplicacion movil.

Durante el aforo:

- Los bultos seleccionados pasan a `EN_AFORO`.
- El Operario registra las cantidades y, si corresponde, los seriales.
- Usted supervisa el porcentaje de lineas contadas.
- Si todas las lineas estan contadas, puede cerrar el aforo.
- Si decide cancelar, los conteos no se aplican.

El cierre genera el reporte de diferencias en PDF y Excel. El conteo no puede cerrar si alguna linea esta por debajo de la cantidad ya legalizada.

El Supervisor autoriza el aforo, pero no ejecuta el conteo movil.

### CUS-010: Legalizar mercancia

1. Ingrese a **Control y legalizacion > Legalizaciones**.
2. Seleccione **Nueva legalizacion**.
3. Seleccione el BL con unidades en cuarentena.
4. Cargue los bultos.
5. Agregue mercancia al carrito usando uno de los tres modos:
   - **A - Bulto completo**.
   - **B - Cantidad**.
   - **C - Serial**.
6. Revise el contenido del carrito.
7. Seleccione **Siguiente: autorizacion**.
8. Indique el tipo de documento, numero de autorizacion y fecha.
9. Adjunte el soporte.
10. Seleccione **Siguiente: confirmar**.
11. Confirme el registro.

El sistema pasa la cantidad seleccionada de cuarentena a legalizada. Solo el servidor valida nuevamente el BL, los bultos, las lineas y los seriales al confirmar.

La legalizacion es inmutable. Si se necesita corregir un registro, se debe utilizar un ajuste de inventario.

### CUS-011: Dashboard de cuarentena

1. Ingrese a **Control y legalizacion > Estado legal**.
2. Revise los BL con unidades en cuarentena.
3. Filtre por cliente, BL o rango de dias.
4. Identifique los indicadores:
   - Rojo: cuarentena total.
   - Amarillo: cuarentena parcial.
   - Azul: aforo en proceso.
5. Seleccione el numero de BL para consultar el detalle por bulto y producto.
6. Desde el detalle puede abrir **Legalizar este BL**.

El BL desaparece del estado legal activo cuando todas sus unidades quedan legalizadas.

### CUS-012: Historico de legalizaciones

1. Ingrese a **Control y legalizacion > Historicos**.
2. Filtre por fechas, cliente, BL o numero de autorizacion.
3. Revise el registro de solo lectura.
4. Abra una legalizacion para consultar el detalle.
5. Seleccione **Soporte** para descargar el documento autorizado.
6. Seleccione **Excel** o **CSV** para exportar las filas con los filtros aplicados.

El historico no permite modificacion ni eliminacion.

### CUS-013: Crear orden de salida

1. Ingrese a **Salida > Ordenes de salida**.
2. Seleccione **Nueva orden de salida**.
3. Seleccione un cliente activo con mercancia legalizada disponible.
4. Revise los BL disponibles y su mercancia.
5. Seleccione mercancia usando una o mas formas:
   - **Completo**: bulto completo.
   - **Cantidad**: cantidad parcial.
   - **Serial**: seriales individuales.
   - **Agregar todo el BL**: toda la disponibilidad compatible del BL.
6. Revise el carrito y elimine lo que no deba salir.
7. Digite el destinatario.
8. Digite una fecha igual o posterior a hoy.
9. Seleccione **Generar orden de salida**.

Resultado:

- Se genera una orden `PENDIENTE_PICKING`.
- La mercancia queda reservada.
- Solo un Operario puede ejecutar el picking desde la aplicacion movil.

El Supervisor no recoge ni confirma la mercancia fisicamente. Puede supervisar la orden, liberar al Operario, devolver lineas mal confirmadas, cerrar parcialmente o anular antes de que exista avance confirmado.

El candado de salida permanece activo: **si la mercancia no esta legalizada, disponible y ubicada, no puede agregarse a una orden de salida**.
