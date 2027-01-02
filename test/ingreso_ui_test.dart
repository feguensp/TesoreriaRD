import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/aportantes.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/ui/formularios.dart';

import 'ayuda.dart';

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
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(600, 2400);
    addTearDown(t.view.reset);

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
      await t.enterText(campo('Diezmo'), '100');
      await t.pump();
    }

    Future<void> esperarGuardado() async {
      for (var i = 0; i < 100 && t.widget<TextField>(campo('Diezmo')).controller!.text.isNotEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump();
      }
      await t.pumpAndSettle();
      // Sin diálogos: queda listo el siguiente sobre, y salir no pregunta nada.
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Compartir recibo'), findsOneWidget);
      expect(t.widget<TextField>(campo('Diezmo')).controller!.text, isEmpty);
      expect(t.widget<TextField>(campo('¿De quién es?')).controller!.text, isEmpty);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Abrir'), findsOneWidget);
    }

    await abrir();
    await t.enterText(campo('¿De quién es?'), 'ana');
    await t.pumpAndSettle();
    await t.tap(find.text('A001'));
    await t.pumpAndSettle();
    await t.tap(find.text('Recibo S-0002'));
    await t.pumpAndSettle();
    final codigo = campo('Código del aportante');
    expect(t.widget<TextField>(codigo).controller!.text, 'A001');
    expect(find.text('Agregar al directorio'), findsNothing);
    await t.enterText(campo('Recibo o sobre No.'), '1');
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
    await t.enterText(campo('¿De quién es?'), 'Ana Ruiz');
    await t.pumpAndSettle();
    await t.enterText(campo('¿De quién es?'), 'Luis Mota');
    await t.pumpAndSettle();
    await t.tap(find.text('Recibo S-0002'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(codigo).controller!.text, isEmpty);
    expect(find.textContaining('A002'), findsOneWidget);
    await t.tap(find.text('Guardar sobre'));
    await esperarGuardado();
    expect(almacen.datos.aportante('A002')!.nombre, 'Luis Mota');
    expect(almacen.libro.ingresos.last.personaId, 'A002');
  });
}
