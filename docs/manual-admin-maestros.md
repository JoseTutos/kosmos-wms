# Manual de usuario — Administrador de Maestros

## 1. Introducción al rol

Como Administrador de Maestros, usted mantiene los datos base que permiten el funcionamiento de Kosmos WMS. Usted gestiona los clientes importadores, los productos y las bodegas, incluyendo sus ubicaciones internas cuando la bodega las utilice. Sin estos datos correctamente registrados, los módulos operativos no podrán relacionar correctamente los BL, la mercancía, los pallets, las existencias y las órdenes de salida.

Desde el menú lateral, usted accede a la sección **Maestros**: **Clientes**, **Productos** y **Bodegas**. La acción principal que se muestra en el inicio de su rol es **Nuevo cliente**. El menú lateral muestra solamente los módulos autorizados para su rol; las rutas también están protegidas por el rol `ADMIN_MAESTROS`.

Los registros que usted cree permanecerán en el sistema. Las entidades no se eliminan físicamente: usted debe inactivar o reactivar clientes, productos, bodegas y ubicaciones. El NIT y el código corto del cliente, el SKU y el cliente del producto, y el código de la bodega son datos inmutables después de su creación.

## 2. Aspectos generales

### 2.1 GESTIONAR CLIENTES (ADMIN MAESTROS)

**Gráfica 1. Vista[GestionarClientes] - AdminMaestros**

Acceda desde **Maestros > Clientes**. La vista muestra una tabla paginada de hasta 20 clientes, con código corto, razón social, NIT, datos de contacto, cantidad de productos, estado y acciones. Puede buscar por razón social, NIT o código corto, y filtrar por estado **ACTIVO** o **INACTIVO**.

Botones disponibles:

- **Nuevo cliente**: abre el formulario de creación.
- **Filtrar**: aplica la búsqueda y el filtro de estado.
- **Limpiar**: elimina los filtros.
- **Editar**: abre los datos modificables del cliente.
- **Inactivar**: abre una ventana de confirmación.
- **Reactivar**: cambia inmediatamente el cliente a estado activo.

#### Vista crear cliente

**Gráfica 2. Vista[CrearCliente] - AdminMaestros**

Acceda desde **Nuevo cliente** en la vista de clientes.

Campos del formulario:

| Campo | Validación |
|---|---|
| NIT | Obligatorio. Exactamente 9 dígitos, sin dígito de verificación. Debe ser único. Espacios y puntos se eliminan antes de validar; por ejemplo, `900.123.456` se transforma en `900123456`. |
| Código corto | Obligatorio. Expresión regular `^[A-Z]{3,6}$`: de 3 a 6 letras mayúsculas A-Z, sin números, tildes ni espacios. Debe ser único. |
| Razón social | Obligatoria, texto, máximo 200 caracteres. |
| Dirección | Obligatoria, texto, máximo 255 caracteres. |
| Teléfono | Obligatorio, texto, máximo 30 caracteres. Expresión regular `^[0-9+()\s-]{7,30}$`: admite números, espacios y los signos `+`, `(`, `)` y `-`, con una longitud de 7 a 30 caracteres. |
| Nombre de contacto | Obligatorio, texto, máximo 150 caracteres. |

Botones disponibles:

- **Cancelar**: vuelve a la vista de clientes sin guardar.
- **Crear cliente**: valida y crea el cliente con estado `ACTIVO`.

Mensajes literales de validación:

- `El NIT debe tener exactamente 9 dígitos, sin dígito de verificación.`
- `Ya existe un cliente con ese NIT.`
- `El código corto debe tener de 3 a 6 letras (A-Z), sin números, tildes ni espacios.`
- `Ese código corto ya lo usa otro cliente.`
- `El teléfono solo admite números, espacios y los signos + ( ) -.`

Mensaje literal de éxito:

- `Cliente {razón_social} ({código_corto}) creado.`

#### Vista editar cliente

