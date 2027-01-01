import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/main.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/tema.dart';
import 'package:tesoreria_acd/ui/configuracion.dart';

class TemaEnMemoria extends PreferenciaTema {
  @override
  Future<void> elegir(ThemeMode modo) async {
    value = modo;
  }

  String _letra = fuentes.first;
  @override
  String get fuente => _letra;
  @override
  Future<void> elegirFuente(String nombre) async {
    _letra = nombre;
    notifyListeners();
  }
}

void main() {
  test('El tema se conserva al reiniciar, incluso tras varios cambios rápidos', () async {
    final dir = await Directory.systemTemp.createTemp('tema-acd');
    addTearDown(() => dir.delete(recursive: true));
    Future<ThemeMode> iniciar() async {
      final tema = PreferenciaTema(directorio: dir);
      await tema.cargar();
      return tema.value;
    }

    expect(await iniciar(), ThemeMode.system);
    final tema = PreferenciaTema(directorio: dir);
    for (final modo in [ThemeMode.dark, ThemeMode.light, ThemeMode.system]) {
      await tema.elegir(modo);
      expect(await iniciar(), modo);
    }
    await Future.wait([tema.elegir(ThemeMode.light), tema.elegir(ThemeMode.dark)]);
    expect(await iniciar(), ThemeMode.dark);
    await File('${dir.path}/tema.txt').writeAsString('valor desconocido');
    expect(await iniciar(), ThemeMode.system);
  });

  test('La letra elegida se conserva y una desconocida vuelve a Archivo', () async {
    final dir = await Directory.systemTemp.createTemp('letra-acd');
    addTearDown(() => dir.delete(recursive: true));
    await PreferenciaTema(directorio: dir).elegirFuente('Public Sans');
    final tema = PreferenciaTema(directorio: dir);
    await tema.cargar();
    expect(tema.fuente, 'Public Sans');
    await File('${dir.path}/fuente.txt').writeAsString('otra');
    await tema.cargar();
    expect(tema.fuente, 'Archivo');
  });

  test('La versión que se muestra es la de pubspec.yaml', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $versionApp+'));
  });

  testWidgets('Iglesia > Aplicación cambia el tema en vivo y sigue el sistema solo al elegirlo', (
    t,
  ) async {
    final plataforma = t.binding.platformDispatcher;
    addTearDown(plataforma.clearPlatformBrightnessTestValue);
    plataforma.platformBrightnessTestValue = Brightness.light;
    almacen.datos = Datos.inicial();
    almacen.listo = true;
    final tema = TemaEnMemoria();
    await t.pumpWidget(TesoreriaApp(tema: tema));
    await t.pumpAndSettle();
    await t.tap(find.text('Iglesia'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Aplicación'), 200, scrollable: find.byType(Scrollable).last);
    await t.pumpAndSettle();
    await t.tap(find.text('Aplicación'));
    await t.pumpAndSettle();
    Future<void> elegir(String texto) async {
      await t.scrollUntilVisible(find.text(texto), 200, scrollable: find.byType(Scrollable).last);
      await t.ensureVisible(find.text(texto));
      await t.pumpAndSettle();
      await t.tap(find.text(texto));
      await t.pumpAndSettle();
    }

    Brightness brillo() => Theme.of(t.element(find.byType(PantallaConfiguracion))).brightness;
    expect(brillo(), Brightness.light);
    await elegir('DM Sans');
    expect(
      Theme.of(t.element(find.byType(PantallaConfiguracion))).textTheme.bodyLarge?.fontFamily,
      'DM Sans',
    );
    await t.drag(find.byType(ListView).last, const Offset(0, 2000));
    await t.pumpAndSettle();
    await elegir('Oscuro');
    expect(brillo(), Brightness.dark);
    await elegir('Claro');
    plataforma.platformBrightnessTestValue = Brightness.dark;
    await t.pumpAndSettle();
    expect(brillo(), Brightness.light);
    await elegir('Sistema');
    expect(brillo(), Brightness.dark);
    plataforma.platformBrightnessTestValue = Brightness.light;
    await t.pumpAndSettle();
    expect(brillo(), Brightness.light);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('Aplicación'), findsOneWidget);
  });

  testWidgets('Un perfil bloqueado puede cambiar la apariencia sin acceder a la agenda', (t) async {
    almacen.datos = Datos.inicial();
    almacen.datos.registros.add({'tipo': 'Perfil', 'nombre': 'Ana', 'rol': 'Tesorería'});
    almacen.listo = true;
    await t.pumpWidget(TesoreriaApp(tema: TemaEnMemoria()));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Ajustes'));
    await t.pumpAndSettle();
    expect(find.text('Apariencia'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Versión y licencias'), 200);
    expect(find.text('Seguridad'), findsNothing);
    expect(find.text('Avisos de la agenda'), findsNothing);
  });
}
