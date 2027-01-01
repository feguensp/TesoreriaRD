import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// Preferencia del dispositivo, independiente del perfil y del libro contable.
class PreferenciaTema extends ValueNotifier<ThemeMode> {
  PreferenciaTema({Directory? directorio}) : _directorio = directorio, super(ThemeMode.system);
  final Directory? _directorio;
  Future<void> _cola = Future.value();

  Future<File> _archivo() async {
    final dir = _directorio ?? await getApplicationSupportDirectory();
    return File('${dir.path}/tema.txt');
  }

  Future<void> cargar() async {
    try {
      final archivo = await _archivo();
      final nombre = await archivo.exists() ? (await archivo.readAsString()).trim() : '';
      value = ThemeMode.values.where((modo) => modo.name == nombre).firstOrNull ?? ThemeMode.system;
    } catch (_) {
      value = ThemeMode.system;
    }
  }

  Future<void> elegir(ThemeMode modo) {
    value = modo;
    final guardado = _cola.then((_) async {
      final archivo = await _archivo();
      final temporal = File('${archivo.path}.tmp');
      await temporal.writeAsString(modo.name, flush: true);
      await temporal.rename(archivo.path);
    });
    _cola = guardado.catchError((Object _) {});
    return guardado;
  }
}

class TemaActual extends InheritedNotifier<PreferenciaTema> {
  const TemaActual({super.key, required PreferenciaTema preferencia, required super.child})
    : super(notifier: preferencia);

  static PreferenciaTema de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TemaActual>()!.notifier!;
}

ThemeData temaTesoreria(Brightness brillo) {
  final oscuro = brillo == Brightness.dark;
  final esquema = ColorScheme.fromSeed(
    seedColor: const Color(0xFF1F4E79),
    brightness: brillo,
    secondary: oscuro ? const Color(0xFF89DCC0) : const Color(0xFF1F6F5C),
    secondaryContainer: oscuro ? const Color(0xFF123D34) : const Color(0xFFD4F3E7),
    onSecondaryContainer: oscuro ? const Color(0xFFB4F5DE) : const Color(0xFF103E33),
    tertiary: oscuro ? const Color(0xFFFFCF76) : const Color(0xFF8A5A00),
    tertiaryContainer: oscuro ? const Color(0xFF483510) : const Color(0xFFFFEDC6),
    onTertiaryContainer: oscuro ? const Color(0xFFFFE3A8) : const Color(0xFF503400),
  );
  return ThemeData(
    colorScheme: esquema,
    useMaterial3: true,
    // El gesto «atrás» predictivo cierra rutas aunque la app esté bloqueada (ver GuardiaBloqueo).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}