**Gráfica 3. Vista[EditarCliente] - AdminMaestros**

Puede editar razón social, dirección, teléfono y nombre de contacto. El NIT y el código corto se muestran en solo lectura. RN-01 establece que el NIT es inmutable. El código corto también es inmutable y funciona como prefijo de los SKU.

Botones disponibles:

- **Cancelar**: vuelve a la vista de clientes sin guardar.
- **Guardar cambios**: guarda los campos modificables.

El teléfono conserva las mismas validaciones de la creación. El resto de campos obligatorios conserva los máximos indicados.

Mensaje literal de éxito:

- `Cliente actualizado.`

Mensaje literal de validación:

- `El teléfono solo admite números, espacios y los signos + ( ) -.`

#### Inactivación y reactivación

Al inactivar un cliente, el sistema impide que registre BL o productos nuevos. El historial y la mercancía ya registrada continúan su trámite. Si el cliente tiene mercancía en bodega, usted verá la indicación `Con mercancía en bodega`.

Mensajes literales:

- `Cliente {código_corto} inactivado.`
- `Cliente {código_corto} inactivado. Aún tiene mercancía en bodega: podrá seguir legalizándola y despachándola.`
- `Cliente {código_corto} reactivado.`

Reglas de negocio aplicables:

- **RN-01:** el NIT es inmutable después de la creación. `[REVISAR: el código implementa esta regla como campo inmutable, pero el identificador RN-01 no aparece literalmente en el proyecto.]`
- **RN-02:** NIT y código corto deben ser únicos. `[REVISAR: la correspondencia entre RN-02 y las validaciones únicas no aparece documentada literalmente en el proyecto.]`
- **RN-03:** las entidades no se eliminan físicamente; se inactivan o reactivan. `[REVISAR: el proyecto identifica esta regla como RS-04.]`

### 2.2 GESTIONAR PRODUCTOS (ADMIN MAESTROS)

**Gráfica 4. Vista[GestionarProductos] - AdminMaestros**

Acceda desde **Maestros > Productos**. La vista muestra una tabla paginada de hasta 20 productos con SKU, descripción, cliente, tipo de almacenamiento, unidad, peso, stock mínimo y estado. Puede buscar por SKU o descripción y filtrar por cliente, tipo de almacenamiento y estado.

Botones disponibles:

- **Importar CSV**: abre el formulario de importación masiva.
- **Nuevo producto**: abre el formulario de creación.
- **Filtrar**: aplica los filtros.
- **Limpiar**: elimina los filtros.
- **Editar**: abre el formulario de edición.
- **Inactivar**: abre una ventana de confirmación.
- **Reactivar**: activa el producto si su cliente permanece activo.

Mensaje literal si el cliente está inactivo al intentar reactivar:

- `No se puede reactivar: el cliente {código_corto} está inactivo.`

#### Vista crear producto

**Gráfica 5. Vista[CrearProducto] - AdminMaestros**

Acceda desde **Nuevo producto**. El sistema solo permite seleccionar clientes activos. Si no existe ningún cliente activo, la vista muestra:

- `No hay clientes activos. Registre un cliente antes de crear productos.`

Campos del formulario:

| Campo | Validación |
|---|---|
| Cliente | Obligatorio. Debe existir y estar en estado `ACTIVO`. |
| SKU | No se recibe ni se muestra como campo editable: RN-05 exige que el SKU sea automático. |
| Descripción | Obligatoria, texto, máximo 255 caracteres. Debe ser única dentro del cliente. |
| Tipo de almacenamiento | Obligatorio. Valores permitidos: `PALETIZADO`, `GRANEL`, `CONTENERIZADO`, `ENSAMBLADO`, `MEZCLA`, `EMPACADO`. |
| Unidad de medida | Obligatoria. Valores permitidos: `UND`, `KG`, `LT`. |
| Peso unitario (kg) | Obligatorio, numérico, de cero a 999999999, máximo 3 decimales. |
| Stock mínimo | Obligatorio en validación; si se envía vacío se normaliza a `0`. Numérico, de cero a 99999999999, máximo 3 decimales. |

