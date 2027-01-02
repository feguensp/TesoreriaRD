import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/animaciones.dart';
import 'package:tesoreria_rd/main.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/configuracion.dart';
import 'package:tesoreria_rd/ui/libro.dart';
import 'package:tesoreria_rd/ui/navegacion.dart';

import 'ayuda.dart';

/// El enlace de las pruebas con la misma pieza que usa la app.
class _Enlace extends AutomatedTestWidgetsFlutterBinding with AnimacionesOpcionales {}

void main() {
  _Enlace();
  setUp(() {
    animaciones = true;
    navegacion.ir(Navegacion.inicio, VistaLibro.movimientos);
    datosDePrueba();
  });
  tearDown(() => animaciones = true);

  /// Opacidad del contenido justo por encima de [dentro].
  double opacidad(WidgetTester t, Type dentro) => t
      .widget<FadeTransition>(
        find
            .descendant(
              of: find.ancestor(of: find.byType(dentro), matching: find.byType(Aparecer)).first,
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;

  testWidgets('Cambiar de página aparece poco a poco y deja una sola página', (t) async {
    await t.pumpWidget(TesoreriaApp(tema: TemaEnMemoria()));
    await t.pumpAndSettle();
    await t.tap(find.text('Libro'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 40));
    expect(opacidad(t, PantallaLibro), inExclusiveRange(0, 1));
    expect(find.byType(PantallaLibro), findsOneWidget);
    await t.pumpAndSettle();
    expect(opacidad(t, PantallaLibro), 1);
  });

  testWidgets('Sin animaciones, la página y las pantallas nuevas están al momento', (t) async {
    animaciones = false;
    await t.pumpWidget(TesoreriaApp(tema: TemaEnMemoria()));
    await t.pumpAndSettle();
    await t.tap(find.text('Libro'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(opacidad(t, PantallaLibro), 1);

    final contexto = t.element(find.byType(PantallaLibro));
    abrir(contexto, const PantallaConfiguracion());
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    await t.pump();
    final ruta = ModalRoute.of(t.element(find.byType(PantallaConfiguracion)))!;
    expect(ruta.animation!.isCompleted, isTrue);
  });

  testWidgets('La opción de Aplicación se aplica al instante', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 4000);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      TemaActual(
        preferencia: TemaEnMemoria(),
        child: MaterialApp(
          theme: temaTesoreria(Brightness.light),
          home: const PantallaConfiguracion(),
        ),
      ),
    );
    expect(find.text('Activadas'), findsOneWidget);
    await t.tap(find.text('Animaciones'));
    await t.pumpAndSettle();
    final opcion = find.widgetWithText(SwitchListTile, 'Animaciones suaves');
    await t.tap(opcion);
    await t.pumpAndSettle();
    expect(animaciones, isFalse);
    expect(t.widget<SwitchListTile>(opcion).value, isFalse);
    expect(find.text('Desactivadas'), findsOneWidget);
    await t.tap(opcion);
    await t.pumpAndSettle();
    expect(animaciones, isTrue);
  });

  test('La elección se conserva; de fábrica están activas', () async {
    final dir = await Directory.systemTemp.createTemp('animaciones-acd');
    addTearDown(() => dir.delete(recursive: true));
    await PreferenciaTema(directorio: dir).cargar();
    expect(animaciones, isTrue);
    await PreferenciaTema(directorio: dir).elegirAnimaciones(false);
    animaciones = true;
    await PreferenciaTema(directorio: dir).cargar();
    expect(animaciones, isFalse);
  });

  testWidgets('Los colores de la marca pasan de un tema a otro sin saltos', (t) async {
    final a = temaTesoreria(Brightness.light).extension<Marca>()!;
    final b = temaTesoreria(Brightness.dark).extension<Marca>()!;
    final medio = a.lerp(b, 0.25);
    expect(medio.linea, isNot(a.linea));
    expect(medio.linea, isNot(b.linea));
    expect(a.lerp(b, 1).linea, b.linea);
  });

  tearDownAll(() => almacen.listo = false);
}
