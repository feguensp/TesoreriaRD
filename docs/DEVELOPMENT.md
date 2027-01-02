# Desarrollo

Cómo probar, compilar, firmar y publicar la app. La estructura del código está en [ARCHITECTURE.md](ARCHITECTURE.md).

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
dart tool/configurar_android.dart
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

El flujo que genera un APK de prueba es `.github\workflows\build.yml`.

1. Suba esta carpeta a un repositorio **privado** (con GitHub Desktop: *Add existing repository*,
   *Publish*, marcando *Keep this code private*).
2. Convierta la clave a texto y cópiela al portapapeles:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\tesoreria.jks")) | Set-Clipboard
   ```

3. En GitHub: *Settings > Secrets and variables > Actions > New repository secret*. Cree:
   `KEYSTORE_BASE64` (lo copiado), `KEYSTORE_PASSWORD` y `KEY_ALIAS` (`tesoreria`).
4. Pestaña *Actions > Compilar APK > Run workflow*. Al terminar, descargue `tesoreria-rd-v1.1.0`
   (termina en la versión de `app.json`).

Use siempre la misma clave en su PC y en GitHub para poder instalar uno encima del otro.

## Compilar para iPhone y iPad

El código y la configuración están listos, pero la app todavía no se ha probado en un iPhone. Windows no
puede compilar para iOS: hace falta una Mac con Xcode, o GitHub.

**Comprobar que compila, sin Mac ni cuenta de Apple.** En GitHub, *Actions > Comprobar iOS > Run workflow*.
No genera un archivo instalable. En un repositorio privado, cada minuto de macOS descuenta diez de su cuota.

**Instalar o publicar.** Necesita una Mac. Para TestFlight y App Store, además, el Apple Developer Program,
que es de pago. En la Mac:

```bash
export EQUIPO_APPLE=ABCDE12345     # su Team ID, en developer.apple.com > Membership
dart tool/configurar_ios.dart      # crea y configura la carpeta ios/
flutter pub get
flutter run                        # en un iPhone conectado o en el simulador
flutter build ipa                  # para subir con Xcode o Transporter
```

- `ios/` no se guarda en Git. Si cambia algo ahí, hágalo en `tool/configurar_ios.dart`.
- El identificador es `com.tesoreriard.tesoreriaRd`: Apple no admite guiones bajos. Después de publicar no se
  puede cambiar.
- App Store Connect pregunta por el cifrado. La app usa AES-256-GCM para los respaldos: responda usted, según
  las reglas de exportación de Apple.
- `release.yml` publica solo el APK.

Antes de publicar, pruebe en un iPhone real: Face ID o código, los avisos, compartir y guardar un PDF,
adjuntar una foto, crear y restaurar un respaldo, y que la vista de apps recientes salga tapada.

Diferencias con Android: iOS guarda hasta 64 avisos pendientes, así que la app programa los 60 más próximos.
Para adjuntar una imagen pregunta si está en Fotos o en Archivos.

## Publicar una versión

Los datos de la app están en [app.json](../app.json). Si cambia alguno, ejecute `.\dev.ps1 sync` para
copiarlo a `pubspec.yaml` y a la app. No cambie `paquete`: Android lo tomaría como otra app.

1. Anote los cambios en `CHANGELOG.md`, bajo **[Sin publicar]**.
2. Prepare la versión:

   ```powershell
   .\dev.ps1 version -Number 1.1.0
   ```

   Cambia `app.json`, suma uno a `compilacion` y pasa lo que estaba sin publicar a `[1.1.0]`, con la fecha.
3. Revise, guarde en un commit y suba a `main`.

`.github\workflows\release.yml` hace el resto: prueba, compila con su firma, crea la etiqueta `v1.1.0` y
publica el APK con los cambios de esa versión. No publica si la etiqueta ya existe o si falta la sección
en `CHANGELOG.md`, y se detiene si faltan los secretos de la firma.