El formulario admite decimales con punto o coma; coma se transforma en punto antes de validar.

Mensajes literales de validación:

- `Seleccione un cliente activo.`
- `Este cliente ya tiene un producto con esa descripción.`

Botones disponibles:

- **¿Son muchos? Impórtelos desde un CSV**: abre la importación masiva.
- **Cancelar**: vuelve a la vista de productos sin guardar.
- **Crear producto**: crea el producto y genera su SKU dentro de una transacción.

Mensaje literal de éxito:

- `Producto {sku} creado.`

#### Vista editar producto

**Gráfica 6. Vista[EditarProducto] - AdminMaestros**

Puede editar descripción, tipo de almacenamiento, unidad de medida, peso unitario y stock mínimo. El SKU y el cliente se muestran en solo lectura.

Validaciones adicionales:

- La descripción debe ser única dentro del cliente, excluyendo el producto que usted está editando.
- El tipo debe pertenecer a los valores permitidos.
- La unidad debe pertenecer a `UND`, `KG` o `LT`.
- El peso unitario y el stock mínimo conservan los rangos y decimales indicados.
- Si el producto ya tiene mercancía registrada, no puede cambiar entre `UND`, `KG` y `LT`.

Mensaje literal de error por unidad de medida:

- `No se puede cambiar la unidad de medida: el producto ya tiene mercancía registrada.`

Mensaje literal de validación:

- `Este cliente ya tiene otro producto con esa descripción.`

Mensaje literal de éxito:

- `Producto {sku} actualizado.`

#### Vista importar productos

**Gráfica 7. Vista[ImportarProductos] - AdminMaestros**

Acceda desde **Importar CSV** en la vista de productos o desde el enlace **¿Son muchos? Impórtelos desde un CSV**.

Campos disponibles:

| Campo | Validación |
|---|---|
| Cliente | Obligatorio y activo. |
| Archivo CSV | Obligatorio. Extensiones aceptadas en la vista: `.csv` o `.txt`, con tipo `text/csv`. Máximo 2000 productos por archivo y 2 MB. `[REVISAR: el límite de 2 MB aparece citado en el servicio, pero no se encontró el `FormRequest` de importación.]` |

Formato del archivo:

- Encabezado separado por `;` o `,`. Excel en español puede guardar con `;`.
- Encabezado obligatorio: `descripcion`, `tipo_almacenamiento`, `unidad_medida`, `peso_unitario_kg`.
- Encabezado opcional: `stock_minimo`; si está vacío, el sistema usa `0`.
- `tipo_almacenamiento`: `PALETIZADO`, `GRANEL`, `CONTENERIZADO`, `ENSAMBLADO`, `MEZCLA`, `EMPACADO`.
- `unidad_medida`: `UND`, `KG`, `LT`.
- Decimales con coma o punto y hasta 3 decimales.
- La descripción no puede repetirse dentro del archivo ni con un producto que ya tenga el cliente.

Botones disponibles:

- **Descargar plantilla**: descarga `plantilla-productos.csv`.
- **Cancelar**: vuelve a la vista de productos sin importar.
- **Importar productos**: valida primero todas las filas y luego crea los productos.

Regla de importación:

- `TODO O NADA`: si una sola fila tiene error, no se importa ningún producto.
- Se muestran máximo 100 errores, con su número de fila.
- La vista muestra el encabezado: `Fila` y `Problema`.

Mensajes literales de la vista:

- `No se importó ningún producto.`
- `El archivo tiene {cantidad} error/es (se muestran los primeros 100). Corríjalos y vuelva a subir el archivo completo.`
- `Se importaron {cantidad} productos para {código_corto}.`

Mensajes literales definidos por el servicio:

