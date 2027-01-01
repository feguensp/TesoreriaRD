import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/extracto_banco.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/ui/aportantes.dart';
import 'package:tesoreria_acd/ui/importar_banco.dart';

void main() {
  testWidgets('Importar propone, y solo concilia al confirmar', (t) async {
    const canal = MethodChannel('plugins.flutter.io/path_provider');
    final dir = Directory.systemTemp.createTempSync('importar');
    addTearDown(() => dir.deleteSync(recursive: true));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (_) async => dir.path);
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    await t.runAsync(almacen.cargar);
    final anio = almacen.libro.anio;
    almacen.libro.ingresos.add(
      Ingreso(
        id: 'a',
        sobreId: 'a',
        fecha: DateTime(anio, 1, 2),
        conceptoId: idDiezmo,
        cuentaId: 'popular',
        monto: 150000,
      ),
    );
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 900);
    addTearDown(t.view.reset);
    final filas = leerCsv(
      utf8.encode(
        'Fecha,Descripción,Débito,Crédito\n'
        '04/01/$anio,Depósito,,"1,500.00"\n05/01/$anio,Comisión,50.00,\n',
      ),
    );
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.push(
              c,
              MaterialPageRoute<void>(builder: (_) => PantallaImportarBanco('popular', filas)),
            ),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('Coincidencias claras (1)'), findsOneWidget);
    expect(find.text('Comisión'), findsOneWidget);
    expect(almacen.libro.ingresos.single.fechaBanco, isNull);
    await t.tap(find.text('Columnas del archivo'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.tap(find.text('Conciliar 1 seleccionados'));
    for (var i = 0; i < 100 && find.text('Abrir').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.text('Abrir'), findsOneWidget);
    expect(almacen.libro.ingresos.single.fechaBanco, DateTime(anio, 1, 4));

    await t.pumpWidget(const MaterialApp(home: PantallaAportantes()));
    await t.pumpAndSettle();
    expect(find.textContaining('Aún no hay aportantes'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
