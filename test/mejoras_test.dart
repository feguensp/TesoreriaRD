import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/contabilidad.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/respaldo_seguro.dart';

void main() {
  late Directory dir;
  late Almacen a;
  late Libro l;
  Future<Almacen> cargar() async {
    final otro = Almacen(directorio: dir);
    await otro.cargar();
    expect(otro.errorCarga, isNull);
    return otro;
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('acd');
    a = await cargar();
    l = a.libro;
  });
  tearDown(() async => dir.delete(recursive: true));
  Ingreso linea(String id, [String sobre = 'A']) => Ingreso(
    id: id,
    sobreId: sobre,
    fecha: DateTime(l.anio),
    conceptoId: 'ofrenda',
    cuentaId: 'caja',
    monto: 10000,
  );
  Future<Directory> impedirEscritura() => Directory('${dir.path}/tesoreria.json.tmp').create();

  test('M01 escritura fallida y reintento sin duplicar', () async {
    final bloqueo = await impedirEscritura();
    await expectLater(a.guardarSobre([linea('1')]), throwsA(isA<FileSystemException>()));
    expect(l.ingresos, isEmpty);
    await bloqueo.delete();
    await a.guardarSobre([linea('1')]);
    expect((await cargar()).libro.ingresos.single.id, '1');
  });
  test('M02 editar dos líneas y separar sobres anónimos', () async {
    final x = linea('1'), y = linea('2')..conceptoId = idDiezmo;
    await a.guardarSobre([x, y, linea('3', 'B')]);
    final editadas = l
        .lineasSobre(x)
        .map((i) => Ingreso.fromJson(i.toJson())..fecha = DateTime(l.anio, 2))
        .toList();
    await a.guardarSobre(editadas, reemplazar: {'1', '2'});
    final libro = (await cargar()).libro;
    expect(libro.lineasSobre(y).map((i) => i.fecha.month), [2, 2]);
    expect(libro.ingresos.length, 3);
    final viejo = linea('4', '');
    libro.ingresos.addAll([viejo, linea('5', '')]);
    expect(libro.ambiguo(viejo), isTrue);
    expect(libro.lineasSobre(viejo), [viejo]);
  });
  test('M03 proteger saldo o extracto incluso sin movimientos', () {
    final c = l.cuentas.first;
    expect(l.cuentaEnUso(c.id), isFalse);
    c.inicial = 50000;
    expect(l.cuentaEnUso(c.id), isTrue);
    c.inicial = 0;
    l.extractos.add(Extracto(cuentaId: c.id, mes: 1));
    expect(l.cuentaEnUso(c.id), isTrue);
  });
  test('M04 y M10 desmarcar y repetir el arrastre sin duplicar', () {
    final c = l.cuentas.firstWhere((c) => c.esBanco);
    l.transito.add(
      Transito(
        id: 'cheque',
        cuentaId: c.id,
        fecha: DateTime(l.anio - 1, 12),
        monto: -100,
        fechaBanco: DateTime(l.anio + 1, 1),
      ),
    );
    final calculo = Calculo(l);
    final siguiente = calculo.libroSiguiente();
    final enero = Calculo(siguiente);
    expect(enero.enTransito(c.id, 1), isEmpty);
    enero.marcadas(c.id).single.marcar(null);
    final previa = Libro.fromJson(siguiente.toJson());
    c.inicial = 850;
    calculo.trasladarSaldos(previa);
    expect(siguiente.cuentas.firstWhere((x) => x.id == c.id).inicial, 0);
    expect(Calculo(previa).saldoCuenta(c.id, 1), 850);
    calculo.trasladarSaldos(previa);
    expect(Calculo(previa).enTransito(c.id, 1).single.id, 'cheque');
  });
  test('M05 ningún destino negativo, suma exacta', () {
    final calc = Calculo(l);
    calc.concepto('ofrenda')!
      ..campo = 0.5
      ..mundial = 0.5
      ..radio = 0;
    for (var n = 1; n <= 100; n++) {
      final r = calc.reparto(linea('1')..monto = n);
      expect([r.campo, r.mundial, r.radio, r.local], everyElement(greaterThanOrEqualTo(0)));
      expect(r.campo + r.mundial + r.radio + r.local, n);
    }
  });
  test('M06 mantener reglas al guardar y volver a abrir', () async {
    await a.guardarSobre([linea('1')]);
    final e = Egreso(
      id: 'e',
      fecha: DateTime(l.anio),
      categoriaId: idRemesa,
      cuentaId: 'popular',
      metodo: 'Cheque',
      monto: 10000,
    );
    l.egresos.add(e);
    final calc = Calculo(l)..fijarReglas();
    final impuesto = calc.impuesto(e);
    await a.cambiar(() {
      l.tasaImpuesto = 0.05;
      calc.concepto('ofrenda')!.campo = 0.1;
    });
    final otro = (await cargar()).libro;
    expect(Calculo(otro).impuesto(otro.egresos.single), impuesto);
    expect(Calculo(otro).reparto(otro.ingresos.single).campo, 2000);
  });
  test('M07 identificar la línea con destino desconocido', () async {
    final roto = linea('rota')..deptoId = 'perdido';
    await expectLater(
      a.guardarSobre([roto]),
      throwsA(isA<FormatException>().having((e) => e.message, 'línea', contains('rota'))),
    );
    expect(l.ingresos, isEmpty);
  });
  test('M08 restauración fallida conserva datos y saldo en disco', () async {
    await a.guardarSobre([linea('1')]);
    await impedirEscritura();
    await expectLater(a.restaurar(Datos.inicial()), throwsA(isA<FileSystemException>()));
    expect(a.libro, same(l));
    expect(Calculo((await cargar()).libro).saldoCuenta('caja', 1), 10000);
  });
  test('Migrar v1 conserva importes y fija las reglas disponibles', () async {
    l.ingresos.add(linea('viejo'));
    final anterior = jsonDecode(utf8.decode(await a.bytesRespaldo())) as Map;
    anterior['version'] = 1;
    final ingreso = anterior['datos']['libros'][0]['ingresos'][0] as Map;
    ingreso.remove('regla');
    ingreso.remove('sobreId');
    final bytes = utf8.encode(jsonEncode(anterior));
    expect(protegido(bytes), isFalse);
    await a.restaurar(Almacen.leerRespaldo(bytes));
    final migrado = (await cargar()).libro.ingresos.single;
    expect(migrado.monto, 10000);
    expect(migrado.sobreId, isEmpty);
    expect(migrado.regla!.campo, 0.2);
    expect(jsonDecode(utf8.decode(await a.bytesRespaldo()))['version'], 7);
  });
  test('Los respaldos .json cifrados de la 1.0.0 se siguen abriendo', () async {
    final bytes = File('test/datos/respaldo_v2.json').readAsBytesSync();
    expect(protegido(bytes), isTrue);
    final copia = Almacen.leerRespaldo(await abrirProtegido(bytes, 'clave de ejemplo'));
    expect(copia.iglesia, 'Iglesia de Prueba');
  }, timeout: const Timeout(Duration(minutes: 3)));
  test('Un archivo ajeno o de una versión futura da un mensaje claro', () {
    Matcher dice(String s) =>
        throwsA(isA<FormatException>().having((e) => e.message, 'mensaje', contains(s)));
    expect(() => protegido([0xFF, 0xD8, 0xFF]), dice('no es un respaldo'));
    expect(() => protegido(utf8.encode('hola')), dice('no es un respaldo'));
    expect(() => protegido([0x89, ...ascii.encode('TSRB'), 9]), dice('más nueva'));
  });
  test('M09 cifrar, recuperar y rechazar clave incorrecta', () async {
    a.datos.iglesia = 'Nombre confidencial';
    final plano = await a.bytesRespaldo();
    expect(protegido(plano), isFalse);
    final bytes = await proteger(plano, 'clave de ejemplo');
    expect(protegido(bytes), isTrue);
    expect(latin1.decode(bytes), isNot(contains(a.datos.iglesia)));
    // Ni siquiera se abre como texto, y cambiar un solo byte lo invalida.
    expect(() => utf8.decode(bytes), throwsFormatException);
    expect(a.nombreRespaldo(), endsWith('.tsrb'));
    for (final i in [30, bytes.length - 1]) {
      final tocado = [...bytes]..[i] ^= 1;
      await expectLater(abrirProtegido(tocado, 'clave de ejemplo'), throwsA(anything));
    }
    await expectLater(abrirProtegido(bytes.sublist(0, 20), 'clave de ejemplo'), throwsA(anything));
    await expectLater(abrirProtegido(bytes, 'otra clave'), throwsA(anything));
    final copia = Almacen.leerRespaldo(await abrirProtegido(bytes, 'clave de ejemplo'));
    expect(copia.iglesia, a.datos.iglesia);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