- `No se pudo leer el archivo.`
- `El archivo está vacío.`
- `Faltan columnas en el encabezado: {columnas}. Use la plantilla.`
- `El archivo supera el máximo de 2000 productos. Divídalo en varios archivos.`
- `El archivo no tiene productos debajo del encabezado.`
- `El cliente ya tiene un producto con la descripción «{descripción}».`
- `Descripción repetida en el archivo (también en la fila {fila}).`

#### Inactivación y reactivación

Mensajes literales:

- `Producto {sku} inactivado.`
- `Producto {sku} reactivado.`

Reglas de negocio aplicables:

- **RN-04:** el producto pertenece a un cliente activo. `[REVISAR: el proyecto identifica esta regla como RS-06.]`
- **RN-05:** el SKU es automático y no se puede editar. `[REVISAR: el proyecto identifica esta regla como RS-07.]`
- **RN-06:** la descripción debe ser única por cliente. `[REVISAR: no aparece el identificador RN-06 literalmente en el proyecto.]`
- **RN-07:** el stock mínimo se registra para el indicador visual de inventario. `[REVISAR: el proyecto identifica esta regla como RS-73.]`
- **RN-08:** las entidades no se eliminan físicamente. `[REVISAR: el proyecto identifica esta regla como RS-04.]`

### 2.3 GESTIONAR BODEGAS (ADMIN MAESTROS)

**Gráfica 8. Vista[GestionarBodegas] - AdminMaestros**

Acceda desde **Maestros > Bodegas**. La vista muestra una tabla paginada de hasta 20 bodegas con código, nombre, ocupación, ubicaciones activas y estado. Puede buscar por código o nombre y filtrar por estado.

Botones disponibles:

- **Nueva bodega**: abre el formulario de creación.
- **Filtrar**: aplica los filtros.
- **Limpiar**: elimina los filtros.
- **Ver**: abre la ficha de la bodega.
- **Editar**: abre el formulario de edición.
- **Inactivar**: abre una ventana de confirmación si está activa.
- **Reactivar**: cambia la bodega a activa.

#### Vista crear bodega

**Gráfica 9. Vista[CrearBodega] - AdminMaestros**

Acceda desde **Nueva bodega**.

Campos del formulario:

| Campo | Validación |
|---|---|
| Código | Obligatorio. Expresión regular `^[A-Z0-9-]{2,20}$`: de 2 a 20 letras mayúsculas, números o guiones. Debe ser único. Se transforma a mayúsculas. |
| Nombre | Obligatorio, texto, máximo 100 caracteres. |
| Tamaño (m²) | Obligatorio, numérico, mayor que cero, máximo 99999999, máximo 2 decimales. Se aceptan coma o punto como separador decimal. |
| Maneja ubicaciones internas | Booleano opcional. Al activarse, permite registrar posiciones internas como `A-01`; si no se activa, se usa una referencia libre al ubicar mercancía. |

Validaciones adicionales del código:

- No puede empezar por `PLT-` ni `BUL-`: `El código no puede empezar por PLT- ni BUL-: el escáner lo confundiría con un pallet o un bulto.`
- No puede tener la forma de SKU o serial: `El código no puede tener la forma de un SKU o de un serial (ACME-00001).`
- No puede llevar `/`: `El código no puede llevar "/": se usa para separar bodega y ubicación en la etiqueta.`

Mensajes literales de validación:

- `El código admite de 2 a 20 letras, números o guiones (p. ej., BOD-A).`
- `Ya existe una bodega con ese código.`
- `El tamaño debe ser mayor que 0 m².`

Botones disponibles:

- **Cancelar**: vuelve a la vista de bodegas sin guardar.
- **Crear bodega**: crea la bodega en estado `ACTIVA` y con `m2_ocupados = 0`.

Mensaje literal de éxito:

- `Bodega {código} creada. Imprima su etiqueta.`

#### Vista editar bodega

