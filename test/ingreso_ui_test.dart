import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/aportantes.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/ui/formularios.dart';

void main() {
  testWidgets('El sobre sugiere aportantes, avisa del recibo repetido y amplía el directorio', (
    t,
  ) async {
    const canal = MethodChannel('plugins.flutter.io/path_provider');
    final dir = Directory.systemTemp.createTempSync('ingreso');
    addTearDown(() => dir.deleteSync(recursive: true));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (_) async => dir.path);
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    await t.runAsync(almacen.cargar);
    almacen.datos.guardarAportante('T', const Aportante('A001', 'Ana Ruiz'), nuevo: true);
    almacen.libro.ingresos.add(
      Ingreso(
        id: 'previo',
        sobreId: 'previo',
        recibo: '0001',
        fecha: DateTime(almacen.libro.anio, 1, 2),
        conceptoId: idDiezmo,
        cuentaId: 'caja',
        monto: 100,
      ),
    );
    await t.binding.setSurfaceSize(const Size(600, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));

    Future<void> abrir() async {
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () =>
                  Navigator.push(c, MaterialPageRoute<void>(builder: (_) => const FormIngreso())),
              child: const Text('Abrir'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Abrir'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Monto').first, '100');
      await t.pump();
    }

    Future<void> esperarGuardado() async {
      for (var i = 0; i < 100 && find.text('Guardado').evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump();
      }
      await t.pumpAndSettle();
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(find.text('Abrir'), findsOneWidget);
    }

    Finder campo(String etiqueta) => find.ancestor(
      of: find.text(etiqueta),
      matching: find.byType(TextField),
    );

    await abrir();
    await t.enterText(campo('Aportante'), 'ana');
    await t.pumpAndSettle();
    await t.tap(find.text('A001'));
    await t.pumpAndSettle();
    final codigo = campo('Código del aportante (para su estado)');
    expect(t.widget<TextField>(codigo).controller!.text, 'A001');
    expect(find.text('Agregar al directorio'), findsNothing);
    await t.enterText(find.widgetWithText(TextField, '0002'), '1');
    await t.tap(find.text('Guardar sobre'));
    await t.pumpAndSettle();
    expect(find.text('Recibo repetido'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(almacen.libro.ingresos.length, 1);
    await t.tap(find.text('Guardar sobre'));
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar de todos modos'));
    await esperarGuardado();
    expect(almacen.libro.ingresos.last.personaId, 'A001');

    await abrir();
    await t.enterText(campo('Aportante'), 'Ana Ruiz');
    await t.pumpAndSettle();
    await t.enterText(campo('Aportante'), 'Luis Mota');
    await t.pumpAndSettle();
    expect(t.widget<TextField>(codigo).controller!.text, isEmpty);
    expect(find.textContaining('A002'), findsOneWidget);
    await t.tap(find.text('Guardar sobre'));
    await esperarGuardado();
    expect(almacen.datos.aportante('A002')!.nombre, 'Luis Mota');
    expect(almacen.libro.ingresos.last.personaId, 'A002');
  });
}
