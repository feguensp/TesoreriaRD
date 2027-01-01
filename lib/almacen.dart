// Almacenamiento local en un archivo JSON, respaldo y restauración.
import 'dart:convert';
import 'dart:io';
// ignore: unnecessary_import
import 'dart:typed_data';

// ignore: unnecessary_import
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'modelos.dart';

/// Una copia interna que se puede leer.
class CopiaRecuperable {
  CopiaRecuperable(this.nombre, this.bytes, this.datos);
  final String nombre;
  final List<int> bytes;
  final Datos datos;
}

class Almacen extends ChangeNotifier {
  /// [directorio] solo se indica en las pruebas.
  Almacen({Directory? directorio}) : _directorio = directorio;
  final Directory? _directorio;

  late Datos datos;
  late Directory _dir;
  bool listo = false;
  String? errorCarga;
  String? errorGuardado;
  int mes = 1;
  Future<void> _cola = Future<void>.value();

  File get _archivo => File('${_dir.path}/tesoreria.json');
  Directory get _copias => Directory('${_dir.path}/copias');

  Libro get libro => datos.libro;

  Future<void> cargar() async {
    try {
      _dir = _directorio ?? await getApplicationDocumentsDirectory();
      if (await _archivo.exists()) {
        datos = leerRespaldo(await _archivo.readAsBytes());
      } else if (await File('${_archivo.path}.bak').exists()) {
        datos = leerRespaldo(await File('${_archivo.path}.bak').readAsBytes());
      } else {
        datos = Datos.inicial();
      }
      _ajustarMes();
      errorCarga = null;
      listo = true;
      await _copiaDiaria();
    } catch (e) {
      // No se sobrescribe nada: el usuario decide cómo recuperar.
      errorCarga = '$e';
    }
    notifyListeners();
  }

  void _ajustarMes() {
    final hoy = DateTime.now();
    if (hoy.year < datos.activo) {
      mes = 1;
    } else if (hoy.year > datos.activo) {
      mes = 12;
    } else {
      mes = hoy.month;
    }
  }

  void cambiarMes(int m) {
    mes = m;
    notifyListeners();
  }

  /// Aplica un cambio, refresca la pantalla y guarda.
  Future<void> cambiar(void Function() accion) {
    accion();
    notifyListeners();
    return guardar();
  }

  Future<void> guardar() {
    final texto = jsonEncode(_envoltura());
    _cola = _cola.then((_) => _escribir(texto));
    return _cola;
  }

  Future<void> _escribir(String texto) async {
    try {
      final tmp = File('${_archivo.path}.tmp');
      await tmp.writeAsString(texto, flush: true);
      if (await _archivo.exists()) {
        await _archivo.copy('${_archivo.path}.bak');
      }
      await tmp.rename(_archivo.path);
      if (errorGuardado != null) {
        errorGuardado = null;
        notifyListeners();
      }
    } catch (e) {
      errorGuardado = 'No se pudo guardar: $e';
      notifyListeners();
    }
  }

  Map<String, dynamic> _envoltura() => {
        'app': 'tesoreria_acd',
        'version': 1,
        'creado': DateTime.now().toIso8601String(),
        'datos': datos.toJson(),
      };

  Uint8List bytesRespaldo() => Uint8List.fromList(utf8.encode(jsonEncode(_envoltura())));

  String nombreRespaldo() => 'Respaldo_Tesoreria_${fechaIso(DateTime.now())}.json';

  /// Valida un archivo de respaldo sin modificar nada.
  static Datos leerRespaldo(List<int> bytes) {
    final j = jsonDecode(utf8.decode(bytes));
    if (j is! Map || j['app'] != 'tesoreria_acd' || j['datos'] is! Map) {
      throw const FormatException('Este archivo no es un respaldo de Tesorería.');
    }
    if (j['version'] != 1) {
      throw const FormatException('El respaldo es de una versión más nueva de la app.');
    }
    return Datos.fromJson(Map<String, dynamic>.from(j['datos'] as Map));
  }

  Future<void> restaurar(Datos nuevos) async {
    if (listo) {
      await _copia('antes_de_restaurar');
    } else if (await _archivo.exists()) {
      // Conserva el archivo dañado por si se puede rescatar algo.
      await _archivo.rename('${_archivo.path}.danado_${DateTime.now().millisecondsSinceEpoch}');
    }
    datos = nuevos;
    listo = true;
    errorCarga = null;
    _ajustarMes();
    notifyListeners();
    await guardar();
  }

  Future<void> marcarRespaldo() => cambiar(() => datos.ultimoRespaldo = DateTime.now());

  Future<void> _copia(String nombre) async {
    try {
      await _copias.create(recursive: true);
      await File('${_copias.path}/$nombre.json').writeAsBytes(bytesRespaldo(), flush: true);
    } catch (_) {
      // La copia automática es opcional.
    }
  }

  /// Una copia por día (se conservan 7). Se pierden al desinstalar la app.
  Future<void> _copiaDiaria() async {
    await _copia('auto_${fechaIso(DateTime.now())}');
    try {
      final autos = (await copias()).where((f) => _nombre(f).startsWith('auto_')).toList();
      for (var i = 7; i < autos.length; i++) {
        await autos[i].delete();
      }
    } catch (_) {}
  }

  String _nombre(File f) => f.uri.pathSegments.last;

  Future<List<File>> copias() async {
    if (!await _copias.exists()) return [];
    final lista = await _copias.list().where((e) => e is File).cast<File>().toList();
    lista.sort((a, b) => _nombre(b).compareTo(_nombre(a)));
    return lista;
  }

  /// Copia anterior (.bak) y copias diarias que se pueden leer.
  Future<List<CopiaRecuperable>> recuperables() async {
    final archivos = <File>[File('${_archivo.path}.bak'), ...await copias()];
    final validas = <CopiaRecuperable>[];
    for (final f in archivos) {
      try {
        if (!await f.exists()) continue;
        final bytes = await f.readAsBytes();
        final nombre = f.path.endsWith('.bak')
            ? 'Copia anterior al último cambio'
            : _nombre(f).replaceAll('.json', '');
        validas.add(CopiaRecuperable(nombre, bytes, leerRespaldo(bytes)));
      } catch (_) {
        // Una copia dañada no se ofrece.
      }
    }
    return validas;
  }
}

final Almacen almacen = Almacen();
