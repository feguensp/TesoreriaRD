import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/contabilidad.dart';
import 'package:tesoreria_acd/extracto_banco.dart';
import 'package:tesoreria_acd/modelos.dart';

void main() {
  Extraccion leer(String csv) {
    final filas = leerCsv(utf8.encode(csv));
    return extraer(filas, Formato.detectar(filas));
  }

  test('Lee débito y crédito, comillas, títulos previos y totales', () {
    final e = leer(
      'Banco de ejemplo\nCuenta,123\n'
      'Fecha,Descripción,Referencia,Débito,Crédito,Balance\n'
      '05/01/2027,"Depósito, ventanilla",991,,"1,500.00","9,000.00"\n'
      '06/01/2027,"Pago ""luz""",992,250.50,,"8,749.50"\n'
      'Total,,,250.50,"1,500.00",\n',
    );
    expect(e.lineas.map((l) => l.monto), [150000, -25050]);
    expect(e.lineas.first.descripcion, 'Depósito, ventanilla');
    expect(e.lineas.last.descripcion, 'Pago "luz"');
    expect(e.lineas.first.fecha, DateTime(2027, 1, 5));
    expect(e.ilegibles.length, 1);
  });

  test('Lee punto y coma, Latin-1, monto con signo y fecha mes/día', () {
    final filas = leerCsv(latin1.encode('Fecha;Descripción;Monto\n01/25/2027;Café;-100.00\n02/03/2027;X;(50.00)\n'));
    final e = extraer(filas, Formato.detectar(filas));
    expect(e.lineas.map((l) => l.monto), [-10000, -5000]);
    expect(e.lineas.map((l) => l.fecha), [DateTime(2027, 1, 25), DateTime(2027, 2, 3)]);
    expect(e.lineas.first.descripcion, 'Café');
  });

  test('Rechaza Excel y PDF; sin títulos pide las columnas', () {
    expect(() => leerCsv([0x50, 0x4B, 3, 4]), throwsFormatException);
    expect(() => leerCsv(utf8.encode('%PDF-1.7')), throwsFormatException);
    expect(Formato.detectar(leerCsv(utf8.encode('05/01/2027,a,10.00\n'))).completo, isFalse);
  });

  group('Coincidencias', () {
    late Libro l;
    setUp(() => l = Datos.inicial().libro);
    void egreso(String id, int dia, int monto, [String comprobante = '']) => l.egresos.add(
      Egreso(
        id: id,
        fecha: DateTime(l.anio, 1, dia),
        cuentaId: 'popular',
        categoriaId: l.categorias.firstWhere((c) => c.id != idRemesa).id,
        monto: monto,
        comprobante: comprobante,
      ),
    );
    LineaBanco banco(int fila, int dia, int monto, [String ref = '']) =>
        LineaBanco(fila, DateTime(l.anio, 1, dia), monto, '', ref);
    Propuesta con(List<LineaBanco> lineas) => proponer(Calculo(l), 'popular', lineas);

    test('Un sobre de varias líneas es un solo depósito, y reimportar no lo repite', () {
      for (final (id, monto) in [('a', 1000), ('b', 500)]) {
        l.ingresos.add(
          Ingreso(
            id: id,
            sobreId: 's',
            fecha: DateTime(l.anio, 1, 2),
            conceptoId: idDiezmo,
            cuentaId: 'popular',
            monto: monto,
          ),
        );
      }
      final lineas = [banco(1, 4, 1500), banco(2, 5, -99)];
      final p = con(lineas);
      expect(p.coincidencias.single.segura, isTrue);
      expect(p.sinRegistro.single.monto, -99);
      conciliar(Calculo(l), 'popular', p.coincidencias);
      expect(l.ingresos.map((i) => i.fechaBanco), everyElement(DateTime(l.anio, 1, 4)));
      final otra = con(lineas);
      expect(otra.coincidencias, isEmpty);
      expect(otra.yaConciliadas, 1);
      expect(() => conciliar(Calculo(l), 'popular', p.coincidencias), throwsStateError);
    });

    test('Dos pagos iguales quedan por revisar salvo que coincida la referencia', () {
      egreso('a', 2, 700, 'CK 4501');
      egreso('b', 3, 700, 'CK 4502');
      final t = -Calculo(l).total(l.egresos.first);
      var p = con([banco(1, 5, t), banco(2, 5, t)]);
      expect(p.coincidencias.map((c) => c.segura), [false, false]);
      p = con([banco(1, 5, t, '0004502')]);
      expect(p.coincidencias.single.segura, isTrue);
      expect(p.coincidencias.single.partidas.single.id, contains('b'));
    });

    test('Una fecha lejana no se preselecciona y otro año se ignora', () {
      egreso('a', 2, 700);
      final t = -Calculo(l).total(l.egresos.first);
      expect(con([banco(1, 30, t)]).coincidencias.single.segura, isFalse);
      final viejo = con([LineaBanco(1, DateTime(l.anio - 1, 12, 31), t, '', '')]);
      expect(viejo.otroAnio, 1);
      expect(viejo.coincidencias, isEmpty);
    });
  });
}
