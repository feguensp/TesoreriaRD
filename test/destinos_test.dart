import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/contabilidad.dart';
import 'package:tesoreria_rd/excel.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/pdf.dart';
import 'package:tesoreria_rd/ui/ajustes.dart';
import 'package:tesoreria_rd/ui/iglesia.dart';

import 'ayuda.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Libro l;
  late Concepto ofrenda;

  setUp(() {
    datosDePrueba();
    almacen.datos = Datos.inicial()..iglesia = 'Central';
    l = almacen.libro;
    ofrenda = l.conceptos.firstWhere((c) => c.id == 'ofrenda');
  });

  Ingreso ingreso(int monto, {String concepto = 'ofrenda', int mes = 1}) => Ingreso(
    id: nuevoId(),
    fecha: DateTime(l.anio, mes, 2),
    conceptoId: concepto,
    cuentaId: 'caja',
    monto: monto,
  );

  test('De 1 a 100 centavos, ninguna parte es negativa y la suma es exacta', () {
    for (final (radio, otros) in [
      (0.03, {'A': 0.07, 'B': 0.11}),
      (0.15, {'A': 0.15, 'B': 0.15, 'C': 0.15}), // Nada queda en la iglesia
    ]) {
      ofrenda
        ..radio = radio
        ..otros = otros;
      for (var n = 1; n <= 100; n++) {
        final r = Calculo(l).reparto(ingreso(n));
        expect(
          [r.campo, r.mundial, r.radio, r.local, ...r.otros.values],
          everyElement(greaterThanOrEqualTo(0)),
        );
        expect(r.externo + r.local, n);
      }
    }
  });

  test('Los destinos entran en la remesa, el cuadre, el respaldo, el Excel y el PDF', () async {
    ofrenda.otros = {'Colegio': 0.1, 'Hospital': 0.05};
    l.ingresos.add(ingreso(100000));
    final calc = Calculo(l)..fijarReglas();
    final r = calc.remesa(1);
    expect(r.otros, {'Colegio': 10000, 'Hospital': 5000});
    expect([r.total, r.pendienteAcumulado], [55000, 55000]);
    expect(calc.resumen(1).cuadrado, isTrue);

    final copia = Datos.fromJson(
      jsonDecode(jsonEncode(almacen.datos.toJson())) as Map<String, dynamic>,
    );
    expect(Calculo(copia.libro).remesa(1).otros, r.otros);
    // Quitar un destino no cambia lo ya registrado.
    ofrenda.otros = {};
    expect(calc.remesa(1).otros, r.otros);

    expect(exportarExcel(almacen.datos), isNotEmpty);
    expect(latin1.decode(await pdfRemesa(almacen.datos, 1)), startsWith('%PDF'));
  });

  test('Un libro anterior conserva la radio y el departamento de Construcción', () {
    final j = Datos.inicial().toJson();
    final libro = (j['libros'] as List).first as Map<String, dynamic>;
    (libro['departamentos'] as List).add(
      Departamento(id: idConstruccion, nombre: 'Construcción', porcentaje: 0.05).toJson(),
    );
    for (final c in libro['conceptos'] as List) {
      if (c['id'] == 'ofrenda') c['radio'] = 0.03;
      if (c['id'] == idProTemplo) c['depto'] = idConstruccion;
    }
    final viejo = Almacen.leerRespaldo(
      utf8.encode(jsonEncode({'app': 'tesoreria_acd', 'version': 6, 'datos': j})),
    ).libro;
    expect(viejo.conceptos.firstWhere((c) => c.id == 'ofrenda').radio, 0.03);
    expect(viejo.conceptos.firstWhere((c) => c.id == idProTemplo).deptoId, idConstruccion);
    expect(viejo.departamentos.last.porcentaje, 0.05);
  });

  test('Pro-templo sigue al fondo de Construcción mientras exista', () {
    final pro = l.conceptos.firstWhere((c) => c.id == idProTemplo);
    expect(pro.deptoId, idGastosGenerales);
    l.departamentos.add(Departamento(id: idConstruccion, nombre: 'Construcción'));
    l.enlazarConstruccion();
    expect(pro.deptoId, idConstruccion);
    l.departamentos.removeWhere((d) => d.id == idConstruccion);
    l.enlazarConstruccion();
    expect(pro.deptoId, idGastosGenerales);
  });

  testWidgets('Al cambiar de campo se propone el porcentaje de la radio, sin imponerlo', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 3000);
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: FormIglesia()));
    await t.pumpAndSettle();
    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Asociación Central Dominicana').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar cambios'));
    await t.pumpAndSettle();
    expect(find.text('Dejarlo igual'), findsOneWidget);
    expect(find.textContaining('3%'), findsWidgets);
  });

  testWidgets('Reglas del libro agrega y quita un destino', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 1600);
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: FormConfig(Tipo.conceptos, id: 'ofrenda')));
    await t.tap(find.text('Agregar otro destino'));
    await t.pumpAndSettle();
    await t.enterText(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField)),
      'Colegio',
    );
    await t.tap(find.text('Agregar'));
    await t.pumpAndSettle();
    expect(campo('% Colegio'), findsOneWidget);
    await t.tap(find.byTooltip('Quitar'));
    await t.pumpAndSettle();
    expect(campo('% Colegio'), findsNothing);
  });
}
