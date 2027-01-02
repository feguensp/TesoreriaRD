import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/datos_app.dart';
import 'package:tesoreria_rd/ui/acerca.dart';

import '../tool/app.dart';

const _changelog = '''
# Registro

## [Sin publicar]

### Añadido

- Algo nuevo.

## [1.0.0] - 2027-01-01

### Corregido

- Algo viejo.
''';

void main() {
  test('pubspec.yaml y lib/datos_app.dart coinciden con app.json', () {
    final d = DatosApp.leer();
    comprobar(d);
    expect([nombreApp, versionApp], [d.nombre, d.version]);
    expect([desarrolladorApp, repositorioApp], [d.desarrollador, d.repositorio]);
    expect(
      File('LICENCE').readAsStringSync(),
      contains(derechosApp.replaceFirst('©', 'Copyright (c)')),
    );
  });

  test('El paquete de Android no cambia: con otro no se actualiza la app instalada', () {
    final d = DatosApp.leer();
    expect(d.paquete, 'com.tesoreriard.tesoreria_rd');
    expect([d.organizacion, d.proyecto], ['com.tesoreriard', 'tesoreria_rd']);
  });

  test('El APK lleva la versión de la etiqueta', () {
    final d = DatosApp.leer();
    expect(d.archivo, 'tesoreria-rd-${d.etiqueta}');
  });

  test('Las notas son solo las de la versión', () {
    expect(seccion(_changelog, '1.0.0'), '### Corregido\n\n- Algo viejo.');
    expect(seccion(_changelog, 'Sin publicar'), '### Añadido\n\n- Algo nuevo.');
    expect(seccion(_changelog, '1.0'), isNull);
  });

  test('Los enlaces de las notas funcionan fuera del repositorio', () {
    final d = DatosApp.leer();
    final r = notas(d, '## [${d.version}]\n\n- [a](docs/A.md) y [b](https://b.org)');
    expect(r, contains('[a](${d.repositorio}/blob/${d.etiqueta}/docs/A.md) y [b](https://b.org)'));
  });

  test('Cerrar una versión pasa a ella lo que estaba sin publicar', () {
    final r = cerrarVersion(_changelog, '1.1.0', DateTime(2027, 2, 3));
    expect(r, contains('## [Sin publicar]\n\n## [1.1.0] - 2027-02-03\n'));
    expect(seccion(r, 'Sin publicar'), isEmpty);
    expect(seccion(r, '1.1.0'), '### Añadido\n\n- Algo nuevo.');
    expect(seccion(r, '1.0.0'), seccion(_changelog, '1.0.0'));
    expect(() => cerrarVersion(r, '1.2.0', DateTime(2027)), throwsA(isA<ErrorApp>()));
    expect(() => cerrarVersion(_changelog, '1.0.0', DateTime(2027)), throwsA(isA<ErrorApp>()));
  });

  test('Las versiones se comparan por número', () {
    expect(compararVersiones('1.10.0', '1.9.0'), 1);
    expect(compararVersiones('1.0.0', '1.0.0'), 0);
    for (final mala in ['1.0', 'v1.0.0', '1.0.0-beta', '01.0.0']) {
      expect(() => partesVersion(mala), throwsA(isA<ErrorApp>()), reason: mala);
    }
  });
}
