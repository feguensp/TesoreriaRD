// Crea la carpeta android/ si falta y la ajusta con los datos de app.json: nombre, icono y firma.
// Uso (desde la raíz del proyecto):  dart tool/configurar_android.dart
import 'dart:convert';
import 'dart:io';

import 'app.dart';

const marca = '// TESORERIA_FIRMA';

const bloqueKotlin =
    '''

$marca
val tesoreriaArchivo = rootProject.file("key.properties")
if (tesoreriaArchivo.exists()) {
    val tesoreria = Properties()
    tesoreriaArchivo.inputStream().use { tesoreria.load(it) }
    android {
        signingConfigs {
            create("tesoreria") {
                storeFile = rootProject.file(tesoreria.getProperty("storeFile"))
                storePassword = tesoreria.getProperty("storePassword")
                keyAlias = tesoreria.getProperty("keyAlias")
                keyPassword = tesoreria.getProperty("keyPassword")
            }
        }
        buildTypes {
            getByName("release") {
                signingConfig = signingConfigs.getByName("tesoreria")
            }
        }
    }
}
''';

Future<void> main() async {
  final app = DatosApp.leer();
  final gradle = File('android/app/build.gradle.kts');
  if (!gradle.existsSync()) await crearAndroid(app);
  var texto = gradle.readAsStringSync();
  if (!texto.contains('applicationId = "${app.paquete}"')) {
    stderr.writeln(
      'La carpeta android/ no usa el paquete ${app.paquete} de app.json. '
      'Guarde su clave de firma, borre android/ y repita.',
    );
    exit(1);
  }
  if (!texto.contains(marca)) {
    texto = 'import java.util.Properties\n$texto$bloqueKotlin';
    gradle.writeAsStringSync(texto);
    stdout.writeln('Firma configurada.');
  }

  final manifiesto = File('android/app/src/main/AndroidManifest.xml');
  final m = manifiesto.readAsStringSync();
  manifiesto.writeAsStringSync(
    m.replaceFirst(
      RegExp(r'android:label="[^"]*"'),
      'android:label="${const HtmlEscape().convert(app.nombre)}"',
    ),
  );
  stdout.writeln('Nombre de la app configurado.');
  instalarIcono();
  configurarAvisos(gradle, manifiesto);
  configurarBloqueo();
}

Future<void> crearAndroid(DatosApp app) async {
  final proceso = await Process.start(
    'flutter',
    [
      'create',
      '--platforms=android',
      '--org',
      app.organizacion,
      '--project-name',
      app.proyecto,
      '.',
    ],
    runInShell: Platform.isWindows, // flutter.bat
    mode: ProcessStartMode.inheritStdio,
  );
  final codigo = await proceso.exitCode;
  if (codigo != 0) exit(codigo);
}

void instalarIcono() {
  const recursos = 'android/app/src/main/res';
  const tamanos = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};
  for (final entrada in tamanos.entries) {
    final carpeta = Directory('$recursos/mipmap-${entrada.key}')..createSync(recursive: true);
    File('images/launcher/icono${entrada.value}.png').copySync('${carpeta.path}/ic_launcher.png');
  }

  final capas = Directory('$recursos/drawable-xxxhdpi')..createSync(recursive: true);
  for (final capa in ['fondo', 'frente']) {
    File('images/icono-adaptable-$capa.png').copySync('${capas.path}/ic_launcher_$capa.png');
  }
  final adaptable = Directory('$recursos/mipmap-anydpi-v26')..createSync(recursive: true);
  File('${adaptable.path}/ic_launcher.xml').writeAsStringSync(
    '''<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_fondo" />
    <foreground android:drawable="@drawable/ic_launcher_frente" />
</adaptive-icon>
''',
  );
}

// Recursos generados por flutter create. Configuración repetible.
void configurarAvisos(File gradle, File manifiesto) {
  var k = gradle.readAsStringSync();
  if (!k.contains('isCoreLibraryDesugaringEnabled')) {
    k = k.replaceFirst(
      'compileOptions {',
      'compileOptions {\n        isCoreLibraryDesugaringEnabled = true',
    );
    k += '''

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
''';
  }
  k = k.replaceFirst(
    'compileSdk = flutter.compileSdkVersion',
    'compileSdk = maxOf(37, flutter.compileSdkVersion)',
  );
  gradle.writeAsStringSync(k);
  var m = manifiesto.readAsStringSync();
  if (!m.contains('ScheduledNotificationBootReceiver')) {
    m = m
        .replaceFirst(
          '<application',
          '''<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
    <application''',
        )
        .replaceFirst(
          '</application>',
          '''    <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />
            </intent-filter>
        </receiver>
    </application>''',
        );
    manifiesto.writeAsStringSync(m);
  }
}

// local_auth necesita una FragmentActivity y, en Android 8 y anteriores, un tema AppCompat.
void configurarBloqueo() {
  final actividad = Directory('android/app/src/main/kotlin')
      .listSync(recursive: true)
      .whereType<File>()
      .firstWhere((f) => f.path.endsWith('MainActivity.kt'));
  final paquete = RegExp(
    r'^package .+$',
    multiLine: true,
  ).firstMatch(actividad.readAsStringSync())![0]!.trim();
  actividad.writeAsStringSync('''$paquete

import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Oculta el contenido en la vista de apps recientes.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(false)
        } else {
            // Antes de Android 13 la única forma también impide las capturas de pantalla.
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }
}
''');

  var temas = 0;
  final inicio = RegExp(r'(<style name="LaunchTheme" parent=")[^"]*(")');
  for (final carpeta in Directory('android/app/src/main/res').listSync().whereType<Directory>()) {
    final estilos = File('${carpeta.path}/styles.xml');
    if (!estilos.existsSync()) continue;
    final texto = estilos.readAsStringSync();
    if (!inicio.hasMatch(texto)) continue;
    estilos.writeAsStringSync(
      texto.replaceFirstMapped(
        inicio,
        (m) => '${m[1]}Theme.AppCompat.DayNight.NoActionBar${m[2]}',
      ),
    );
    temas++;
  }
  if (temas == 0) {
    stderr.writeln('No se encontró LaunchTheme en styles.xml.');
    exit(1);
  }
  stdout.writeln('Bloqueo y vista de recientes configurados.');
}
