import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/contabilidad.dart';
import 'package:tesoreria_rd/excel.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/pdf.dart';

/// Carga los movimientos de ejemplo del libro de Excel (enero a marzo de 2027).
Datos ejemplo() {
  final j = jsonDecode(File('test/datos/demo.json').readAsStringSync()) as Map<String, dynamic>;
  final datos = Datos.inicial();
  final l = datos.libro;
  // El libro de Excel es de la Asociación Central Dominicana, con las reglas de la versión 1.0.0.
  l.departamentos.add(Departamento(id: idConstruccion, nombre: 'Construcción', porcentaje: 0.05));
  l.enlazarConstruccion();
  l.conceptos.firstWhere((c) => c.id == 'ofrenda').radio = 0.03;
  l.conceptos.firstWhere((c) => c.id == 'social').deptoId = 'diacono';
  l.conceptos.firstWhere((c) => c.id == 'inversion').deptoId = '';
  l.pendienteAnterior = j['pendienteAnterior'] as int;
  l.cuentas.add(Cuenta(id: 'reservas', nombre: 'Banreservas', tipo: 'Banco'));
  final cuentas = j['cuentas'] as Map<String, dynamic>;
  for (final c in l.cuentas) {
    c.inicial = (cuentas[c.id] as int?) ?? 0;
  }
  final deptos = j['departamentos'] as Map<String, dynamic>;
  for (final d in l.departamentos) {
    d.inicial = (deptos[d.id] as int?) ?? 0;
  }
  Map<String, dynamic> m(Object? e) => Map<String, dynamic>.from(e as Map);
  l.ingresos = (j['ingresos'] as List).map((e) => Ingreso.fromJson(m(e))).toList();
  l.egresos = (j['egresos'] as List).map((e) => Egreso.fromJson(m(e))).toList();
  l.trasladosDepto =
      (j['trasladosDepto'] as List).map((e) => TrasladoDepto.fromJson(m(e))).toList();
  l.trasladosCuenta =
      (j['trasladosCuenta'] as List).map((e) => TrasladoCuenta.fromJson(m(e))).toList();
  return datos;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('los totales coinciden con el libro de Excel', () {
    final r = Calculo(ejemplo().libro).resumen(3);
    expect(r.ingresos, 40000000);
    expect(r.diezmos, 28140000);
    expect(r.gastosIglesia, 5024700);
    expect(r.remesado, 18000000);
    expect(r.dinero, 42775300);
    expect(r.pendiente, 18577300);
    expect(r.fondos, 24198000);
    expect(r.cuadrado, isTrue);
  });

  test('cuadra en todos los meses', () {
    final calc = Calculo(ejemplo().libro);
    for (var m = 1; m <= 12; m++) {
      expect(calc.resumen(m).cuadrado, isTrue, reason: 'mes $m');
    }
  });

  test('impuesto solo en cheque o transferencia desde banco', () {
    final calc = Calculo(Datos.inicial().libro);
    expect(calc.impuestoDe('popular', 'Transferencia', 6000000, false), 12000);
    expect(calc.impuestoDe('popular', 'Cheque', 380000, false), 760);
    expect(calc.impuestoDe('popular', 'Transferencia', 6000000, true), 0);
    expect(calc.impuestoDe('caja', 'Transferencia', 6000000, false), 0);
    expect(calc.impuestoDe('popular', 'Efectivo', 6000000, false), 0);
  });

  test('conciliación de marzo en Banreservas', () {
    final datos = ejemplo();
    datos.libro.extractos.add(Extracto(cuentaId: 'reservas', mes: 3, saldo: 41617300));
    final c = Calculo(datos.libro).conciliacion('reservas', 3);
    expect(c.pagos, 6012000);
    expect(c.libros, 35605300);
    expect(c.estado, 'CONCILIADO');
  });

  test('el año siguiente arranca cuadrado y con las partidas en tránsito', () {
    final calc = Calculo(ejemplo().libro);
    final nuevo = calc.libroSiguiente();
    expect(nuevo.anio, 2028);
    final r = Calculo(nuevo).resumen(1);
    expect(r.cuadrado, isTrue);
    expect(r.dinero, 42775300);
    expect(nuevo.transito.length, 1);
  });

  test('una fecha de banco marcada no pasa a otra partida al actualizar saldos', () {
    final datos = ejemplo();
    final anterior = datos.libro;
    Egreso cheque(String id, int dia) => Egreso(
        id: id, fecha: DateTime(2027, 12, dia), categoriaId: 'cat0',
        cuentaId: 'reservas', metodo: 'Cheque', monto: 100000);
    anterior.egresos.add(cheque('x2', 20));
    final nuevo = Calculo(anterior).libroSiguiente();
    nuevo.transito.firstWhere((t) => t.id == 'egr-x2').fechaBanco = DateTime(2028, 1, 10);

    // Aparece un cheque anterior, que cambia las posiciones.
    anterior.egresos.add(cheque('x1', 5));
    Calculo(anterior).trasladarSaldos(nuevo);

    final porId = {for (final t in nuevo.transito) t.id: t.fechaBanco};
    expect(porId['egr-x2'], DateTime(2028, 1, 10));
    expect(porId['egr-x1'], isNull);
  });

  test('conserva una fecha de banco del año siguiente anotada antes de abrirlo', () {
    final datos = ejemplo();
    datos.libro.egresos.add(Egreso(
        id: 'x3', fecha: DateTime(2027, 12, 30), categoriaId: 'cat0', cuentaId: 'reservas',
        metodo: 'Cheque', monto: 100000, fechaBanco: DateTime(2028, 1, 4)));
    final nuevo = Calculo(datos.libro).libroSiguiente();
    expect(nuevo.transito.firstWhere((t) => t.id == 'egr-x3').fechaBanco, DateTime(2028, 1, 4));
  });

  test('guardar y volver a leer conserva los datos', () {
    final datos = ejemplo();
    final copia = Datos.fromJson(
        jsonDecode(jsonEncode(datos.toJson())) as Map<String, dynamic>);
    expect(copia.libro.ingresos.length, datos.libro.ingresos.length);
    expect(Calculo(copia.libro).resumen(3).fondos, 24198000);
  });

  test('genera el archivo de Excel', () {
    final Uint8List bytes = exportarExcel(ejemplo());
    expect(bytes.length, greaterThan(1000));
    expect(bytes.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04]);
  });

  test('genera los informes en PDF', () async {
    final datos = ejemplo();
    for (final bytes in [
      await pdfInformeMensual(datos, 3),
      await pdfRemesa(datos, 3),
      await pdfMovimientos(datos, 3),
      await pdfDepartamentos(datos, 3),
      await pdfResumenAnual(datos),
      await pdfConciliacion(datos, 'reservas', 3),
      await pdfRecibo(datos, datos.libro.ingresos.take(2).toList()),
    ]) {
      expect(bytes.length, greaterThan(500));
    }
  });
}
