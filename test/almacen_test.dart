import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';

void main() {
  late Directory dir;

  setUp(() async => dir = await Directory.systemTemp.createTemp('tesoreria'));
  tearDown(() async => dir.delete(recursive: true));

  File principal() => File('${dir.path}/tesoreria.json');

  /// Deja un archivo principal, su .bak y la copia del día.
  Future<void> preparar() async {
    final a = Almacen(directorio: dir);
    await a.cargar();
    await a.cambiar(() => a.datos.iglesia = 'Primera');
    await a.cambiar(() => a.datos.iglesia = 'Segunda');
  }

  test('con el archivo dañado ofrece las copias y no lo sobrescribe', () async {
    await preparar();
    await principal().writeAsString('{dañado');

    final a = Almacen(directorio: dir);
    await a.cargar();
    expect(a.errorCarga, isNotNull);
    expect(await principal().readAsString(), '{dañado');

    final copias = await a.recuperables();
    expect(copias.first.nombre, 'Copia anterior al último cambio');
    expect(copias.first.datos.iglesia, 'Primera');
  });

  test('restaurar una copia conserva aparte el archivo dañado', () async {
    await preparar();
    await principal().writeAsString('{dañado');
    final a = Almacen(directorio: dir);
    await a.cargar();

    await a.restaurar((await a.recuperables()).first.datos);

    expect(a.errorCarga, isNull);
    final otro = Almacen(directorio: dir);
    await otro.cargar();
    expect(otro.datos.iglesia, 'Primera');
    final danados = dir.listSync().where((f) => f.path.contains('.danado_'));
    expect(danados.length, 1);
  });

  test('no ofrece copias ilegibles', () async {
    await preparar();
    await File('${principal().path}.bak').writeAsString('basura');
    final a = Almacen(directorio: dir);
    await a.cargar();
    final nombres = (await a.recuperables()).map((c) => c.nombre);
    expect(nombres, isNot(contains('Copia anterior al último cambio')));
  });
}