**Gráfica 10. Vista[EditarBodega] - AdminMaestros**

Puede editar nombre, tamaño y si maneja ubicaciones internas. El código se muestra en solo lectura porque es inmutable.

Validaciones:

- Nombre: obligatorio, máximo 100 caracteres.
- Tamaño: numérico, mayor que cero y máximo 2 decimales.
- Ubicaciones internas: booleano.
- Puede reducir el tamaño por debajo de los m² ocupados; la bodega se marcará en sobrecupo.
- Si desactiva `Maneja ubicaciones internas` pero existen pallets ubicados en las ubicaciones, el sistema rechaza el cambio.

Mensaje literal de error:

- `No se pueden desactivar las ubicaciones internas: hay pallets ubicados en ellas. Trasládelos primero.`

Mensaje literal de éxito:

- `Bodega actualizada.`

#### Vista ficha de bodega

**Gráfica 11. Vista[DetalleBodega] - AdminMaestros**

Acceda desde el código o nombre de la bodega en la tabla, o desde el botón **Ver**.

La ficha muestra el código, nombre, estado, tamaño, m² ocupados y porcentaje de ocupación. Desde esta vista puede:

- Imprimir o reimprimir la etiqueta de la bodega, mediante el componente de etiquetas disponible en el código.
- **Editar bodega**.
- Gestionar ubicaciones internas si `maneja_ubicaciones` está activo.

El porcentaje se calcula como:

`porcentaje_ocupacion = m2_ocupados / tamano_m2 × 100`

El sistema recalcula `m2_ocupados` al ubicar o trasladar mercancía. Para la ocupación se utiliza:

- Pallets ubicados × área del pallet.
- Más los m² a granel de los BL que tienen bultos activos en esa bodega.

El área de pallet se obtiene de la configuración `area_pallet_m2`; el valor indicado por defecto en el código es `1.2`. `[REVISAR: confirme el valor vigente en la configuración del entorno.]`

El sobrecupo es permitido. Si el porcentaje supera 100 %, la barra se muestra en rojo y aparece `Sobrecupo`.

#### Gestión de ubicaciones internas

**Gráfica 12. Vista[GestionarUbicaciones] - AdminMaestros**

Esta sección aparece dentro de la ficha de la bodega. Solo puede crear ubicaciones si la bodega tiene activado `Maneja ubicaciones internas`.

Campo disponible:

| Campo | Validación |
|---|---|
| Nueva ubicación | Obligatoria. Expresión regular `^[A-Z0-9-]{1,20}$`: hasta 20 letras mayúsculas, números o guiones. Debe ser única dentro de esa bodega. |

El código se transforma a mayúsculas. Debe ser único dentro de la bodega. No se puede editar después de creado.

Mensajes literales de validación:

- `El código admite hasta 20 letras, números o guiones (p. ej., A-01).`
- `Esa ubicación ya existe en esta bodega.`
- `La bodega no maneja ubicaciones internas (RS-17).`

Botones disponibles:

- **Agregar**: crea la ubicación activa.
- **Imprimir**: imprime o reimprime la etiqueta de la ubicación.
- **Inactivar**: abre confirmación si no tiene pallets ubicados.
- **Reactivar**: cambia la ubicación a activa.

Mensajes literales:

- `Ubicación {código} creada en {código_bodega}.`
- `Ubicación {código} inactivada.`
- `Ubicación {código} reactivada.`
- `La ubicación {código} tiene pallets ubicados. Trasládelos antes de inactivarla.`

#### Inactivación y reactivación de bodegas

No puede inactivar una bodega con mercancía ubicada.

Mensajes literales:

- `La bodega {código} tiene mercancía ubicada ({m2_ocupados} m²). Trasládela antes de inactivarla.`
- `Bodega {código} inactivada.`
- `Bodega {código} reactivada.`

Reglas de negocio aplicables:

