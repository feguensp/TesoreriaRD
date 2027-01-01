import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/main.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/ajustes.dart';
import 'package:tesoreria_rd/ui/comunes.dart';
import 'package:tesoreria_rd/ui/formularios.dart';

import '../tool/app.dart';
import '../tool/configurar_ios.dart';
import 'ayuda.dart';

void main() {
  const iOS = TargetPlatformVariant(<TargetPlatform>{TargetPlatform.iOS});
  setUp(datosDePrueba);

  Future<void> abrir(WidgetTester t, Widget pantalla, {Size medida = const Size(390, 844)}) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = medida;
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      TemaActual(
        preferencia: TemaEnMemoria(),
        child: MaterialApp(
          theme: temaTesoreria(Brightness.light),
          builder: (_, hijo) => CierraTeclado(child: hijo!),
          home: pantalla,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  test('El identificador es válido para Apple y no cambia', () {
    expect(DatosApp.leer().paqueteIOS, 'com.tesoreriard.tesoreriaRd');
  });

  test('Info.plist queda igual al repetir la configuración', () {
    const base = '<plist version="1.0">\n<dict>\n'
        '\t<key>CFBundleDevelopmentRegion</key>\n\t<string>\$(DEVELOPMENT_LANGUAGE)</string>\n'
        '\t<key>CFBundleDisplayName</key>\n\t<string>Tesoreria Rd</string>\n</dict>\n</plist>\n';
    final una = plistCon(DatosApp.leer(), base);
    expect(plistCon(DatosApp.leer(), una), una);
    expect(una, contains('<string>Tesorería RD</string>'));
    expect('<key>CFBundleDisplayName</key>'.allMatches(una), hasLength(1));
    expect(una, contains('NSFaceIDUsageDescription'));
  });

  test('El icono no tiene transparencia: Apple lo rechaza', () {
    final b = File('images/ios/icono-1024.png').readAsBytesSync();
    expect(b[25], 2, reason: 'tipo de color PNG: 2 es RGB y 6 es RGBA');
  });

  testWidgets('Teclado de números sin signo, salvo donde cabe un negativo', (t) async {
    Future<(String, bool?)> teclado(Finder f) async {
      await t.showKeyboard(f);
      final tipo = t.testTextInput.setClientArgs!['inputType'] as Map;
      return (tipo['name'] as String, tipo['signed'] as bool?);
    }

    await abrir(t, const FormIngreso());
    expect(await teclado(campo('Diezmo')), ('TextInputType.number', false));
    await abrir(t, const FormConfig(Tipo.cuentas));
    expect(await teclado(campo('Saldo inicial al 1 de enero')), ('TextInputType.number', true));
  }, variant: iOS);

  testWidgets('El teclado se cierra al tocar fuera, no al desplazar', (t) async {
    await abrir(t, const FormIngreso());
    await t.tap(campo('Diezmo'));
    await t.pumpAndSettle();
    bool abierto() => t.testTextInput.isVisible;
    expect(abierto(), isTrue);
    await t.drag(find.text('Llene solo lo que trae el sobre'), const Offset(0, -80));
    await t.pumpAndSettle();
    expect(abierto(), isTrue);
    await t.tap(find.text('Llene solo lo que trae el sobre'));
    await t.pumpAndSettle();
    expect(abierto(), isFalse);
  }, variant: iOS);

  testWidgets('Las fotos y los archivos se eligen por separado', (t) async {
    late BuildContext contexto;
    await abrir(t, Scaffold(body: Builder(builder: (c) {
      contexto = c;
      return const SizedBox();
    })));
    final origen = origenDeImagen(contexto);
    await t.pumpAndSettle();
    expect(find.text('Elegir de Archivos'), findsOneWidget);
    await t.tap(find.text('Elegir de Fotos'));
    await t.pumpAndSettle();
    expect('${await origen}', 'FileType.image');
  }, variant: iOS);

  testWidgets('Las pantallas abren en un iPhone pequeño y en un iPad', (t) async {
    for (final medida in [const Size(375, 667), const Size(1024, 1366)]) {
      for (final e in pantallasDePrueba().entries) {
        await abrir(t, e.value, medida: medida);
        expect(t.takeException(), isNull, reason: '${e.key} en $medida');
      }
    }
  }, variant: iOS);

  testWidgets('La app completa arranca', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    almacen.nuevo = false;
    await t.pumpWidget(TesoreriaApp(tema: TemaEnMemoria()));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Test Church'), findsWidgets);
  }, variant: iOS);
}
