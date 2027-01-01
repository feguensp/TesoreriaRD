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

  testWidgets('Más > Ajustes cambia el tema en vivo y sigue el sistema solo al elegirlo', (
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
    await t.tap(find.text('Más'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Ajustes'), 200);
    await t.pumpAndSettle();
    await t.tap(find.text('Ajustes'));
    await t.pumpAndSettle();
    Brightness brillo() => Theme.of(t.element(find.byType(PantallaConfiguracion))).brightness;
    expect(brillo(), Brightness.light);
    expect(find.text('Notificaciones'), findsOneWidget);
    await t.tap(find.text('Oscuro'));
    await t.pumpAndSettle();
    expect(brillo(), Brightness.dark);
    await t.tap(find.text('Claro'));
    await t.pumpAndSettle();
    plataforma.platformBrightnessTestValue = Brightness.dark;
    await t.pumpAndSettle();
    expect(brillo(), Brightness.light);
    await t.tap(find.text('Sistema'));
    await t.pumpAndSettle();
    expect(brillo(), Brightness.dark);
    plataforma.platformBrightnessTestValue = Brightness.light;
    await t.pumpAndSettle();
    expect(brillo(), Brightness.light);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('Más'), findsWidgets);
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
    expect(find.text('Notificaciones'), findsNothing);
    expect(find.text('Agenda'), findsNothing);
  });
}
