// Soportes e informes guardados como archivos aparte del libro.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

import 'idioma.dart';
import 'modelos.dart';

/// Campos de los registros que contienen un archivo.
const camposAdjuntos = ['soporte', 'evidencia', 'informe'];
final _referencia = RegExp(r'^adjunto:([0-9a-f]{64})$');
final _referencias = RegExp(r'adjunto:([0-9a-f]{64})');

bool esAdjunto(Object? v) => v is String && _referencia.hasMatch(v);

/// Cada archivo se llama como su huella SHA-256: no se repite ni cambia nunca,
/// así que el libro y todas sus copias pueden apuntar al mismo.
class Adjuntos {
  Adjuntos(this.carpeta);
  final Directory carpeta;

  File _archivo(String referencia) =>
      File('${carpeta.path}/${_referencia.firstMatch(referencia)!.group(1)}');

  static String _huella(List<int> bytes) => const DartSha256()
      .hashSync(bytes)
      .bytes
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();

  static Future<bool> _intacto(File f, String referencia) async =>
      await f.exists() && 'adjunto:${_huella(await f.readAsBytes())}' == referencia;

  /// Lee y comprueba un adjunto. Acepta también el formato anterior, incluido en el libro.
  Future<Uint8List> leer(String valor) async {
    if (!esAdjunto(valor)) return base64Decode(valor);
    final f = _archivo(valor);
    if (!await f.exists()) {
      throw StateError(tr('El archivo adjunto no está en este dispositivo. Búsquelo en un respaldo.'));
    }
    final bytes = await f.readAsBytes();
    if ('adjunto:${_huella(bytes)}' != valor) {
      throw StateError(tr('El archivo adjunto está dañado. Recupérelo de un respaldo.'));
    }
    return bytes;
  }

  /// Saca del libro los archivos incluidos y deja su referencia. Devuelve cuántos movió.
  Future<int> separar(Datos datos) async {
    var movidos = 0;
    Future<String?> mover(Object? valor) async {
      if (valor is! String || valor.isEmpty || esAdjunto(valor)) return null;
      final Uint8List bytes;
      try {
        bytes = base64Decode(valor);
      } on FormatException {
        return null; // No es un archivo: se conserva tal cual.
      }
      final referencia = 'adjunto:${_huella(bytes)}';
      final f = _archivo(referencia);
      if (!await _intacto(f, referencia)) {
        await carpeta.create(recursive: true);
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsBytes(bytes, flush: true);
        await tmp.rename(f.path);
      }
      movidos++;
      return referencia;
    }

    for (final r in datos.registros) {
      for (final campo in camposAdjuntos) {
        final referencia = await mover(r[campo]);
        if (referencia != null) r[campo] = referencia;
      }
    }
    for (final l in datos.libros.values) {
      for (final e in l.egresos) {
        e.soporte = await mover(e.soporte) ?? e.soporte;
      }
    }
    datos.logo = await mover(datos.logo) ?? datos.logo;
    return movidos;
  }

  /// Copia del libro con los archivos dentro, para un respaldo que se abre en otro teléfono.
  /// [faltan] cuenta los que no se pudieron leer: su referencia se conserva.
  Future<({Datos datos, int faltan})> incluir(Datos datos) async {
    final copia = Datos.fromJson(datos.toJson());
    var faltan = 0;
    Future<String> traer(String valor) async {
      if (!esAdjunto(valor)) return valor;
      try {
        return base64Encode(await leer(valor));
      } catch (_) {
        faltan++;
        return valor;
      }
    }

    for (final r in copia.registros) {
      for (final campo in camposAdjuntos) {
        if (r[campo] is String) r[campo] = await traer(r[campo]);
      }
    }
    for (final l in copia.libros.values) {
      for (final e in l.egresos) {
        e.soporte = await traer(e.soporte);
      }
    }
    copia.logo = await traer(copia.logo);
    return (datos: copia, faltan: faltan);
  }

  /// Borra todos los adjuntos. Solo toca los archivos que creó la app.
  Future<void> eliminar() async {
    if (!await carpeta.exists()) return;
    await for (final f in carpeta.list()) {
      if (f is File && RegExp(r'^[0-9a-f]{64}(\.tmp)?$').hasMatch(f.uri.pathSegments.last)) {
        await f.delete();
      }
    }
  }

  /// Borra los adjuntos que no menciona ninguno de [libros]. Si uno no se puede leer, no borra nada.
  Future<void> limpiar(Iterable<File> libros) async {
    if (!await carpeta.exists()) return;
    final rutas = [for (final f in libros) f.path];
    final enUso = await Isolate.run(() {
      final usados = <String>{};
      for (final ruta in rutas) {
        final texto = utf8.decode(File(ruta).readAsBytesSync(), allowMalformed: true);
        usados.addAll(_referencias.allMatches(texto).map((m) => m.group(1)!));
      }
      return usados;
    });
    await for (final f in carpeta.list()) {
      if (f is File && !enUso.contains(f.uri.pathSegments.last)) await f.delete();
    }
  }
}
