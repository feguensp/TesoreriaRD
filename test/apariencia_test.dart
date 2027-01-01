import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:tesoreria_acd/pdf.dart';
import 'package:tesoreria_acd/tema.dart';
import 'package:tesoreria_acd/ui/iconos.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Cada icono tiene un trazo válido dentro del lienzo de 24 × 24', () {
    const lienzo = Rect.fromLTWH(0, 0, 24, 24);
    for (final e in Iconos.todos.entries) {
      final r = rutaDe(e.value).getBounds();
      expect(r.longestSide, greaterThan(8), reason: e.key);
      expect(lienzo.contains(r.topLeft) && lienzo.contains(r.bottomRight), isTrue, reason: e.key);
    }
  });

  test('Las pantallas no mezclan iconos de Material', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      expect(RegExp(r'\bIcons\.').hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });

  test('Las cifras tabulares de los PDF tienen el mismo ancho', () async {
    for (final peso in ['Regular', 'Bold']) {
      final fuente = TtfParser(await rootBundle.load('assets/fonts/Inter-$peso.ttf'));
      final anchos = {
        for (var i = 0; i < 10; i++) fuente.glyphInfoMap[ceroTabularInter + i]!.advanceWidth,
      };
      expect(anchos.length, 1, reason: peso);
      // Son las cifras: miden casi lo mismo que las normales y no están vacías.
      final cero = fuente.glyphInfoMap[fuente.charToGlyphIndexMap[0x30]!]!;
      final tabular = fuente.glyphInfoMap[ceroTabularInter]!;
      expect(tabular.top, closeTo(cero.top, 0.01), reason: peso);
      expect(tabular.advanceWidth, closeTo(cero.advanceWidth, 0.05), reason: peso);
    }
  });

  testWidgets('El tema usa Inter con cifras tabulares y el icono sigue al tema', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: temaTesoreria(Brightness.dark),
        home: const Scaffold(
          body: Column(
            children: [
              Text('123'),
              IconButton(onPressed: null, icon: Icono(Iconos.pdf)),
              IconTheme(
                data: IconThemeData(size: 40),
                child: Icono(Iconos.huella),
              ),
            ],
          ),
        ),
      ),
    );
    final estilo = DefaultTextStyle.of(t.element(find.text('123'))).style;
    expect(estilo.fontFamily, 'Inter');
    expect(estilo.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(t.getSize(find.byType(Icono).last), const Size.square(40));

    // Dentro de un campo, el dibujo no se estira hasta los 48 px que ocupa.
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TextField(decoration: InputDecoration(prefixIcon: Icono(Iconos.buscar))),
        ),
      ),
    );
    final dibujo = find.descendant(of: find.byType(Icono), matching: find.byType(CustomPaint));
    expect(t.getSize(dibujo), const Size.square(24));
    expect(t.takeException(), isNull);
  });
}