- **RN-09:** el código de bodega es único. `[REVISAR: el proyecto implementa unicidad y lo identifica dentro de CUS-003/RS-17.]`
- **RN-10:** el tamaño de la bodega debe ser mayor que cero. `[REVISAR: no aparece el identificador RN-10 literalmente en el proyecto.]`
- **RN-11:** el código de bodega es inmutable. `[REVISAR: no aparece el identificador RN-11 literalmente en el proyecto.]`
- **RN-12:** m² ocupados y porcentaje se calculan automáticamente. `[REVISAR: el proyecto identifica el cálculo como RS-15.]`
- **RN-13:** se permite sobrecupo superior a 100 % con alerta visual roja. `[REVISAR: no aparece el identificador RN-13 literalmente en el proyecto.]`
- **RN-14:** las ubicaciones internas son opcionales y no se eliminan físicamente. `[REVISAR: el proyecto identifica esta regla como RS-17.]`

## 3. Explicación por caso de uso

### CUS-001: Gestionar Clientes Importadores

#### Crear

1. Ingrese a **Maestros > Clientes**.
2. Seleccione **Nuevo cliente**.
3. Digite el NIT, el código corto, la razón social, la dirección, el teléfono y el nombre de contacto.
4. Seleccione **Crear cliente**.
5. Si una validación falla, el sistema mostrará el mensaje correspondiente junto al campo. Corríjalo y repita el guardado.
6. Si la operación es correcta, el sistema crea el cliente con estado `ACTIVO` y muestra `Cliente {razón_social} ({código_corto}) creado.`.

#### Consultar

1. Ingrese a **Maestros > Clientes**.
2. Puede buscar por razón social, NIT o código corto.
3. Puede limitar el resultado por estado.
4. Seleccione **Filtrar**. Los resultados aparecen hasta 20 por página.
5. Para recuperar todos los resultados, seleccione **Limpiar**.

#### Editar

1. Desde la tabla, seleccione **Editar** junto al cliente.
2. Modifique razón social, dirección, teléfono o nombre de contacto.
3. El NIT y el código corto aparecerán como campos de solo lectura.
4. Seleccione **Guardar cambios**.
5. Si tiene éxito, el sistema muestra `Cliente actualizado.`.

#### Inactivar

1. Desde la tabla, seleccione **Inactivar**.
2. Lea la explicación de la ventana de confirmación.
3. Confirme con **Inactivar cliente**.
4. El cliente no podrá utilizarse en nuevos BL ni productos.
5. El historial y la mercancía existente siguen operativos.
6. Si no tiene inventario, el sistema muestra `Cliente {código_corto} inactivado.`. Si tiene mercancía, muestra `Cliente {código_corto} inactivado. Aún tiene mercancía en bodega: podrá seguir legalizándola y despachándola.`.

#### Reactivar

1. Filtre o encuentre el cliente inactivo.
2. Seleccione **Reactivar**.
3. El sistema muestra `Cliente {código_corto} reactivado.`.

No existe una acción de eliminación física.

### CUS-002: Gestionar Productos con SKU automático

#### Crear

1. Verifique que exista al menos un cliente activo.
2. Ingrese a **Maestros > Productos** y seleccione **Nuevo producto**.
3. Seleccione el cliente activo.
4. Digite descripción, tipo de almacenamiento, unidad de medida, peso unitario y, si corresponde, stock mínimo.
5. Seleccione **Crear producto**.
6. El sistema genera automáticamente el SKU con la forma `{CODIGO_CLIENTE}-{SECUENCIA_5_DIGITOS}` y lo crea junto con el producto dentro de una transacción.

Ejemplo:

- Código corto: `ACME`.
- Primer producto: `ACME-00001`.
- Segundo producto: `ACME-00002`.

RN-05 establece que el SKU es automático y no debe escribirse ni cambiarse. El SKU y el cliente quedan inmutables después de crear el producto.

#### Crear por importación masiva

