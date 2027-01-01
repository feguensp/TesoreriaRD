<p align="center"><img src="images/icono.png" alt="Icono: una T cuyo travesaño es la barra de cuadre" width="128"></p>

# Tesorería ACD (Android)

App local (sin internet) con las reglas del libro de Excel: ingresos por sobre, egresos con
impuesto bancario, departamentos por porcentaje o partida, traslados, conciliación, remesas,
conteo del sábado, informes PDF, exportación a Excel, recibos y respaldo.

> **Estado:** este código se escribió sin poder compilarlo. Espere algunos errores en la primera
> compilación. Copie el mensaje completo del error y pídame la corrección.

## Pantallas

Son **mockups del diseño propuesto** en [docs/DESIGN.md](docs/DESIGN.md), con datos de ejemplo.
La app actual todavía no se ve así.

| Tablero | Nuevo sobre | Departamentos |
| :---: | :---: | :---: |
| <img src="images/pantallas/1-tablero.png" alt="Tablero con la barra de cuadre" width="240"> | <img src="images/pantallas/3-nuevo-sobre.png" alt="Formulario de un sobre con varios conceptos" width="240"> | <img src="images/pantallas/4-departamentos.png" alt="Saldo de cada departamento" width="240"> |

Más pantallas: [Registros](images/pantallas/2-registros.png), [Informes](images/pantallas/5-informes.png)
y [Conciliación](images/pantallas/6-conciliacion.png).

## Comandos rápidos

En PowerShell, desde la carpeta del proyecto, `.\dev.ps1` muestra todas las tareas.

```powershell
.\dev.ps1 deps      # instalar dependencias
.\dev.ps1 test      # pruebas
.\dev.ps1 run       # ejecutar en el teléfono
.\dev.ps1 apk       # construir el APK
```

Si Windows bloquea el script, ejecútelo así, que solo afecta esa vez:
`powershell -ExecutionPolicy Bypass -File .\dev.ps1 test`

## Documentación

| Archivo | Contenido |
| --- | --- |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Estructura, datos, reglas y decisiones |
| [docs/DESIGN.md](docs/DESIGN.md) | Pautas de diseño y auditoría de la interfaz |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Errores conocidos y plan por fases |
| [CHANGELOG.md](CHANGELOG.md) | Cambios por versión |
| [LICENCE](LICENCE) | Licencia MIT |

## Antes de usarla con datos reales: la firma

Android solo permite **actualizar** una app si la nueva versión está firmada con la misma clave.
Con otra clave hay que desinstalar, y al desinstalar se borran los datos. Cree la clave una sola
vez y guárdela (junto con su contraseña) en un lugar seguro. **No la suba a GitHub.**

En PowerShell, desde la carpeta del proyecto (`keytool` viene con Android Studio, normalmente en
`C:\Program Files\Android\Android Studio\jbr\bin`):

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore tesoreria.jks -keyalg RSA -keysize 2048 -validity 10000 -alias tesoreria
```

## Compilar en su PC

Necesita Flutter 3.50 instalado y el plugin de Flutter en Android Studio.

```powershell
flutter create --platforms=android --org com.tesoreriaacd --project-name tesoreria_acd .
dart run tool/configurar_android.dart
flutter pub get
flutter test
```

Copie `tesoreria.jks` dentro de `android\` y cree `android\key.properties`:

```
storeFile=tesoreria.jks
storePassword=SU_CONTRASEÑA
keyPassword=SU_CONTRASEÑA
keyAlias=tesoreria
```

Luego:

```powershell
flutter build apk --release
```

El APK queda en `build\app\outputs\flutter-apk\app-release.apk`.

## Compilar en GitHub

El flujo que genera el APK es `.github\workflows\release.yml`.

1. Suba esta carpeta a un repositorio **privado** (con GitHub Desktop: *Add existing repository*,
   *Publish*, marcando *Keep this code private*).
2. Convierta la clave a texto y cópiela al portapapeles:
   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\tesoreria.jks")) | Set-Clipboard
   ```
3. En GitHub: *Settings > Secrets and variables > Actions > New repository secret*. Cree:
   `KEYSTORE_BASE64` (lo copiado), `KEYSTORE_PASSWORD` y `KEY_ALIAS` (`tesoreria`).
4. Pestaña *Actions > Compilar APK > Run workflow*. Al terminar, descargue `tesoreria-acd-apk`.

Use siempre la misma clave en su PC y en GitHub para poder instalar uno encima del otro.

## Primeros pasos en la app

1. **Más > Datos de la iglesia**: revise nombre, impuesto (0.20%) y lo pendiente por remitir.
2. **Más > Cuentas** y **Departamentos**: escriba los saldos iniciales. La suma de las cuentas debe
   ser igual a lo pendiente por remitir más los saldos de los departamentos (Tablero: CUADRADO).
3. Registre en **Registros** con el botón `+`.
4. **Más > Respaldo**: haga un respaldo cada semana y guárdelo fuera de la app.

La app empieza en el año 2027. No importa el libro de Excel: los movimientos se escriben en la app.

## Reinstalar la app

Instale el APK, abra **Más > Respaldo y restauración > Restaurar desde un archivo** y elija su
último respaldo (`Respaldo_Tesoreria_AAAA-MM-DD.json`). Los nuevos respaldos requieren la clave de al menos
12 caracteres elegida al exportar. Guárdela por separado. Si la pierde, no podrá abrir el archivo.
La app también lee respaldos v1 sin clave. Proteja esos archivos porque contienen nombres y montos.
