import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/main.dart';
import 'package:tesoreria_rd/tema.dart';

void main() {
  testWidgets('Al volver tras una ausencia larga se cierran las pantallas abiertas', (t) async {
    const canal = MethodChannel('plugins.flutter.io/path_provider');
    final dir = Directory.systemTemp.createTempSync('sesion');
    addTearDown(() => dir.deleteSync(recursive: true));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (_) async => dir.path);
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    await t.runAsync(() async {
      await almacen.cargar();
      await almacen.empezar((_) {});
      await almacen.crearPerfil('Ana', 'Tesorería', 'clave-de-prueba-1');
    });
    await t.pumpWidget(TesoreriaApp(tema: PreferenciaTema()));
    await t.pumpAndSettle();
    await t.tap(find.text('Libro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cuentas'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Conciliar'), 200, scrollable: find.byType(Scrollable).last);
    await t.pumpAndSettle();
    await t.tap(find.text('Conciliar'));
    await t.pumpAndSettle();
    expect(find.text('Anotar saldo del estado de cuenta'), findsOneWidget);

    Future<void> ausentarse(Duration tiempo) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      almacen.ocultar(DateTime.now().subtract(tiempo));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
    }

    await ausentarse(const Duration(minutes: 59));
    expect(find.text('Anotar saldo del estado de cuenta'), findsOneWidget);
    await ausentarse(const Duration(minutes: 61));
    expect(find.text('Anotar saldo del estado de cuenta'), findsNothing);
    expect(find.text('¿Quién va a entrar?'), findsOneWidget);
  });
}
