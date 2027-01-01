// Almacenamiento local en un archivo JSON, respaldo y restauración.
import 'dart:convert';
import 'dart:io';
// ignore: unnecessary_import
import 'dart:typed_data';

// ignore: unnecessary_import
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'contabilidad.dart';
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
  Future<void> cambiar(void Function() accion) => _encolar(() async {
    accion();
    notifyListeners();
    await _guardarActual();
  });

  // La cola continúa incluso después de un error de escritura.
  Future<void> _encolar(Future<void> Function() tarea) {
    final resultado = _cola.then((_) => tarea());
    _cola = resultado.catchError((Object _) {});
    return resultado;
  }

  Future<void> _guardarActual() async {
    final texto = jsonEncode(_envoltura());
    try {
      await _escribir(texto);
      errorGuardado = null;
    } catch (e) {
      errorGuardado = 'No se pudo guardar: $e';
    }
    notifyListeners();
  }

  Future<void> guardarSobre(List<Ingreso> nuevos, {Set<String> reemplazar = const {}}) =>
      _encolar(() async {
        final copia = Datos.fromJson(datos.toJson());
        final ingresos = copia.libro.ingresos;
        ingresos.removeWhere((i) => reemplazar.contains(i.id));
        ingresos.addAll(nuevos);
        copia.libro.validarReferencias();
        Calculo(copia.libro).fijarReglas();
        await _escribir(jsonEncode(_envoltura(copia)));
        libro.ingresos = ingresos;
        errorGuardado = null;
        notifyListeners();
      });

  Future<void> _escribir(String texto, {bool restaurando = false}) async {
    final tmp = File('${_archivo.path}.tmp');
    await tmp.writeAsString(texto, flush: true);
    if (await _archivo.exists()) {
      final sufijo = restaurando && !listo
          ? 'danado_${DateTime.now().millisecondsSinceEpoch}'
          : 'bak';
      await _archivo.copy('${_archivo.path}.$sufijo');
    }
    await tmp.rename(_archivo.path);
  }

  Map<String, dynamic> _envoltura([Datos? origen]) => {
    'app': 'tesoreria_acd',
    'version': 2,
    'creado': DateTime.now().toIso8601String(),
    'datos': (origen ?? datos).toJson(),
  };

  Uint8List bytesRespaldo() => Uint8List.fromList(utf8.encode(jsonEncode(_envoltura())));

  String nombreRespaldo() => 'Respaldo_Tesoreria_${fechaIso(DateTime.now())}.json';

  /// Valida un archivo de respaldo sin modificar nada.
  static Datos leerRespaldo(List<int> bytes) {
    final j = jsonDecode(utf8.decode(bytes));
    if (j is! Map || j['app'] != 'tesoreria_acd' || j['datos'] is! Map) {
      throw const FormatException('Este archivo no es un respaldo de Tesorería.');
    }
    if (j['version'] != 1 && j['version'] != 2) {
      throw const FormatException('El respaldo es de una versión más nueva de la app.');
    }
    final datos = Datos.fromJson(Map<String, dynamic>.from(j['datos'] as Map));
    for (final libro in datos.libros.values) {
      libro.validarReferencias();
      Calculo(libro).fijarReglas();
    }
    return datos;
  }

  Future<void> restaurar(Datos nuevos) => _encolar(() async {
    final texto = jsonEncode(_envoltura(nuevos));
    final validado = leerRespaldo(utf8.encode(texto));
    if (listo) {
      await _copias.create(recursive: true);
      await File(
        '${_copias.path}/antes_de_restaurar.json',
      ).writeAsBytes(bytesRespaldo(), flush: true);
    }
    await _escribir(texto, restaurando: true);
    datos = validado;
    listo = true;
    errorCarga = null;
    errorGuardado = null;
    _ajustarMes();
    notifyListeners();
  });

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
