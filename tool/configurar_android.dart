// Ajusta la carpeta android/ generada por "flutter create": nombre, icono y firma.
// Uso (desde la raíz del proyecto):  dart run tool/configurar_android.dart
import 'dart:io';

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

void main() {
  final gradle = File('android/app/build.gradle.kts');
  if (!gradle.existsSync()) {
    stderr.writeln(
      'No existe ${gradle.path}. Ejecute primero:\n'
      'flutter create --platforms=android --org com.tesoreriaacd --project-name tesoreria_acd .',
    );
    exit(1);
  }
  var texto = gradle.readAsStringSync();
  if (!texto.contains(marca)) {
    texto = 'import java.util.Properties\n$texto$bloqueKotlin';
    gradle.writeAsStringSync(texto);
    stdout.writeln('Firma configurada.');
  }

  final manifiesto = File('android/app/src/main/AndroidManifest.xml');
  final m = manifiesto.readAsStringSync();
  manifiesto.writeAsStringSync(
    m.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="Tesorería ACD"'),
  );
  stdout.writeln('Nombre de la app configurado.');
  instalarIcono();
  configurarAvisos(gradle, manifiesto);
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
