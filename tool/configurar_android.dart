// Ajusta la carpeta android/ generada por "flutter create": nombre visible y firma.
// Uso (desde la raíz del proyecto):  dart run tool/configurar_android.dart
import 'dart:io';

const marca = '// TESORERIA_FIRMA';

const bloqueKotlin = '''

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
    stderr.writeln('No existe ${gradle.path}. Ejecute primero:\n'
        'flutter create --platforms=android --org com.tesoreriaacd --project-name tesoreria_acd .');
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
      m.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="Tesorería ACD"'));
  stdout.writeln('Nombre de la app configurado.');
}
