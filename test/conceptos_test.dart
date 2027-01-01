import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/gestion.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/ajustes.dart';
import 'package:tesoreria_rd/ui/formularios.dart';
import 'package:tesoreria_rd/ui/iconos.dart';

void main() {
  testWidgets('Los conceptos secundarios se reordenan y el sobre sigue ese orden', (t) async {
    const canal = MethodChannel('plugins.flutter.io/path_provider');
    final dir = Directory.systemTemp.createTempSync('orden');
    addTearDown(() => dir.deleteSync(recursive: true));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (_) async => dir.path);
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    await t.runAsync(almacen.cargar);
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 1800);
    addTearDown(t.view.reset);
    Future<void> ver(Widget w) async {
      await t.pumpWidget(
        MaterialApp(key: UniqueKey(), theme: temaTesoreria(Brightness.light), home: w),
      );
      await t.pumpAndSettle();
    }

    List<String> orden() => [for (final c in almacen.libro.conceptos) c.id];
    final total = orden().length;
    await ver(const ListaConfig(Tipo.conceptos));
    final asas = find.byWidgetPredicate((w) => w is Icono && w.dibujo == Iconos.ordenar);
    expect(asas, findsNWidgets(total - conceptosFijos.length));
    expect(orden().take(4), [idDiezmo, 'ofrenda', 'gratitud', 'inversion']);

    // Fondo de Inversión sube al primer lugar.
    final gesto = await t.startGesture(t.getCenter(asas.at(1)));
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await gesto.moveBy(const Offset(0, -9));
      await t.pump(const Duration(milliseconds: 50));
    }
    await gesto.up();
    await t.pumpAndSettle();
    // Da tiempo real a escribir el archivo.
    for (var i = 0; i < 20; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    double y(String s) => t.getTopLeft(find.text(s)).dy;
    expect(y('Fondo de Inversión'), lessThan(y('Ofrenda de gratitud')));

    // Se conserva al volver a abrir la app.
    final guardado = Almacen.leerRespaldo(File('${dir.path}/tesoreria.json').readAsBytesSync());
    expect([for (final c in guardado.libro.conceptos) c.id], orden());
    expect(orden().take(4), [idDiezmo, 'ofrenda', 'inversion', 'gratitud']);
    expect(orden().toSet().length, total);

    await ver(const FormIngreso());
    await t.tap(find.text('Otro concepto o departamento'));
    await t.pumpAndSettle();
    expect(find.text('Fondo de Inversión'), findsOneWidget);
    expect(find.text('Ofrenda de gratitud'), findsNothing);
  });

  test('Con un mes cerrado se cambia el orden de los conceptos, pero no su reparto', () {
    final antes = Datos.inicial()
      ..registrar('Cierre', 'T', {'periodo': '', 'cerrado': true, 'informe': ''});
    antes.registros.last['periodo'] = periodoId(antes.activo, 1);
    Datos copia() => Datos.fromJson(antes.toJson());
    expect(antes.cerrado(periodoId(antes.activo, 1)), isTrue);

    final orden = copia();
    orden.libro.conceptos = orden.libro.conceptos.reversed.toList();
    verificarCambios(antes, orden, 'T', '');

    final reparto = copia();
    reparto.libro.conceptos.firstWhere((c) => c.id == 'ofrenda').campo = 0.5;
    expect(() => verificarCambios(antes, reparto, 'T', ''), throwsStateError);
  });
}
