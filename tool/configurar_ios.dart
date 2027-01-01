// Crea la carpeta ios/ si falta y la ajusta con los datos de app.json: nombre, permisos, icono,
// pantalla de inicio y vista de apps recientes.
// Uso (desde la raíz del proyecto):  dart tool/configurar_ios.dart
// Funciona en cualquier sistema, pero compilar para iOS exige una Mac con Xcode.
//
// Para firmar, ponga antes el identificador de su equipo de Apple en la variable EQUIPO_APPLE.
import 'dart:convert';
import 'dart:io';

import 'app.dart';

const proyecto = 'ios/Runner.xcodeproj/project.pbxproj';

Future<void> main() async {
  final app = DatosApp.leer();
  if (!File(proyecto).existsSync()) await crearIOS(app);
  if (!File(proyecto).readAsStringSync().contains(
    'PRODUCT_BUNDLE_IDENTIFIER = ${app.paqueteIOS};',
  )) {
    stderr.writeln(
      'La carpeta ios/ no usa el identificador ${app.paqueteIOS}, que sale de app.json. '
      'Borre ios/ y repita.',
    );
    exit(1);
  }
  final plist = File('ios/Runner/Info.plist');
  plist.writeAsStringSync(plistCon(app, plist.readAsStringSync()));
  instalarImagenes();
  File('ios/Runner/AppDelegate.swift').writeAsStringSync(_appDelegate);
  configurarEquipo(Platform.environment['EQUIPO_APPLE'] ?? '');
  stdout.writeln('iOS configurado: ${app.nombre}, ${app.paqueteIOS}.');
}

Future<void> crearIOS(DatosApp app) async {
  final proceso = await Process.start(
    'flutter',
    [
      'create',
      '--platforms=ios',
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

/// Info.plist con cada clave puesta una sola vez, aunque se repita la configuración.
String plistCon(DatosApp app, String plist) {
  String texto(String s) => '<string>${const HtmlEscape(HtmlEscapeMode.element).convert(s)}</string>';
  final claves = {
    'CFBundleDisplayName': texto(app.nombre),
    'CFBundleDevelopmentRegion': texto('es'),
    // Idiomas de los diálogos del sistema, como el de compartir.
    'CFBundleLocalizations':
        '<array>\n\t\t<string>es</string>\n\t\t<string>en</string>\n\t\t<string>fr</string>\n\t</array>',
    // Sin este texto, iOS cierra la app al pedir Face ID.
    'NSFaceIDUsageDescription': texto('Para abrir la tesorería solo con su rostro.'),
    'NSPhotoLibraryUsageDescription': texto(
      'Para adjuntar la foto de un comprobante o el logo de la iglesia.',
    ),
  };
  claves.forEach((clave, valor) {
    final actual = RegExp('\\t<key>$clave</key>\\s*(<string>[^<]*</string>|<array>[\\s\\S]*?</array>)');
    final nuevo = '\t<key>$clave</key>\n\t$valor';
    if (actual.hasMatch(plist)) {
      plist = plist.replaceFirst(actual, nuevo);
    } else {
      final fin = plist.lastIndexOf('</dict>');
      if (fin < 0) throw ErrorApp('ios/Runner/Info.plist no tiene el formato esperado.');
      plist = '${plist.substring(0, fin)}$nuevo\n${plist.substring(fin)}';
    }
  });
  return plist;
}

void instalarImagenes() {
  const recursos = 'ios/Runner/Assets.xcassets';
  final icono = Directory('$recursos/AppIcon.appiconset')..createSync(recursive: true);
  for (final f in icono.listSync().whereType<File>()) {
    if (f.path.endsWith('.png')) f.deleteSync();
  }
  // Xcode saca los demás tamaños de este.
  File('images/ios/icono-1024.png').copySync('${icono.path}/icono-1024.png');
  File('${icono.path}/Contents.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'images': [
        {
          'filename': 'icono-1024.png',
          'idiom': 'universal',
          'platform': 'ios',
          'size': '1024x1024',
        },
      ],
      'info': {'author': 'xcode', 'version': 1},
    }),
  );

  for (final escala in ['', '@2x', '@3x']) {
    File('images/ios/inicio$escala.png')
        .copySync('$recursos/LaunchImage.imageset/LaunchImage$escala.png');
  }
  // El mismo azul de la cabecera de Inicio, 12263F.
  final pantalla = File('ios/Runner/Base.lproj/LaunchScreen.storyboard');
  final texto = pantalla.readAsStringSync();
  final fondo = RegExp(r'<color key="backgroundColor"[^>]*/>');
  if (!fondo.hasMatch(texto)) throw ErrorApp('LaunchScreen.storyboard no tiene color de fondo.');
  pantalla.writeAsStringSync(
    texto.replaceFirst(
      fondo,
      '<color key="backgroundColor" red="0.0706" green="0.149" blue="0.2471" alpha="1" '
      'colorSpace="custom" customColorSpace="sRGB"/>',
    ),
  );
}

/// Deja el equipo en los archivos que Xcode lee al firmar. Sin equipo no cambia nada.
void configurarEquipo(String equipo) {
  if (equipo.isEmpty) return;
  if (!RegExp(r'^[A-Z0-9]{10}$').hasMatch(equipo)) {
    throw ErrorApp('EQUIPO_APPLE debe tener 10 letras mayúsculas o números.');
  }
  for (final modo in ['Debug', 'Release']) {
    final f = File('ios/Flutter/$modo.xcconfig');
    final sin = f.readAsLinesSync().where((l) => !l.startsWith('DEVELOPMENT_TEAM')).join('\n');
    f.writeAsStringSync('$sin\nDEVELOPMENT_TEAM=$equipo\n');
  }
  stdout.writeln('Equipo de Apple configurado.');
}

const _appDelegate = '''
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var cortinas: [UIView] = []

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    // Oculta el contenido en la vista de apps recientes.
    let centro = NotificationCenter.default
    centro.addObserver(
      self, selector: #selector(tapar(_:)), name: UIScene.willDeactivateNotification, object: nil)
    centro.addObserver(
      self, selector: #selector(destapar(_:)), name: UIScene.didActivateNotification, object: nil)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }

  @objc private func tapar(_ aviso: Notification) {
    guard cortinas.isEmpty, let escena = aviso.object as? UIWindowScene else { return }
    for ventana in escena.windows {
      let cortina = UIView(frame: ventana.bounds)
      cortina.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      cortina.backgroundColor = UIColor(red: 0.0706, green: 0.149, blue: 0.2471, alpha: 1)
      ventana.addSubview(cortina)
      cortinas.append(cortina)
    }
  }

  @objc private func destapar(_ aviso: Notification) {
    cortinas.forEach { \$0.removeFromSuperview() }
    cortinas.removeAll()
  }
}
''';
