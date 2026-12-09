# Manual de operación móvil - Operario de bodega

## 1. Introduccion al rol

Como Operario de bodega, usted ejecuta las operaciones fisicas mediante la aplicación móvil Flutter de Kosmos WMS. Usted no utiliza las vistas web administrativas ni puede realizar legalizaciones, reportes ni cierres parciales; esas acciones corresponden al Supervisor.

La aplicación presenta botones táctiles grandes, escaneo por pistola HID o cámara, entrada manual y retroalimentacion sonora:

- Beep verde y vibración breve: operación aceptada.
- Beep rojo y vibración larga: rechazo o error.

La aplicación admite estos identificadores:

- Pallet: `PLT-DDMMAA-0000`.
- Bulto: `BUL-DDMMAA-0000`.
- Serial: `{SKU}-0000`, por ejemplo `ACME-00001-0001`.

Las operaciones se confirman contra el servidor. Si pierde la conexión, la aplicación muestra el estado sin red y deshabilita las operaciones pendientes.

## 2. Aspectos generales

### 2.1 PANTALLA DE INICIO (OPERARIO - APP MOVIL)

**Grafica 1. Pantalla[Inicio] - Operario**

Acceda después de iniciar sesion con una cuenta cuyo rol sea `OPERARIO`.

La pantalla presenta cinco modulos:

1. Recepcion.
2. Ubicar o trasladar.
3. Aforo.
4. Picking y despacho.
5. Reimprimir etiqueta.

También dispone de:

- Actualizacion de contadores.
- Cambio de contrasena.
- Cierre de sesion.
- Escaneo general de etiqueta.

Al escanear un codigo:

- Un pallet puede enviar directamente a ubicacion.
- Un bulto puede enviar a reimpresion.
- Un serial muestra SKU, estado legal y bulto.
- Una bodega muestra nombre y ocupacion.
- Una ubicacion muestra su estado y codigo.

### 2.2 PANTALLA DE ESCANEO GENERAL (OPERARIO - APP MOVIL)

**Grafica 2. Pantalla[EscaneoGeneral] - Operario**

Puede utilizar:

- Pistola Bluetooth HID.
- Camara.
- Entrada manual.

El listener HID distingue el ritmo rapido de escaneo de la digitacion manual. El código debe terminar con Enter.

La aplicación evita procesar el mismo codigo dentro de 600 milisegundos.

Resultados posibles:

- Beep verde y vibración breve: identificacion exitosa.
- Beep rojo y vibración larga: codigo rechazado o inexistente.
- Mensaje con el estado del pallet, bulto, serial, bodega o ubicación.

## 3. CUS-006: Recibir mercancia y armar pallets

### 3.1 SELECCIONAR BL (OPERARIO - APP MOVIL)

**Grafica 3. Pantalla[SeleccionarBLRecepcion] - Operario**

Acceda desde **Recepcion** en Inicio.

La lista muestra BL en estado `PROGRAMADO` o `EN_RECEPCION`.

Puede:

- Buscar por numero de BL.
- Escanear el BL con camara.
- Escanear el BL mediante pistola HID.
- Actualizar la lista.
- Seleccionar un BL para abrir su recepción.

Al escanear un BL existente, la aplicación abre automáticamente su detalle.

### 3.2 RECEPCION DEL BL (OPERARIO - APP MOVIL)

**Grafica 4. Pantalla[RecepcionBL] - Operario**

La vista muestra:

- Numero y estado del BL.
- Cliente.
- Bultos esperados y recibidos.
- Bultos sin pallet.
- Unidades recibidas y esperadas.
- Peso recibido y esperado.
- Pallets abiertos, cerrados y ubicados.

Si el BL está `PROGRAMADO`, seleccione **Iniciar recepción**.

Si está `EN_RECEPCION`, dispone de:

- Nuevo bulto.
- Nuevo pallet.
- Armar o consultar pallet.
- Reimprimir etiqueta.
- Finalizar recepción.

En tablet, el registro de bulto puede mostrarse como panel lateral. En teléfono, se abre desde **Nuevo bulto**.

### 3.3 REGISTRAR BULTO (OPERARIO - APP MOVIL)

**Grafica 5. Pantalla[RegistrarBulto] - Operario**

Campos disponibles:

- Producto del BL.
- Cantidad.
- Peso bruto.
- Repetir bulto.
- Pallet abierto opcional.

Para registrar:

1. Seleccione el producto del manifiesto.
2. Indique la cantidad.
3. Indique el peso bruto.
4. Indique la cantidad de bultos identicos.
5. Opcionalmente indique un pallet abierto.
6. Seleccione **Guardar e imprimir etiqueta**.

Validaciones:

- El peso debe ser mayor que cero.
- Puede repetir entre 1 y 50 bultos.
- No puede repetir el mismo producto dentro del mismo bulto.
- Los productos `UND` requieren cantidades enteras.
- El producto debe pertenecer al BL.
- El botón queda habilitado solo con conexión.

El bulto puede contener varios productos del mismo BL. El pallet no puede mezclar productos de diferentes BL.

Al guardar:

- Se genera uno o varios códigos `BUL-DDMMAA-0000`.
- Se imprime la etiqueta ZPL.
- La aplicación muestra el resultado de impresión.
- Puede reintentar la impresión sin volver a registrar el bulto.

Mensajes operativos:

- `Ingrese un peso bruto mayor a 0 kg.`
- `Repeticiones válidas entre 1 y 50.`
- `Seleccione el producto de la línea {n}.`
- `No puede repetir el mismo producto en el mismo bulto.`
- `Ingrese una cantidad mayor a 0 en la línea {n}.`
- `El producto {SKU} es UND y solo acepta cantidades enteras.`

### 3.4 ARMAR PALLET (OPERARIO - APP MOVIL)

**Grafica 6. Pantalla[ArmarPallet] - Operario**

Puede crear un pallet nuevo o escanear un pallet existente.

Al crear un pallet:

- Se genera `PLT-DDMMAA-0000`.
- Se puede imprimir su etiqueta ZPL.
- El pallet queda asociado al BL actual.

Para asociar un bulto:

1. Seleccione o escanee el pallet.
2. Escanee `BUL-DDMMAA-0000`.
3. Confirme que el bulto aparece en la lista.

El sistema impide mezclar BL dentro del mismo pallet.

Acciones disponibles:

- Retirar un bulto de un pallet abierto.
- Cerrar pallet.
- Reabrir pallet antes de ubicarlo.
- Eliminar pallet vacío.
- Ir a ubicar pallet.
- Reimprimir etiqueta PLT.

No puede agregar ni retirar bultos después de ubicar o despachar el pallet.

### 3.5 FINALIZAR RECEPCION (OPERARIO - APP MOVIL)

**Grafica 7. Pantalla[FinalizarRecepcion] - Operario**

La pantalla compara:

- Bultos esperados y recibidos.
- Unidades esperadas y recibidas.
- Peso esperado y recibido.

La tolerancia de peso se muestra como `±{porcentaje}%`.

Restricciones:

- Todo bulto debe tener pallet asignado.
- Si existen bultos sin pallet, el sistema impide finalizar.
- Las diferencias pueden requerir una observacion obligatoria.

Mensaje si falta observacion:

- `Hay diferencias con el manifiesto: ingrese una observación obligatoria.`

Al confirmar:

- La recepción no se puede reabrir.
- Toda la mercancia queda registrada en estado `CUARENTENA`.
- El BL pasa a `RECIBIDO`.

## 4. CUS-007: Imprimir etiquetas

### 4.1 REIMPRIMIR ETIQUETA (OPERARIO - APP MOVIL)

**Grafica 8. Pantalla[ReimprimirEtiqueta] - Operario**

Acceda desde **Reimprimir etiqueta** o desde un resultado de escaneo.

La aplicación puede identificar:

- Bulto: `BUL-DDMMAA-0000`.
- Pallet: `PLT-DDMMAA-0000`.

Campos disponibles:

- Codigo de bulto o pallet.
- Motivo de reimpresion.

Motivos disponibles:

- Sin motivo, dentro de la ventana inicial permitida.
- Daño.
- Reimpresion.
- Perdida.
- Impresora.
- Otro.

Si selecciona **Otro**, debe indicar un detalle obligatorio de hasta 200 caracteres.

Botones disponibles:

- Reintentar impresion.
- Reimprimir etiqueta ZPL.
- Cerrar.

La impresion utiliza ZPL 4 por 2 pulgadas a 203 dpi y se envía mediante socket TCP al puerto 9100.