1. Seleccione **Importar CSV**.
2. Descargue la plantilla si necesita el encabezado y el formato de ejemplo.
3. Seleccione el cliente activo.
4. Cargue el archivo.
5. Seleccione **Importar productos**.
6. El sistema valida todas las filas antes de guardar.
7. Si alguna falla, no guarda ningún producto y muestra los errores por fila.
8. Si todas son válidas, importa los productos y muestra `Se importaron {cantidad} productos para {código_corto}.`.

#### Consultar, editar e inactivar

- Consulte desde **Maestros > Productos** utilizando búsqueda y filtros.
- Edite descripción, tipo, unidad, peso y stock mínimo. SKU y cliente no se pueden cambiar.
- Si ya existe mercancía registrada, no cambie la unidad de medida.
- Inactive desde la acción **Inactivar**. Un producto inactivo no se podrá incluir en BL nuevos.
- Reactive el producto solo si su cliente está activo.
- Los productos tampoco se eliminan físicamente.

### CUS-003: Gestionar Bodegas con cálculo de m²

#### Crear

1. Ingrese a **Maestros > Bodegas**.
2. Seleccione **Nueva bodega**.
3. Digite el código, el nombre y el tamaño en m².
4. Active **Maneja ubicaciones internas** si requiere posiciones codificadas.
5. Seleccione **Crear bodega**.
6. La bodega nace activa y con 0 m² ocupados.
7. El sistema muestra `Bodega {código} creada. Imprima su etiqueta.`.

#### Consultar

1. Ingrese a **Maestros > Bodegas**.
2. Puede buscar por código o nombre y filtrar por estado.
3. Seleccione **Ver** o el nombre/código de la bodega para abrir su ficha.

#### Editar

1. Seleccione **Editar** en la tabla o dentro de la ficha.
2. Modifique nombre, tamaño o el uso de ubicaciones internas.
3. El código no se puede cambiar.
4. Seleccione **Guardar cambios**.

#### Crear ubicaciones internas

1. Abra la ficha de la bodega.
2. Si `Maneja ubicaciones internas` está activo, digite el código de la nueva ubicación.
3. Seleccione **Agregar**.
4. El sistema valida el código y crea la ubicación como activa.

El código no se puede cambiar después. Si creó uno incorrecto, debe inactivar la ubicación y crear otra.

#### Calcular la ocupación y los m² por pallet

El sistema recalcula automáticamente `m2_ocupados` al ubicar o trasladar mercancía:

- Ocupación por pallets: cantidad de pallets ubicados × área de pallet.
- Ocupación a granel: suma de m² a granel de BL con bultos activos en la bodega.
- El área de pallet se toma de `Configuracion::obtener('area_pallet_m2', '1.2')`.

El porcentaje de ocupación se calcula así:

`porcentaje = (m2_ocupados / tamano_m2) × 100`

Ejemplo:

- Tamaño: `1200 m²`.
- Ocupados: `960 m²`.
- Porcentaje: `80 %`.

Si los ocupados superan el tamaño, el sistema permite el sobrecupo y muestra `Sobrecupo` en rojo.

#### Inactivar

1. Desde la tabla seleccione **Inactivar**.
2. El sistema solo permite la acción si no existen pallets ubicados ni existencias con saldo.
3. Si existen mercancías, mostrará `La bodega {código} tiene mercancía ubicada ({m2_ocupados} m²). Trasládela antes de inactivarla.`.
4. Si está vacía, mostrará `Bodega {código} inactivada.`.

Las ubicaciones con pallets ubicados tampoco se pueden inactivar. El sistema muestra `La ubicación {código} tiene pallets ubicados. Trasládelos antes de inactivarla.`.

#### Reactivar

Seleccione **Reactivar** en la tabla de bodegas o en la ubicación correspondiente. Los mensajes serán `Bodega {código} reactivada.` o `Ubicación {código} reactivada.`.
