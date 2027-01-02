// Límite de intentos al entrar. Cuatro dígitos son solo 10 000 combinaciones.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Se guarda aparte del libro: no viaja en los respaldos y cerrar la app no lo reinicia.
class Intentos {
  Intentos(this._archivo);
  final File _archivo;
  final _fallos = <String, ({int veces, DateTime ultimo})>{};

  static const libres = 5;

  /// Tras cinco fallos, 30 segundos. Cada fallo siguiente la duplica, hasta 15 minutos.
  static Duration pausa(int veces) => veces < libres
      ? Duration.zero
      : Duration(seconds: min(900, 30 * pow(2, min(veces - libres, 10)).toInt()));

  Future<void> cargar() async {
    _fallos.clear();
    try {
      final j = jsonDecode(await _archivo.readAsString()) as Map;
      for (final e in j.entries) {
        _fallos['${e.key}'] = (
          veces: e.value['veces'] as int,
          ultimo: DateTime.parse(e.value['ultimo'] as String),
        );
      }
    } catch (_) {
      // Sin archivo o ilegible: se empieza a contar de nuevo.
    }
  }

  /// Lo que falta para poder probar otra vez.
  Duration falta(String perfil, DateTime ahora) {
    final f = _fallos[perfil];
    if (f == null) return Duration.zero;
    final total = pausa(f.veces);
    final pasado = ahora.difference(f.ultimo);
    if (pasado.isNegative) {
      // Se atrasó el reloj: la espera empieza de nuevo, pero no dura más que la normal.
      _fallos[perfil] = (veces: f.veces, ultimo: ahora);
      return total;
    }
    return pasado >= total ? Duration.zero : total - pasado;
  }

  /// Se anota antes de comprobar: cerrar la app a medias también cuenta.
  Future<void> anotar(String perfil, DateTime ahora) {
    _fallos[perfil] = (veces: (_fallos[perfil]?.veces ?? 0) + 1, ultimo: ahora);
    return _guardar();
  }

  Future<void> olvidar(String perfil) async {
    if (_fallos.remove(perfil) != null) await _guardar();
  }

  Future<void> eliminar() async {
    _fallos.clear();
    if (await _archivo.exists()) await _archivo.delete();
  }

  Future<void> _guardar() async {
    try {
      await _archivo.writeAsString(
        jsonEncode({
          for (final e in _fallos.entries)
            e.key: {'veces': e.value.veces, 'ultimo': e.value.ultimo.toIso8601String()},
        }),
        flush: true,
      );
    } catch (_) {
      // Sin espacio en el dispositivo, el límite sigue en memoria.
    }
  }
}
