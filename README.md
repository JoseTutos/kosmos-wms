# Kosmos WMS

Kosmos WMS es una aplicación de gestión de almacenes compuesta por:

- Backend y vistas web Laravel.
- Interfaz web Blade con Alpine.js y Tailwind CSS.
- Aplicación móvil Flutter para Operarios.
- PostgreSQL como base de datos.
- Impresión ZPL para impresoras compatibles por red.

## Contenido

- [Arquitectura](#arquitectura)
- [Requisitos](#requisitos)
- [Instalación del backend](#instalación-del-backend)
- [Configuración de PostgreSQL](#configuración-de-postgresql)
- [Configuración del entorno](#configuración-del-entorno)
- [Migraciones y datos iniciales](#migraciones-y-datos-iniciales)
- [Ejecutar la aplicación web](#ejecutar-la-aplicación-web)
- [Instalar la aplicación Flutter](#instalar-la-aplicación-flutter)
- [Configurar Android Studio](#configurar-android-studio)
- [Configurar la aplicación móvil](#configurar-la-aplicación-móvil)
- [Impresoras ZPL](#impresoras-zpl)
- [Usuarios iniciales](#usuarios-iniciales)
- [Comandos útiles](#comandos-útiles)
- [Solución de problemas](#solución-de-problemas)

## Arquitectura

```text
Kosmos/
├── app/                    Código Laravel
├── resources/views/        Vistas Blade
├── resources/js/           Alpine.js
├── resources/css/          Tailwind CSS
├── routes/                 Rutas web y API
├── database/               Migraciones y seeders
├── public/build/           Compilado de Vite
├── docs/                   Manuales y documentación
└── kosmos_mobile/          Aplicación Flutter
```

## Requisitos

### Requisitos mínimos de Windows

Instale o configure:

| Componente | Versión recomendada |
|---|---|
| Windows | Windows 10 o Windows 11 |
| PHP | 8.3 o superior |
| Composer | 2.x |
| PostgreSQL | 14 o superior |
| Node.js | 22 LTS |
| npm | Incluido con Node.js |
| Flutter | 3.50 o superior |
| Dart | 3.14 o superior |
| Android Studio | Versión reciente |
| JDK | 17 |
| Android SDK | SDK aceptado por el Flutter instalado |

El proyecto declara PHP `^8.3`, Laravel `^13.17`, Dart `^3.14.0` y utiliza Gradle 9.5.0 con Java 17.

### Extensiones PHP necesarias

Al menos deben estar habilitadas las extensiones:

- `pdo_pgsql`
- `pgsql`
- `mbstring`
- `openssl`
- `fileinfo`
- `ctype`
- `tokenizer`
- `xml`
- `curl`
- `bcmath`

Compruebe PHP y Composer:

```powershell
php -v
composer --version
```

Compruebe las extensiones necesarias:

```powershell
php -m
```

Compruebe Node.js y npm:

```powershell
node --version
npm --version
```

## Instalación del backend

Desde PowerShell, sitúese en la raíz del repositorio:

```powershell
cd E:\Kosmos
```

Instale las dependencias PHP:

```powershell
composer install
```

Instale las dependencias JavaScript:

```powershell
npm install
```

Si utiliza PHP 8.5 o una versión posterior, utilice una compilación compatible con las dependencias instaladas.

## Configuración de PostgreSQL

El código usa características propias de PostgreSQL, por ejemplo `ilike`, consultas agregadas con `string_agg`, conversiones PostgreSQL y triggers de solo inserción. PostgreSQL es la base de datos recomendada.

### Crear la base de datos

Abra `psql` o pgAdmin y cree la base:

```sql
CREATE DATABASE kosmos;
```

Verifique que el usuario tenga permisos para:

- Crear tablas.
- Crear índices.
- Crear funciones.
- Crear triggers.
- Leer y escribir datos.

Para usar el usuario PostgreSQL del entorno local:

```text
Usuario: postgres
Base: kosmos
Puerto: 5432
Host: 127.0.0.1
```

No entregue ni confirme contraseñas reales al repositorio. Configure una contraseña local en el archivo `.env`.

## Configuración del entorno

Copie el archivo de ejemplo:

```powershell
Copy-Item .env.example .env
```

Configure como mínimo:

```dotenv
APP_NAME="Kosmos WMS"
APP_ENV=local
APP_DEBUG=true
APP_URL=http://127.0.0.1:8000

DB_CONNECTION=pgsql
DB_HOST=127.0.0.1
DB_PORT=5432
DB_DATABASE=kosmos
DB_USERNAME=postgres
DB_PASSWORD=su_contrasena

BCRYPT_ROUNDS=12

SESSION_DRIVER=database
CACHE_STORE=database
QUEUE_CONNECTION=database
FILESYSTEM_DISK=local

DEFAULT_USER_PASSWORD=una_contrasena_temporal_segura
KOSMOS_ZONA_HORARIA=America/Bogota
```

No use la contraseña temporal predeterminada en un entorno real.

Genere la clave de Laravel:

```powershell
php artisan key:generate
```

Compruebe que Laravel puede leer la configuración:

```powershell
php artisan about
php artisan config:show database
```

Limpie la caché si cambió `.env`:

```powershell
php artisan optimize:clear
```

## Migraciones y datos iniciales

Ejecute las migraciones:

```powershell
php artisan migrate --force
```

Ejecute los seeders iniciales:

```powershell
php artisan db:seed --force
```

El seeder principal configura valores base y crea el Administrador del Sistema.

Para ejecutar migraciones y seeders desde una base nueva:

```powershell
php artisan migrate:fresh --seed --force
```

Advertencia: `migrate:fresh` elimina todas las tablas y datos existentes.

Para restablecer sin borrar datos:

```powershell
php artisan migrate
php artisan db:seed
```

## Ejecutar la aplicación web

Compile los assets en modo desarrollo:

```powershell
npm run dev
```

En otra terminal, inicie Laravel:

```powershell
php artisan serve --host=127.0.0.1 --port=8000
```

Abra:

```text
http://127.0.0.1:8000
```

Para una compilación web final:

```powershell
npm run build
```

También puede iniciar los procesos Laravel y Vite con:

```powershell
composer run dev
```

## Usuarios iniciales

El seeder de administrador configura una cuenta inicial.

Credenciales iniciales del entorno local:

```text
Correo: admin@kosmos.local
Contraseña: admin123
```

Estas credenciales son solamente para desarrollo. Cambie la contraseña y las variables seguras antes de publicar el sistema.

El Administrador del Sistema puede crear usuarios con los demás roles:

- `ADMIN_MAESTROS`
- `SUPERVISOR`
- `ANALISTA`
- `OPERARIO`
- `GERENTE`

## Instalar la aplicación Flutter

Instale Flutter desde el instalador oficial y añada su ruta al `PATH`.

Compruebe la instalación:

```powershell
flutter doctor -v
flutter --version
dart --version
```

Entre a la aplicación móvil:

```powershell
cd E:\Kosmos\kosmos_mobile
flutter pub get
```

Ejecute el diagnóstico de Flutter:

```powershell
flutter doctor
```

Instale los paquetes del proyecto:

```powershell
flutter pub get
```

Compruebe dispositivos disponibles:

```powershell
flutter devices
```

Ejecute la aplicación:

```powershell
flutter run
```

Para ejecutar una plataforma o dispositivo específico:

```powershell
flutter run -d <ID_DISPOSITIVO>
```

Ejecute análisis estático:

```powershell
flutter analyze
```

Ejecute las pruebas:

```powershell
flutter test
```

## Configurar Android Studio

1. Instale Android Studio.
2. Abra **SDK Manager**.
3. Instale una plataforma Android compatible con el SDK seleccionado por Flutter.
4. Instale **Android SDK Platform-Tools**.
5. Instale **Android SDK Build-Tools**.
6. Instale **Android Emulator** si utilizará un emulador.
7. Configure el SDK de Android en Android Studio.
8. Verifique que Flutter encuentra Android Studio y el SDK:

```powershell
flutter doctor -v
```

El proyecto Android usa Java 17. Si Android Studio dispone de JDK administrado, seleccione JDK 17 en la configuración de Gradle del proyecto.

### Emulador

1. Abra **Device Manager**.
2. Cree un dispositivo virtual con Android.
3. Inicie el emulador.
4. Ejecute:

```powershell
flutter devices
flutter run
```

Desde el emulador Android, Laravel ejecutándose en el mismo PC se alcanza con:

```text
http://10.0.2.2:8000
```

`10.0.2.2` es la dirección especial del host desde el emulador Android estándar.

### Teléfono físico

1. Active las opciones de desarrollador.
2. Active la depuración USB.
3. Autorice la conexión desde el teléfono.
4. Conecte el cable o configure una depuración inalámbrica.
5. Verifique el dispositivo:

```powershell
flutter devices
```

Desde el teléfono, Laravel debe ser alcanzable mediante la dirección IP del PC en la red local.

Ejemplo:

```text
http://192.168.1.20:8000
```

Para permitir conexiones desde la red:

```powershell
php artisan serve --host=0.0.0.0 --port=8000
```

No use `localhost` o `127.0.0.1` dentro de la aplicación móvil física.

## Configurar la aplicación móvil

El servidor y la impresora se configuran desde la aplicación móvil.

1. Abra la aplicación.
2. Pulse el icono de configuración técnica.
3. Indique el PIN técnico.
4. Configure:
   - URL base del servidor.
   - IP de la impresora ZPL.
   - Puerto ZPL.
   - Nombre del terminal.
   - Minutos de inactividad.
5. Guarde los cambios.

El PIN técnico inicial del proyecto es `2026`.

Cambie el PIN técnico después de la primera puesta en marcha.

Ejemplo de URL desde el emulador:

```text
http://10.0.2.2:8000
```

Ejemplo desde teléfono físico:

```text
http://192.168.1.20:8000
```

La aplicación normaliza automáticamente la URL sin barra final y elimina un sufijo `/api/v1`; la URL técnica debe ser la base del servidor.

### Permisos Android

La aplicación requiere permisos para:

- INTERNET.
- Acceso a red.
- Cámara.
- Vibración.

Cuando Android lo solicite, autorice la cámara para escanear códigos.

## Impresoras ZPL

Las etiquetas se reciben como ZPL desde Laravel y se envían al puerto TCP 9100 de la impresora.

Configuración predeterminada:

```text
IP: 192.168.1.50
Puerto: 9100
```

Compruebe:

- La impresora admite ZPL.
- La impresora está en la misma red que el teléfono.
- El puerto 9100 está habilitado.
- El equipo puede alcanzar la IP de la impresora.

Ejemplo de prueba desde Windows:

```powershell
Test-NetConnection 192.168.1.50 -Port 9100
```

Cambie los datos desde la configuración técnica de la aplicación móvil.

## Comandos útiles

### Laravel

```powershell
php artisan route:list
php artisan migrate
php artisan migrate:status
php artisan db:seed
php artisan test
php artisan optimize:clear
php artisan serve --host=0.0.0.0 --port=8000
```

### Frontend

```powershell
npm install
npm run dev
npm run build
```

### Flutter

```powershell
cd kosmos_mobile
flutter pub get
flutter devices
flutter run
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release
```

El APK resultante se encuentra en:

```text
kosmos_mobile/build/app/outputs/flutter-apk/
```

## Solución de problemas

### Laravel no encuentra PostgreSQL

Instale o habilite:

- `pdo_pgsql`
- `pgsql`

Compruebe el archivo `.env` y reinicie:

```powershell
php artisan optimize:clear
php artisan migrate:status
```

### La migración falla al crear triggers

El usuario de PostgreSQL debe tener permisos para crear funciones y triggers.

Use una base limpia para el primer arranque:

```powershell
php artisan migrate:fresh --seed --force
```

### Vite no carga los estilos

Ejecute Vite:

```powershell
npm run dev
```

Para una compilación verificable:

```powershell
npm run build
```

### Flutter no detecta Android

Ejecute:

```powershell
flutter doctor -v
```

Verifique:

- Android SDK instalado.
- CMDLINE-TOOLS instaladas.
- Licencias aceptadas:

```powershell
flutter doctor --android-licenses
```

- Emulador iniciado o teléfono conectado.
- JDK 17 configurado.

### La aplicación móvil no conecta

En el emulador utilice `10.0.2.2`.

En teléfono físico utilice la IP del servidor.

Ejecute Laravel permitiendo conexiones externas:

```powershell
php artisan serve --host=0.0.0.0 --port=8000
```

Compruebe que el puerto 8000 esté permitido por el firewall de Windows.

### No imprime etiquetas ZPL

Compruebe:

- IP y puerto en la configuración técnica.
- Puerto 9100.
- Conectividad de red.
- Impresora configurada como ZPL.

```powershell
Test-NetConnection <IP_IMPRESORA> -Port 9100
```
