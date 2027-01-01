import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/agenda.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/aportantes.dart';
import 'package:tesoreria_acd/modelos.dart';

void main() {
  late Datos d;
  setUp(() => d = Datos.inicial());
  Ingreso linea(String id, String recibo, {String concepto = idDiezmo, String depto = ''}) => Ingreso(
    id: id,
    fecha: DateTime(d.activo, 1, 2),
    sobreId: 'sobre-$id',
    recibo: recibo,
    conceptoId: concepto,
    deptoId: depto,
    cuentaId: 'caja',
    monto: 100,
  );

  test('El directorio reúne los códigos ya usados y los guardados', () {
    d.libro.ingresos.add(
      linea('1', '1')
        ..personaId = 'A007'
        ..aportante = 'José Peña',
    );
    expect(d.aportante('a007')!.nombre, 'José Peña');
    expect(d.siguienteCodigo(), 'A008');
    d.guardarAportante('T', const Aportante('A008', 'Ana Ruiz'), nuevo: true);
    expect(
      () => d.guardarAportante('T', const Aportante('a008', 'Otra'), nuevo: true),
      throwsStateError,
    );
    expect(buscarAportantes(d.aportantes, 'pena jose').single.codigo, 'A007');
    expect(buscarAportantes(d.aportantes, 'a00').length, 2);
    final copia = Almacen.leerRespaldo(
      utf8.encode(jsonEncode({'app': 'tesoreria_acd', 'version': 5, 'datos': d.toJson()})),
    );
    expect(copia.aportantes.length, 2);
  });

  test('Renombrar conserva el estado individual, un código compartido se rechaza', () {
    Ingreso de(String nombre) => linea(nombre, '1')
      ..personaId = 'A001'
      ..aportante = nombre;
    d.guardarAportante('T', const Aportante('A001', 'Ana Ruis'), nuevo: true);
    d.guardarAportante('T', const Aportante('A001', 'Ana Ruiz'));
    expect(d.nombreDeEstado('A001', [de('Ana Ruis'), de('Ana Ruiz')]), 'Ana Ruiz');
    expect(() => d.nombreDeEstado('A001', [de('Ana Ruiz'), de('Luis')]), throwsStateError);
    expect(() => d.nombreDeEstado('A001', []), throwsStateError);
  });

  test('Se sugieren los nombres ya escritos, con código o sin él, una sola vez', () {
    Ingreso de(String id, String nombre, [String codigo = '']) => linea(id, id)
      ..aportante = nombre
      ..personaId = codigo;
    d.libro.ingresos.addAll([
      de('1', 'María Gómez'),
      de('2', ' maría  gómez '),
      de('3', 'Ana Ruiz', 'A001'),
      de('4', 'Ana Ruiz'),
      de('5', 'Anónimo'),
      de('6', ''),
      de('7', 'Luis Mota', 'A002'),
      de('8', 'Luis Mota'),
    ]);
    d.guardarAportante('T', const Aportante('A002', 'Luis Mota', activo: false));
    expect(d.nombresAportantes.map((a) => a.codigo), ['A001', '']);
    expect(buscarAportantes(d.nombresAportantes, 'gomez').length, 1);

    for (final (id, nombre) in [('a', 'Edesur'), ('b', 'EDESUR'), ('c', ''), ('d', 'CAASD')]) {
      d.libro.egresos.add(
        Egreso(
          id: id,
          fecha: DateTime(d.activo, 1, 3),
          cuentaId: 'caja',
          categoriaId: d.libro.categorias.first.id,
          beneficiario: nombre,
          monto: 1,
        ),
      );
    }
    expect(d.nombresBeneficiarios.map((a) => a.nombre), ['CAASD', 'EDESUR']);
  });

  test('Recibos repetidos y ofrendas designadas sin destino', () {
    final l = d.libro;
    l.ingresos.addAll([linea('1', '0001'), linea('2', '2', concepto: idDesignada)]);
    expect(l.recibosRepetidos('1').single.id, '1');
    expect(l.recibosRepetidos('1', {'1'}), isEmpty);
    expect(l.recibosRepetidos(''), isEmpty);
    expect(l.designadaSinDestino(idDesignada, ''), isTrue);
    expect(l.designadaSinDestino(idDesignada, idGastosGenerales), isFalse);
    expect(l.designadaSinDestino(idDiezmo, ''), isFalse);

    l.ingresos.add(linea('3', '1'));
    final alertas = d.pendientesAutomaticos(DateTime(d.activo, 1, 31), 1);
    expect(alertas.where((a) => a.startsWith('Recibo repetido · 1 en 2')).length, 1);
    expect(alertas.where((a) => a.startsWith('Ofrenda designada sin departamento')).length, 1);
  });
}