## 5. CUS-008: Ubicar mercancía

### 5.1 ASISTENTE DE UBICACION (OPERARIO - APP MOVIL)

**Grafica 9. Pantalla[UbicarPallet] - Operario**

El asistente tiene tres pasos.

#### Paso 1 - Escanear pallet

Escanee `PLT-DDMMAA-0000`.

El sistema reconoce si el pallet:

- Está cerrado.
- Ya está ubicado.
- Pertenece al BL recibido.
- Puede trasladarse.

#### Paso 2 - Elegir destino

Seleccione:

- Bodega activa.
- Ubicación interna, si la bodega la maneja.
- Referencia opcional, si no maneja ubicación codificada.

La pantalla muestra ocupacion actual y capacidad.

Botones:

- Paso anterior.
- Actualizar destinos.
- Continuar al escaneo.

#### Paso 3 - Escanear destino

La aplicación muestra el codigo esperado.

Debe escanear:

- Codigo de bodega.
- Codigo de ubicación interna.
- Codigo seleccionado por el sistema para la ubicación fisica.

Si el codigo coincide:

- Se reproduce beep verde.
- Se registra la ubicacion o el traslado.
- Se muestra ocupacion origen y destino.

Si no coincide:

- No se realiza la ubicacion.
- Se reproduce beep rojo.
- Se muestra el error.

Botones disponibles:

- Cambiar destino.
- Cancelar.
- Ubicar otro pallet.

## 6. CUS-009: Realizar aforo

### 6.1 AFOROS EN PROCESO (OPERARIO - APP MOVIL)

**Grafica 10. Pantalla[AforosEnProceso] - Operario**

Acceda desde **Aforo**.

El Operario solo puede contar. Activar, cerrar o cancelar el aforo corresponde al Supervisor desde la web.

La pantalla muestra:

- Código `AFO-{id}`.
- BL.
- Cliente.
- Líneas totales.
- Líneas contadas.

Seleccione un aforo para abrirlo.

### 6.2 CONTAR BULTO (OPERARIO - APP MOVIL)

**Grafica 11. Pantalla[ContarAforo] - Operario**

Puede filtrar las líneas escaneando `BUL-DDMMAA-0000`.

La vista muestra:

- SKU.
- Descripcion.
- Bulto.
- Pallet.
- Bodega.
- Cantidad recibida.
- Cantidad contada.
- Diferencia.
- Seriales existentes.

Para contar:

1. Seleccione la linea.
2. Modifique la cantidad contada.
3. Seleccione **Guardar conteo**.

Validaciones:

- La cantidad no puede ser negativa.
- Los productos `UND` deben usar número entero.
- Si la línea ya tenía seriales y cambia la cantidad, los seriales anteriores se descartan.

Si el producto es serializable:

1. Seleccione **Generar seriales**.
2. El sistema genera `{SKU}-0000` por unidad contada.
3. Se muestra el listado de seriales.
4. Se imprime ZPL.
5. Puede reintentar la impresión sin regenerar los seriales.

El Operario no cierra ni cancela el aforo.

## 7. CUS-014: Picking y despacho

### 7.1 ORDENES DISPONIBLES (OPERARIO - APP MOVIL)

**Grafica 12. Pantalla[OrdenesPicking] - Operario**

Acceda desde **Picking y despacho**.

La pantalla separa:

- Órdenes `EN PICKING` asignadas al usuario.
- Órdenes `PENDIENTES DE PICKING`.

Acciones:

- Continuar una orden propia.
- Ver detalle.
- Tomar una orden pendiente.

Al tomar una orden:

- La orden pasa a `EN PICKING`.
- Ningun otro Operario puede tomarla mientras esté asignada.

### 7.2 EJECUTAR PICKING (OPERARIO - APP MOVIL)

**Grafica 13. Pantalla[PickingPorBL] - Operario**

La mercancia se organiza por BL y por bulto.

La vista muestra:

- Orden.
- Cliente.
- Destinatario.
- Progreso.
- BL.
- Bultos.
- Productos.
- Cantidades solicitadas.
- Cantidades confirmadas.

Puede escanear:

- `PLT-DDMMAA-0000`.
- `BUL-DDMMAA-0000`.
- Serial `{SKU}-0000`.

