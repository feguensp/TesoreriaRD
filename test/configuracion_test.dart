// Configuración en filas, hora del aviso, encuadre del logo y Acerca de.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/datos_app.dart';
import 'package:tesoreria_rd/gestion.dart';
import 'package:tesoreria_rd/logo.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/acerca.dart';
import 'package:tesoreria_rd/ui/agenda.dart';
import 'package:tesoreria_rd/ui/configuracion.dart';
import 'package:tesoreria_rd/ui/piezas.dart';
import 'package:tesoreria_rd/ui/recorte_logo.dart';

import 'ayuda.dart';

const _rojo = Color(0xFFFF0000), _azul = Color(0xFF0000FF);

/// La mitad izquierda es roja y la derecha, azul.
Future<ui.Image> _dosColores(int ancho, int alto) {
  final g = ui.PictureRecorder();
  final w = ancho.toDouble(), h = alto.toDouble();
  Canvas(g)
    ..drawRect(Rect.fromLTWH(0, 0, w / 2, h), Paint()..color = _rojo)
    ..drawRect(Rect.fromLTWH(w / 2, 0, w / 2, h), Paint()..color = _azul);
  return g.endRecording().toImage(ancho, alto);
}

Future<(int, Color, Color)> _leer(Uint8List png) async {
  final i = await abrirLogo(png);
  final datos = (await i.toByteData())!;
  Color punto(int x) {
    final p = (i.height ~/ 2 * i.width + x) * 4;
    return Color.fromARGB(255, datos.getUint8(p), datos.getUint8(p + 1), datos.getUint8(p + 2));
  }

  return (i.width, punto(5), punto(i.width - 6));
}

