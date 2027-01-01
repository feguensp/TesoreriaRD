import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/adjuntos.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/modelos.dart';

void main() {
  late Directory dir;
  late Almacen a;
  Future<Almacen> cargar() async {
    final otro = Almacen(directorio: dir);
    await otro.cargar();
    expect(otro.errorCarga, isNull);
    return otro;
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('perfil');
    a = await cargar();
  });
  tearDown(() => dir.delete(recursive: true));

  test('La zona es un número natural de dos cifras como máximo', () {
    for (final (texto, zona) in [
      ('3', '3'), (' 07 ', '7'), ('99', '99'), ('0', ''), ('00', ''),
      ('100', ''), ('-1', ''), ('1.5', ''), ('tres', ''), ('', ''),
    ]) {
      expect(leerZona(texto), zona, reason: texto);
    }
  });

  test('La app empieza sin datos de ninguna iglesia', () {
    final j = Datos.inicial().toJson();
    for (final campo in [
      'iglesia', 'distrito', 'zona', 'asociacion', 'direccion', 'telefono', 'logo', //
      'tesorero', 'anciano', 'mayordomia', 'diacono', 'auditorLocal', 'auditorExterno',
    ]) {
      expect(j[campo], '', reason: campo);
    }
  });

  test('El membrete omite lo que falta, sin comas ni barras sueltas', () {
    final d = Datos.inicial()
      ..distrito = 'Haina I'
      ..asociacion = 'Asociación Central Dominicana';
    expect(d.ubicacion, 'Distrito Haina I, Asociación Central Dominicana');
    expect(d.contacto, isEmpty);
    d
      ..zona = '3'
      ..telefono = '809-000-0000';
    expect(d.ubicacion, 'Distrito Haina I, Zona 3, Asociación Central Dominicana');
    expect(d.contacto, '809-000-0000');
    d.direccion = 'Calle 1';
    expect(d.contacto, 'Calle 1 | 809-000-0000');
  });

  test('Un libro anterior con «ACD» muestra el nombre completo del campo', () {
    final j = Datos.inicial().toJson()..['asociacion'] = 'ACD';
    expect(Datos.fromJson(j).asociacion, 'Asociación Central Dominicana');
  });

  test('El perfil y el logo se conservan, y el logo viaja en el respaldo', () async {
    final imagen = List.generate(900, (i) => i % 256);
    await a.cambiar(() {
      a.datos
        ..zona = '3'
        ..anciano = 'Samuel'
        ..logo = base64Encode(imagen);
    });
    expect(esAdjunto(a.datos.logo), isTrue);
    expect(a.logo, imagen);
    final otro = await cargar();
    expect((otro.datos.zona, otro.datos.anciano), ('3', 'Samuel'));
    expect(otro.logo, imagen);
    // Otro teléfono, solo con el respaldo.
    final copia = Almacen.leerRespaldo(await a.bytesRespaldo());
    final lejos = await Directory.systemTemp.createTemp('lejos');
    addTearDown(() => lejos.delete(recursive: true));
    final nuevo = Almacen(directorio: lejos);
    await nuevo.cargar();
    await nuevo.restaurar(copia);
    expect(nuevo.logo, imagen);
  });

  test('La factura de un gasto se guarda aparte y la bitácora anota solo su referencia', () async {
    final e = Egreso(
      id: 'e',
      fecha: DateTime(a.libro.anio),
      categoriaId: a.libro.categorias.last.id,
      cuentaId: 'caja',
      monto: 100,
      soporte: base64Encode(List.filled(5000, 7)),
      soporteNombre: 'factura.jpg',
    );
    await a.cambiar(() => a.libro.egresos.add(e));
    expect(esAdjunto(a.libro.egresos.single.soporte), isTrue);
    expect(File('${dir.path}/tesoreria.json').lengthSync(), lessThan(20000));
    expect(await (await cargar()).adjunto(a.libro.egresos.single.soporte), List.filled(5000, 7));
  });

  test('Eliminar todo borra el libro, las copias y los adjuntos, y respeta lo ajeno', () async {
    final ajeno = File('${dir.path}/foto.png')..writeAsStringSync('mía');
    await a.cambiar(() {
      a.datos
        ..iglesia = 'Nombre que no debe quedar'
        ..logo = base64Encode([1, 2, 3, 4]);
    });
    await a.restaurar(a.datos);
    expect(dir.listSync(recursive: true).whereType<File>().length, greaterThan(3));
    await a.eliminarTodo();
    expect(dir.listSync(recursive: true).whereType<File>().map((f) => f.uri), [ajeno.uri]);
    expect(a.libro.ingresos, isEmpty);
    expect(a.logo, isNull);
    expect(a.conPerfiles, isFalse);
    expect(a.datos.iglesia, isNot('Nombre que no debe quedar'));
    expect((await cargar()).datos.toJson(), a.datos.toJson());
  });

  test('Solo tesorería puede eliminar los datos', () async {
    await a.crearPerfil('Ana', 'Tesorería', 'clave-de-prueba-1');
    a.salir();
    await expectLater(a.eliminarTodo(), throwsStateError);
    expect(File('${dir.path}/tesoreria.json').existsSync(), isTrue);
  });
}
