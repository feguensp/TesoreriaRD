import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/gestion.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/permisos.dart';
import 'package:tesoreria_rd/ui/comunes.dart';
import 'package:tesoreria_rd/ui/formularios.dart';

import 'ayuda.dart';

void main() {
  const canal = MethodChannel('plugins.flutter.io/path_provider');

  Future<void> abrirFormulario(WidgetTester t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(600, 2000);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  Navigator.push(c, MaterialPageRoute<void>(builder: (_) => const FormEgreso())),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    await t.enterText(campo('¿Cuánto se pagó?'), '100');
    await t.pump();
  }

  testWidgets('Dos toques seguidos en Guardar registran un solo egreso', (t) async {
    final dir = Directory.systemTemp.createTempSync('seg');
    addTearDown(() => dir.deleteSync(recursive: true));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (_) async => dir.path);
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    await t.runAsync(almacen.cargar);
    expect(almacen.errorCarga, isNull);
    await abrirFormulario(t);
    await t.tap(find.text('Guardar gasto'));
    await t.tap(find.text('Guardar gasto'));
    for (var i = 0; i < 10; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(almacen.libro.egresos.length, 1);
    expect(find.text('Abrir'), findsOneWidget);
  });

  test('Un respaldo con expedientes malformados se rechaza antes de activarlo', () {
    List<int> respaldo(String tipo, Ficha campos) {
      final d = Datos.inicial()..registrar(tipo, 'T', campos);
      return utf8.encode(jsonEncode({'app': 'tesoreria_acd', 'version': 4, 'datos': d.toJson()}));
    }

    for (final (tipo, campos) in <(String, Ficha)>[
      ('Serie', {'plan': 'x', 'pausa': true}),
      ('Actividad', {'clave': 'x:2027-01-01', 'vence': 'ayer'}),
      ('Presupuesto', {'depto': idGastosGenerales, 'monto': 'mil', 'acta': '1'}),
      ('Avisos', {'silencio': 'noche'}),
      ('Avisos', {'minutoResumen': 1440}),
      ('Cierre', {'periodo': '../2027', 'cerrado': true, 'informe': ''}),
    ]) {
      expect(() => Almacen.leerRespaldo(respaldo(tipo, campos)), throwsFormatException, reason: tipo);
    }
    expect(
      Almacen.leerRespaldo(
        respaldo('Presupuesto', {'depto': idGastosGenerales, 'monto': 100, 'acta': '1'}),
      ).registros.length,
      1,
    );
  });

  test('La sesión se cierra tras el tiempo elegido fuera de la app', () async {
    final dir = await Directory.systemTemp.createTemp('sesion');
    addTearDown(() => dir.delete(recursive: true));
    final a = Almacen(directorio: dir);
    await a.cargar();
    final t = DateTime(2027, 1, 2, 9);
    const hora = Duration(hours: 1);

    // Sin perfiles no hay clave que pedir.
    a.ocultar(t);
    expect(a.reanudar(hora, t.add(const Duration(hours: 1))), isFalse);
    expect(a.puede(Permiso.registrar), isTrue);

    await a.crearPerfil('Ana', 'Tesorería', '2468');
    a.ocultar(t);
    expect(a.reanudar(hora, t.add(const Duration(minutes: 59))), isFalse);
    expect(a.puede(Permiso.registrar), isTrue);
    a.ocultar(t);
    expect(a.reanudar(hora, t.add(const Duration(hours: 1))), isTrue);
    expect(a.puede(Permiso.registrar), isFalse);

    await a.entrar('Ana', '2468');
    a.ocultar(t);
    expect(a.reanudar(hora, t.subtract(const Duration(hours: 1))), isTrue, reason: 'reloj atrasado');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('El nombre de un archivo entregado no puede salir de su carpeta', () {
    expect(nombreSeguro('Conteo_../../tesoreria.json'), isNot(contains('/')));
    expect(nombreSeguro(r'..\..\x.pdf'), isNot(anyOf(contains(r'\'), startsWith('.'))));
    expect(nombreSeguro('Informe_2027_01.pdf'), 'Informe_2027_01.pdf');
  });
}
