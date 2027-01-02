// Lee app.json, la única fuente de los datos de la app, y los lleva al resto del proyecto.
// Uso (desde la raíz; no necesita "flutter pub get"):
//   dart tool/app.dart sincronizar      Copia app.json a pubspec.yaml y lib/datos_app.dart
//   dart tool/app.dart comprobar        Falla si algo no coincide con app.json
//   dart tool/app.dart version 1.1.0    Prepara una versión: app.json, changelog y sincronizar
//   dart tool/app.dart notas            Muestra los cambios de la versión actual
//   dart tool/app.dart publicacion      Datos para release.yml (formato de GITHUB_OUTPUT)
import 'dart:convert';
import 'dart:io';

/// Error que se muestra sin traza.
class ErrorApp implements Exception {
  ErrorApp(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

class DatosApp {
  DatosApp(Map<String, dynamic> j)
    : nombre = _texto(j, 'nombre'),
      descripcion = _texto(j, 'descripcion'),
      paquete = _texto(j, 'paquete'),
      version = _texto(j, 'version'),
      compilacion = j['compilacion'] is int ? j['compilacion'] as int : 0,
      desarrollador = _texto(j, 'desarrollador'),
      repositorio = _texto(j, 'repositorio'),
      licencia = _texto(j, 'licencia') {
    partesVersion(version);
    if (compilacion < 1) throw ErrorApp('app.json: "compilacion" debe ser un entero mayor que 0.');
    if (!RegExp(r'^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*){2,}$').hasMatch(paquete)) {
      throw ErrorApp('app.json: "paquete" debe tener la forma com.empresa.app.');
    }
    if (!RegExp(r'^https://github\.com/[\w.-]+/[\w.-]+$').hasMatch(repositorio)) {
      throw ErrorApp('app.json: "repositorio" debe ser una dirección de GitHub.');
    }
  }

  factory DatosApp.leer() =>
      DatosApp(jsonDecode(File('app.json').readAsStringSync()) as Map<String, dynamic>);

  final String nombre, descripcion, paquete, version, desarrollador, repositorio, licencia;
  final int compilacion;

  String get etiqueta => 'v$version';

  /// "com.tesoreriard" y "tesoreria_rd": lo que pide "flutter create".
  String get organizacion => paquete.substring(0, paquete.lastIndexOf('.'));
  String get proyecto => paquete.substring(paquete.lastIndexOf('.') + 1);

  /// Apple no admite guiones bajos: com.tesoreriard.tesoreriaRd, como lo escribe "flutter create".
  String get paqueteIOS =>
      '$organizacion.${proyecto.replaceAllMapped(RegExp(r'_([a-z0-9])'), (m) => m[1]!.toUpperCase())}';

  /// Nombre del APK, sin la extensión: tesoreria-rd-v1.2.0.
  String get archivo => '${proyecto.replaceAll('_', '-')}-$etiqueta';

  static String _texto(Map<String, dynamic> j, String campo) {
    final v = j[campo];
    if (v is! String || v.trim().isEmpty || v.contains('\n')) {
      throw ErrorApp('app.json: falta "$campo" o no es un texto de una línea.');
    }
    return v;
  }
}

/// Solo X.Y.Z: es lo que se puede comparar y lo que acepta Android sin sorpresas.
List<int> partesVersion(String v) {
  final m = RegExp(r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$').firstMatch(v);
  if (m == null) throw ErrorApp('Versión no válida: "$v". Use tres números, como 1.2.0.');
  return [for (var i = 1; i <= 3; i++) int.parse(m[i]!)];
}

int compararVersiones(String a, String b) {
  final x = partesVersion(a), y = partesVersion(b);
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i].compareTo(y[i]);
  }
  return 0;
}

final _titulo = RegExp(r'^## \[([^\]]+)\].*$', multiLine: true);

/// Texto bajo "## [nombre]" hasta la sección siguiente, o null si no está.
String? seccion(String changelog, String nombre) {
  final titulos = _titulo.allMatches(changelog).toList();
  for (var i = 0; i < titulos.length; i++) {
    if (titulos[i][1] != nombre) continue;
    final fin = i + 1 < titulos.length ? titulos[i + 1].start : changelog.length;
    return changelog.substring(titulos[i].end, fin).trim();
  }
  return null;
}

/// Pasa lo que hay en "Sin publicar" a la versión indicada y deja esa sección vacía.
String cerrarVersion(String changelog, String version, DateTime fecha) {
  if (seccion(changelog, version) != null) {
    throw ErrorApp('CHANGELOG.md ya tiene la sección [$version].');
  }
  if ((seccion(changelog, 'Sin publicar') ?? '').isEmpty) {
    throw ErrorApp('CHANGELOG.md no tiene cambios en [Sin publicar].');
  }
  final dia = fecha.toIso8601String().substring(0, 10);
  return changelog.replaceFirst(
    RegExp(r'^## \[Sin publicar\].*$', multiLine: true),
    '## [Sin publicar]\n\n## [$version] - $dia',
  );
}

String pubspecCon(DatosApp d, String pubspec) => pubspec
    .replaceFirst(RegExp(r'^name: .*$', multiLine: true), 'name: ${d.proyecto}')
    // Las comillas de JSON también valen en YAML.
    .replaceFirst(
      RegExp(r'^description: .*$', multiLine: true),
      'description: ${jsonEncode(d.descripcion)}',
    )
    .replaceFirst(
      RegExp(r'^version: .*$', multiLine: true),
      'version: ${d.version}+${d.compilacion}',
    );

String dartCon(DatosApp d) {
  String literal(String s) =>
      "'${s.replaceAllMapped(RegExp(r"[\\'$]"), (m) => '\\${m[0]}')}'";
  return '// Generado desde app.json con "dart tool/app.dart sincronizar". No lo edite.\n'
      'const nombreApp = ${literal(d.nombre)};\n'
      'const versionApp = ${literal(d.version)};\n'
      'const desarrolladorApp = ${literal(d.desarrollador)};\n'
      'const repositorioApp = ${literal(d.repositorio)};\n';
}

/// Archivos que dependen de app.json, con el contenido que deben tener.
Map<String, String> archivosDerivados(DatosApp d) => {
  'pubspec.yaml': pubspecCon(d, _leer('pubspec.yaml')),
  'lib/datos_app.dart': dartCon(d),
};

// Git puede traer los archivos con CRLF en Windows.
String _leer(String ruta) {
  final f = File(ruta);
  return f.existsSync() ? f.readAsStringSync().replaceAll('\r\n', '\n') : '';
}

void sincronizar(DatosApp d) {
  archivosDerivados(d).forEach((ruta, texto) {
    if (_leer(ruta) == texto) return;
    File(ruta).writeAsStringSync(texto);
    stdout.writeln('Actualizado: $ruta');
  });
}

void comprobar(DatosApp d) {
  final distintos = [
    for (final e in archivosDerivados(d).entries)
      if (_leer(e.key) != e.value) e.key,
  ];
  if (distintos.isNotEmpty) {
    throw ErrorApp(
      'No coincide con app.json: ${distintos.join(', ')}. '
      'Ejecute "dart tool/app.dart sincronizar".',
    );
  }
}

void prepararVersion(String nueva) {
  final texto = _leer('app.json');
  final actual = DatosApp.leer();
  final orden = compararVersiones(nueva, actual.version);
  if (orden < 0) throw ErrorApp('La versión $nueva es anterior a la actual, ${actual.version}.');
  final changelog = cerrarVersion(_leer('CHANGELOG.md'), nueva, DateTime.now());

  // Android solo actualiza si el número de compilación no baja.
  final compilacion = orden == 0 ? actual.compilacion : actual.compilacion + 1;
  File('app.json').writeAsStringSync(
    texto
        .replaceFirst(RegExp(r'"version": *"[^"]*"'), '"version": "$nueva"')
        .replaceFirst(RegExp(r'"compilacion": *\d+'), '"compilacion": $compilacion'),
  );
  File('CHANGELOG.md').writeAsStringSync(changelog);
  sincronizar(DatosApp.leer());
  stdout.writeln(
    'Versión $nueva (compilación $compilacion) preparada. '
    'Revise CHANGELOG.md; al subirla a main se publica.',
  );
}

/// Notas de la publicación: los cambios de la versión y el enlace al registro completo.
String notas(DatosApp d, String changelog) {
  final cambios = seccion(changelog, d.version) ?? '';
  if (cambios.isEmpty) {
    throw ErrorApp('CHANGELOG.md no tiene cambios en la sección [${d.version}].');
  }
  // Un enlace relativo (docs/…) no funciona en la página de la publicación.
  final absolutos = cambios.replaceAllMapped(
    RegExp(r'\]\((?!https?:|#|mailto:)([^)]+)\)'),
    (m) => '](${d.repositorio}/blob/${d.etiqueta}/${m[1]})',
  );
  return '$absolutos\n\n---\n\n'
      '[Registro de cambios completo](${d.repositorio}/blob/${d.etiqueta}/CHANGELOG.md). '
      'Desarrollado por ${d.desarrollador}. Licencia ${d.licencia}.\n';
}

void main(List<String> args) {
  try {
    final d = DatosApp.leer();
    switch (args) {
      case ['sincronizar']:
        sincronizar(d);
      case ['comprobar']:
        comprobar(d);
        stdout.writeln('${d.nombre} ${d.version}+${d.compilacion}: todo coincide con app.json.');
      case ['version', final nueva]:
        prepararVersion(nueva);
      case ['notas']:
        stdout.add(utf8.encode(notas(d, _leer('CHANGELOG.md'))));
      case ['publicacion']:
        final lista = (seccion(_leer('CHANGELOG.md'), d.version) ?? '').isNotEmpty;
        stdout.add(
          utf8.encode(
            'nombre=${d.nombre}\nversion=${d.version}\netiqueta=${d.etiqueta}\n'
            'archivo=${d.archivo}\nen_changelog=$lista\n',
          ),
        );
      default:
        throw ErrorApp('Uso: dart tool/app.dart sincronizar | comprobar | version X.Y.Z | notas | publicacion');
    }
  } on ErrorApp catch (e) {
    stderr.writeln(e);
    exitCode = 1;
  } on FormatException catch (e) {
    stderr.writeln('app.json no es un JSON válido: ${e.message}');
    exitCode = 1;
  }
}
