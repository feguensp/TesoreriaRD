import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/idioma.dart';
import 'package:tesoreria_rd/main.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/adaptable.dart';
import 'package:tesoreria_rd/ui/comunes.dart';
import 'package:tesoreria_rd/ui/configuracion.dart';
import 'package:tesoreria_rd/ui/movimientos.dart';
import 'package:tesoreria_rd/ui/navegacion.dart';
import 'package:tesoreria_rd/ui/registrar.dart';

import 'ayuda.dart';

void main() {
  setUp(() {
    navegacion.ir(Navegacion.inicio, VistaLibro.movimientos);
    datosDePrueba();
  });
  tearDown(() => idioma = Idioma.es);

  void pantalla(WidgetTester t, Size tamano) {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = tamano;
    addTearDown(t.view.reset);
  }

  Future<TemaEnMemoria> abrirApp(WidgetTester t, Size tamano) async {
    pantalla(t, tamano);
    final tema = TemaEnMemoria();
    await t.pumpWidget(TesoreriaApp(tema: tema));
    await t.pumpAndSettle();
    return tema;
  }

  for (final (nombre, tamano) in const [
    ('12 pulgadas acostada', Size(1366, 1024)),
    ('10 pulgadas acostada', Size(1280, 800)),
    ('10 pulgadas de pie', Size(800, 1280)),
    ('7 pulgadas de pie', Size(600, 960)),
    ('teléfono acostado', Size(800, 360)),
    ('ancho mínimo', Size(anchoMinimo, 640)),
  ])
    for (final i in Idioma.values)
      testWidgets('Todo cabe: $nombre, ${i.nombre}', (t) async {
        idioma = i;
        pantalla(t, tamano);
        final fallas = <String, String>{};
        for (final e in pantallasDePrueba().entries) {
          await t.pumpWidget(const SizedBox());
          await t.pumpWidget(
            TemaActual(
              preferencia: TemaEnMemoria(),
              child: MaterialApp(theme: temaTesoreria(Brightness.light), home: e.value),
            ),
          );
          await t.pumpAndSettle();
          final error = t.takeException();
          if (error != null) fallas[e.key] = '$error'.split('\n').first;
        }
        expect(fallas, isEmpty);
      });

  testWidgets('La barra va al costado en la tablet y abajo en el teléfono', (t) async {
    await abrirApp(t, const Size(1280, 800));
    Rect barra() => t.getRect(find.byType(BarraPrincipal));
    expect(barra().height, 800);
    expect(barra().left, 0);
    // «Por hacer» y «Agenda» quedan una al lado de la otra.
    expect(t.getTopLeft(find.text('Por hacer')).dy, t.getTopLeft(find.text('Agenda')).dy);
    await t.tap(find.text('Informes'));
    await t.pumpAndSettle();
    expect(navegacion.pagina, Navegacion.informes);
    bool activa(String texto) => t
        .widget<Semantics>(
          find
              .ancestor(
                of: find.descendant(of: find.byType(BarraPrincipal), matching: find.text(texto)),
                matching: find.byWidgetPredicate(
                  (w) => w is Semantics && w.properties.selected != null,
                ),
              )
              .first,
        )
        .properties
        .selected!;
    expect(activa('Informes'), isTrue);
    expect(activa('Inicio'), isFalse);
    t.view.physicalSize = const Size(360, 760);
    await t.pumpAndSettle();
    expect(barra().width, 360);
    expect(barra().bottom, 760);
    expect(t.takeException(), isNull);
  });

  testWidgets('Girar la pantalla no borra lo escrito', (t) async {
    await abrirApp(t, const Size(560, 1000));
    navegacion.ir(Navegacion.libro);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Ana');
    t.view.physicalSize = const Size(1000, 560);
    await t.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Ana'), findsOneWidget);
    expect(t.getSize(find.byType(VistaMovimientos)).width, 1000 - 89);
  });

  testWidgets('El tamaño agranda todo, sin cerrar la pantalla, y se puede volver', (t) async {
    final tema = await abrirApp(t, const Size(800, 1280));
    abrir(t.element(find.text('Por hacer')), const PantallaConfiguracion());
    await t.pumpAndSettle();
    await t.tap(find.text('Tamaño'));
    await t.pumpAndSettle();
    double alto() => t.getRect(find.byTooltip('Aumentar')).height;
    final antes = alto();
    for (var n = 0; n < 2; n++) {
      await t.ensureVisible(find.byTooltip('Aumentar'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Aumentar'));
      await t.pumpAndSettle();
    }
    expect(tema.escala, 120);
    expect(alto(), closeTo(antes * 1.2, 0.01));
    // En la fila y en el panel.
    expect(find.text('120%'), findsNWidgets(2));
    await t.ensureVisible(find.text('Volver al tamaño normal'));
    await t.pumpAndSettle();
    await t.tap(find.text('Volver al tamaño normal'));
    await t.pumpAndSettle();
    expect(tema.escala, 100);
    expect(alto(), closeTo(antes, 0.01));
  });

  testWidgets('El teléfono limita el tamaño para que nada se corte', (t) async {
    final tema = await abrirApp(t, const Size(360, 760));
    await tema.elegirEscala(160);
    await t.pumpAndSettle();
    final ancho = MediaQuery.sizeOf(t.element(find.byType(BarraPrincipal))).width;
    expect(ancho, greaterThanOrEqualTo(anchoMinimo));
    expect(escalaMaxima(360), 110);
    expect(escalaMaxima(800), 160);
    expect(escalaMaxima(250), 100);
    expect(t.takeException(), isNull);
  });

  testWidgets('Los menús se abren junto a su botón con otro tamaño', (t) async {
    final tema = await abrirApp(t, const Size(1280, 800));
    await tema.elegirEscala(140);
    await t.pumpAndSettle();
    final boton = t.getRect(find.byTooltip('Cambiar de mes'));
    await t.tap(find.byTooltip('Cambiar de mes'));
    await t.pumpAndSettle();
    final menu = t.getRect(find.byType(PopupMenuItem<int>).first);
    expect(menu.overlaps(boton.inflate(450)), isTrue);
    expect(menu.right, closeTo(boton.right, 40));
    await t.tapAt(const Offset(5, 795));
    await t.pumpAndSettle();
  });

  for (final escala in [100, 140, 160])
    testWidgets('Copiar y pegar sale junto a la palabra al $escala %', (t) async {
      final tema = await abrirApp(t, const Size(1280, 800));
      await tema.elegirEscala(escala);
      navegacion.ir(Navegacion.libro);
      await t.pumpAndSettle();
      await t.enterText(find.byType(EditableText), 'Ana Maria Perez');
      await t.pumpAndSettle();
      final campo = t.state<EditableTextState>(find.byType(EditableText));
      final r = campo.renderEditable;
      final palabra = r.localToGlobal(
        r.getLocalRectForCaret(const TextPosition(offset: 12)).center,
      );
      await t.longPressAt(palabra);
      await t.pumpAndSettle();
      expect(campo.textEditingValue.selection.textInside('Ana Maria Perez'), 'Perez');
      final copiar = t.getRect(find.text('Copiar'));
      final arriba = t.getTopLeft(find.byType(TextField)).dy;
      // La misma distancia que al 100 %, ampliada.
      expect((arriba - copiar.center.dy) / (escala / 100), closeTo(14, 4));
      expect((copiar.center.dx - palabra.dx).abs() / (escala / 100), lessThan(150));
    });

  testWidgets('El menú de copiar funciona abajo de la pantalla y ampliado', (t) async {
    final tema = await abrirApp(t, const Size(1280, 800));
    await tema.elegirEscala(160);
    final control = TextEditingController(text: 'Ana Maria Perez');
    addTearDown(control.dispose);
    abrir(
      t.element(find.text('Por hacer')),
      Scaffold(
        body: Align(
          alignment: Alignment.bottomRight,
          child: SizedBox(width: 250, child: Campo('Nombre', control)),
        ),
      ),
    );
    await t.pumpAndSettle();
    final r = t.state<EditableTextState>(find.byType(EditableText)).renderEditable;
    await t.longPressAt(
      r.localToGlobal(r.getLocalRectForCaret(const TextPosition(offset: 6)).center),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Cortar'));
    await t.pumpAndSettle();
    expect(control.text, 'Ana  Perez');
    expect(t.takeException(), isNull);
  });

  test('El tamaño elegido se conserva y uno desconocido vuelve al normal', () async {
    final dir = await Directory.systemTemp.createTemp('escala-acd');
    addTearDown(() => dir.delete(recursive: true));
    await PreferenciaTema(directorio: dir).elegirEscala(130);
    final tema = PreferenciaTema(directorio: dir);
    await tema.cargar();
    expect(tema.escala, 130);
    await File('${dir.path}/escala.txt').writeAsString('999');
    await tema.cargar();
    expect(tema.escala, 100);
  });
}