void main() {
  setUp(() {
    almacen.datos = Datos.inicial();
    almacen.listo = true;
  });

  void medida(WidgetTester t, Size s) {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = s;
    addTearDown(t.view.reset);
  }

  Widget app(Widget pantalla, {double letra = 1}) => TemaActual(
    preferencia: TemaEnMemoria(),
    child: MaterialApp(
      theme: temaTesoreria(Brightness.light),
      builder: (context, hijo) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(letra)),
        child: hijo!,
      ),
      home: pantalla,
    ),
  );

  testWidgets('Los ajustes caben en un teléfono, sin botones de radio', (t) async {
    medida(t, const Size(360, 760));
    await t.pumpWidget(app(const PantallaConfiguracion()));
    await t.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is Radio || w is RadioListTile), findsNothing);
    for (final x in [
      'Idioma', 'Tema', 'Tamaño', 'Letra', 'Animaciones', 'Seguridad', 'Avisos', 'Acerca de', //
    ]) {
      expect(t.getRect(find.text(x)).bottom, lessThan(760), reason: x);
    }
    for (final x in ['Español', 'Sistema', '100%', 'Archivo', 'Activadas', 'Desactivados']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    await t.tap(find.text('Seguridad'));
    await t.pumpAndSettle();
    expect(find.text('Volver a pedir acceso'), findsOneWidget);
  });

  testWidgets('Preferencias dice cuándo llegará un aviso en horario de silencio', (t) async {
    medida(t, const Size(400, 1400));
    Future<void> ver(int minuto) async {
      almacen.datos.registrar('Avisos', 'T', {'resumen': true, 'minutoResumen': minuto});
      await t.pumpWidget(app(PreferenciasAgenda(key: UniqueKey())));
      await t.pumpAndSettle();
    }

    await ver(18 * 60);
    expect(find.text('Hora del aviso'), findsOneWidget);
    expect(find.textContaining('Cae en el horario'), findsNothing);
    await ver(22 * 60);
    expect(find.textContaining('del día siguiente'), findsOneWidget);
    await ver(5 * 60);
    expect(find.textContaining('Cae en el horario de silencio'), findsOneWidget);
    expect(find.textContaining('del día siguiente'), findsNothing);
    await t.tap(find.text('Aviso si hay pendientes'));
    await t.pumpAndSettle();
    expect(find.text('Hora del aviso'), findsNothing);
  });

  group('Encuadre del logo', () {
    Future<Uint8List?> encuadrar(
      WidgetTester t,
      int ancho,
      int alto, [
      Future<void> Function()? mover,
    ]) async {
      medida(t, const Size(400, 800));
      final imagen = (await t.runAsync(() => _dosColores(ancho, alto)))!;
      Uint8List? png;
      await t.pumpWidget(
        app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => png = await Navigator.push<Uint8List>(
                context,
                MaterialPageRoute(builder: (_) => PantallaRecorte(imagen)),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Abrir'));
      await t.pumpAndSettle();
      await mover?.call();
      await t.pumpAndSettle();
      await t.tap(find.text('Usar esta imagen'));
      for (var i = 0; i < 50 && png == null; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pumpAndSettle();
      }
      expect(find.byType(PantallaRecorte), findsNothing);
      return png;
    }

    testWidgets('Sin tocar nada usa el centro', (t) async {
      final png = await encuadrar(t, 1600, 800);
      expect(await t.runAsync(() => _leer(png!)), (600, _rojo, _azul));
    });

    testWidgets('Al arrastrar se elige otra parte, sin salirse de la imagen', (t) async {
      final png = await encuadrar(t, 1600, 800, () async {
        await t.drag(find.byType(InteractiveViewer), const Offset(900, 0));
      });
      expect(await t.runAsync(() => _leer(png!)), (600, _rojo, _rojo));
    });

    testWidgets('Acercar al máximo no baja de 400 píxeles', (t) async {
      final png = await encuadrar(t, 1600, 800, () async {
        final barra = find.byType(Slider);
        expect(t.widget<Slider>(barra).max, 2);
        await t.drag(barra, const Offset(500, 0));
        await t.pumpAndSettle();
        expect(t.widget<Slider>(barra).value, closeTo(2, 1e-6));
      });
      expect(await t.runAsync(() => _leer(png!)), (400, _rojo, _azul));
    });

    testWidgets('Cabe acostado y con letra grande', (t) async {
      for (final (medidas, letra) in [
        (const Size(360, 640), 2.0),
        (const Size(740, 360), 1.3),
        (const Size(1280, 800), 1.0),
      ]) {
        medida(t, medidas);
        for (final (w, h) in [(400, 400), (900, 1600)]) {
          final imagen = (await t.runAsync(() => _dosColores(w, h)))!;
          await t.pumpWidget(app(PantallaRecorte(imagen, key: UniqueKey()), letra: letra));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$medidas');
          expect(t.getSize(find.byType(FittedBox).first).shortestSide, greaterThan(100));
          expect(find.byType(Slider), w == 400 ? findsNothing : findsOneWidget);
        }
      }
    });
  });

  testWidgets('En la app el logo se ve en círculo', (t) async {
    final png = (await t.runAsync(() async {
      final i = await _dosColores(400, 400);
      return recortarLogo(i, const Rect.fromLTWH(0, 0, 400, 400));
    }))!;
    almacen.logo = png;
    addTearDown(() => almacen.logo = null);
    await t.pumpWidget(app(const LogoIglesia()));
    expect(find.ancestor(of: find.byType(Image), matching: find.byType(ClipOval)), findsOneWidget);
  });

  testWidgets('Las licencias salen en orden, con su cantidad, y se pueden leer', (t) async {
    medida(t, const Size(400, 1400));
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    LicenseRegistry.addLicense(
      () => Stream.fromIterable(const [
        LicenseEntryWithLineBreaks(['zeta', 'Alfa'], 'Permiso común'),
        LicenseEntryWithLineBreaks(['zeta'], 'Permiso propio'),
      ]),
    );
    await t.pumpWidget(app(const PantallaAcerca()));
    await t.pumpAndSettle();
    expect(find.text('Licencias de 2 paquetes'), findsOneWidget);
    expect(t.getTopLeft(find.text('Alfa')).dy, lessThan(t.getTopLeft(find.text('zeta')).dy));
    expect(find.text('1 licencia'), findsOneWidget);
    expect(find.text('2 licencias'), findsOneWidget);
    await t.tap(find.text('zeta'));
    await t.pumpAndSettle();
    expect(find.text('Permiso común'), findsOneWidget);
    expect(find.text('Permiso propio'), findsOneWidget);
  });

  testWidgets('Acerca de abre los enlaces en el navegador', (t) async {
    medida(t, const Size(400, 1000));
    final abiertos = <String>[];
    var hay = true;
    const canal = MethodChannel('plugins.flutter.io/url_launcher');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (m) async {
      abiertos.add((m.arguments as Map)['url'] as String);
      return hay;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    await t.pumpWidget(app(const PantallaAcerca()));
    await t.pumpAndSettle();
    expect(find.text(versionApp), findsOneWidget);
    expect(find.text(desarrolladorApp), findsOneWidget);
    expect(find.textContaining('Powered by Flutter'), findsOneWidget);
    expect(find.textContaining('olaborador'), findsNothing);
    for (final x in ['Privacidad', 'Seguridad', 'Reportar un error']) {
      await t.tap(find.text(x));
      await t.pumpAndSettle();
    }
    expect(abiertos, [
      '$repositorioApp/blob/main/docs/POLICY_PRIVACY.md',
      '$repositorioApp/blob/main/docs/SECURITY.md',
      '$repositorioApp/issues',
    ]);
    hay = false;
    await t.tap(find.text('Privacidad'));
    await t.pumpAndSettle();
    expect(find.textContaining('No se pudo abrir el navegador'), findsOneWidget);
  });
}