#### Modos de confirmación

**Modo A - Completo**

Confirma un bulto completo cuando corresponde a las líneas completas de la orden.

**Modo B - Parcial**

Permite indicar la cantidad recogida.

Validaciones:

- Debe ser mayor que cero.
- No puede superar la cantidad solicitada.
- Los productos `UND` requieren cantidad entera.
- Una cantidad menor a la solicitada deja la línea corta.

Una línea corta requiere autorizacion de cierre parcial del Supervisor desde la web.

**Modo C - Serial**

Permite confirmar los seriales asociados a la linea.

Para cada serial escaneado:

- El sistema verifica que pertenezca a la orden.
- Confirma el serial.
- Actualiza la cantidad confirmada.

### 7.3 FINALIZAR DESPACHO (OPERARIO - APP MOVIL)

**Grafica 14. Pantalla[ConfirmarDespacho] - Operario**

El botón **Finalizar despacho** solo se habilita cuando todas las líneas están completas.

Al confirmar:

- Se descuenta el inventario confirmado.
- Se genera la transacción de despacho.
- Se libera el m² utilizado cuando corresponde.
- Se genera la Nota de Entrega PDF.
- La orden pasa a `DESPACHADO`.

La operación es irreversible.

Si el picking queda incompleto, solo el Supervisor puede autorizar un cierre parcial desde la web.

### 7.4 DESPACHO FINALIZADO (OPERARIO - APP MOVIL)

**Grafica 15. Pantalla[DespachoFinalizado] - Operario**

La pantalla muestra:

- Orden despachada.
- Fecha y hora.
- Cliente.
- Destinatario.
- BL.
- Líneas y cantidades confirmadas.
- Seriales confirmados.
- Nombre de la Nota de Entrega.

Botones disponibles:

- Ver Nota de Entrega.
- Volver a las órdenes.

## 8. NOTA DE ENTREGA PDF

**Grafica 16. Pantalla[NotaEntrega] - Operario**

La Nota de Entrega se descarga desde el servidor y se visualiza dentro de la aplicación móvil.

La pantalla permite:

- Recargar el PDF.
- Reintentar la descarga si falla.

La Nota de Entrega es el documento oficial del despacho. La lista de picking no sustituye esta nota.

## 9. Explicacion por caso de uso

### CUS-006: Recibir mercancia y armar pallets

1. Seleccione el BL.
2. Inicie la recepción.
3. Registre los bultos.
4. Cree los pallets o use pallets abiertos.
5. Asocie los bultos a los pallets.
6. Cierre los pallets.
7. Finalice la recepción.

El bulto puede ser simple o mixto. El pallet no puede mezclar productos de distintos BL.

### CUS-007: Imprimir etiquetas

1. Seleccione reimprimir o use el resultado de impresión.
2. Escanee o indique el codigo.
3. Seleccione el motivo cuando sea necesario.
4. Imprima la etiqueta ZPL.
5. Si falla la impresora, reintente sin modificar el registro.

### CUS-008: Ubicar mercancia

1. Escanee el pallet.
2. Seleccione bodega y ubicación.
3. Escanee el codigo fisico del destino.
4. Confirme la coincidencia.
5. Continúe con otro pallet o vuelva al inicio.

### CUS-009: Realizar aforo

1. Abra un aforo activado por el Supervisor.
2. Filtre el bulto.
3. Cuente cada linea.
4. Corrija el conteo si corresponde.
5. Genere seriales si el producto los requiere.
6. Espere el cierre del aforo por el Supervisor.

### CUS-014: Ejecutar picking y despacho

1. Tome una orden pendiente.
2. Escanee pallets, bultos o seriales.
3. Confirme cantidades completas o parciales.
4. Escanee los seriales requeridos.
5. Finalice el despacho cuando todas las lineas esten completas.

El Operario realiza la ejecución fisica y confirma el picking. No crea ni modifica ordenes de salida.

## 10. Restricciones del Operario

El Operario no tiene acceso a:

- Usuarios.
- Maestros.
- Legalización web.
- Históricos legales.
- Reportes administrativos.
- Cierre parcial web.
- Activación o cancelación de aforos.
- Creación de órdenes de salida.

Las vistas web utilizadas por el Supervisor no están disponibles en la aplicación móvil del Operario.
