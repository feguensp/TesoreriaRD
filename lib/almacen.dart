// Almacenamiento local en un archivo JSON, respaldo y restauración.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
// ignore: unnecessary_import
import 'dart:typed_data';

// ignore: unnecessary_import
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'adjuntos.dart';
import 'aportantes.dart';
import 'contabilidad.dart';
import 'idioma.dart';
import 'modelos.dart';
import 'gestion.dart';
import 'agenda.dart';
import 'respaldo_seguro.dart';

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

  /// Todavía no hay ningún libro guardado: se muestra la guía de bienvenida.
  bool nuevo = false;
  String? errorCarga;
  String? errorGuardado;
  int mes = 1;
  Future<void>? _cola; // null hasta la primera operación

  File get _archivo => File('${_dir.path}/tesoreria.json');
  Directory get _copias => Directory('${_dir.path}/copias');
  Adjuntos get _adjuntos => Adjuntos(Directory('${_dir.path}/adjuntos'));

  Future<Uint8List> adjunto(String valor) => _adjuntos.leer(valor);

  Libro get libro => datos.libro;

  /// Imagen de la iglesia, ya leída, para las pantallas y los informes.
  Uint8List? logo;
  String _logoLeido = '';

  Future<void> _leerLogo() async {
    if (_logoLeido == datos.logo) return;
    _logoLeido = datos.logo;
    try {
      logo = datos.logo.isEmpty ? null : await adjunto(datos.logo);
    } catch (_) {
      logo = null; // Los informes salen sin logo.
    }
  }

  Future<void> cargar() async {
    try {
      _dir = _directorio ?? await getApplicationDocumentsDirectory();
      if (await _archivo.exists()) {
        datos = leerRespaldo(await _archivo.readAsBytes());
      } else if (await File('${_archivo.path}.bak').exists()) {
        datos = leerRespaldo(await File('${_archivo.path}.bak').readAsBytes());
      } else {
        datos = _libroNuevo();
        nuevo = true;
      }
      _ajustarMes();
      errorCarga = null;
      listo = true;
      await _migrarAdjuntos();
      await _copiaDiaria();
      await _limpiarAdjuntos();
      await _leerLogo();
    } catch (e) {
      // No se sobrescribe nada: el usuario decide cómo recuperar.
      errorCarga = '$e';
    }
    notifyListeners();
  }

  /// Los libros v4 y anteriores llevaban los archivos dentro.
  Future<void> _migrarAdjuntos() => _encolar(() async {
    try {
      final copia = Datos.fromJson(datos.toJson());
      if (await _adjuntos.separar(copia) == 0) return;
      await _escribir(jsonEncode(_envoltura(copia)));
      datos = copia;
    } catch (_) {
      // El libro sigue completo en el formato anterior. Se reintenta al guardar.
    }
  });

  Future<void> _limpiarAdjuntos() => _encolar(() async {
    try {
      final libros = [
        await for (final f in _dir.list())
          if (f is File && f.uri.pathSegments.last.startsWith('tesoreria.json')) f,
        ...await copias(),
      ];
      await _adjuntos.limpiar(libros);
    } catch (_) {
      // Solo ahorra espacio.
    }
  });

  /// El primer libro es el del año en curso. La app no lleva años anteriores a 2027.
  static Datos _libroNuevo() => Datos.inicial(anio: max(2027, DateTime.now().year));

  /// Guarda el primer libro y termina la bienvenida.
  Future<void> empezar(void Function(Datos) preparar) async {
    await operar((d, _) => preparar(d));
    nuevo = false;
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

  String? _sesion;
  bool get conPerfiles => datos.tipo('Perfil').isNotEmpty;
  String get usuario =>
      _sesion ?? (datos.tesorero.trim().isEmpty ? 'Tesorería local' : datos.tesorero);
  String get rol => !conPerfiles
      ? 'Tesorería'
      : datos.tipo('Perfil').where((p) => p['nombre'] == _sesion).firstOrNull?['rol'] ??
            'Bloqueado';
  bool get autorizado => rol == 'Tesorería';

  void salir() {
    _sesion = null;
    _oculta = null;
    notifyListeners();
  }

  /// Tiempo fuera de la app tras el cual se vuelve a pedir la clave del perfil.
  static const esperaSesion = Duration(hours: 1);
  DateTime? _oculta;

  void ocultar([DateTime? ahora]) => _oculta = ahora ?? DateTime.now();

  /// Cierra la sesión si la app estuvo oculta demasiado tiempo. Devuelve true si la cerró.
  bool reanudar([DateTime? ahora]) {
    final desde = _oculta;
    _oculta = null;
    if (_sesion == null || desde == null) return false;
    final fuera = (ahora ?? DateTime.now()).difference(desde);
    // Negativo: se atrasó el reloj mientras la app estaba oculta.
    if (!fuera.isNegative && fuera < esperaSesion) return false;
    salir();
    return true;
  }

  void descartarError() {
    errorGuardado = null;
    notifyListeners();
  }

  Future<void> entrar(String nombre, String clave) async {
    final p = datos.tipo('Perfil').firstWhere((r) => r['nombre'] == nombre);
    try {
      await abrirProtegido(base64Decode(p['prueba']), clave);
    } catch (_) {
      throw StateError(tr('Clave incorrecta'));
    }
    exigir(datos.tipo('Perfil').any((x) => x['id'] == p['id']), tr('Perfil no disponible'));
    _sesion = nombre;
    notifyListeners();
  }

  Future<void> crearPerfil(String nombre, String perfil, String clave) async {
    exigir(
      autorizado && (conPerfiles || perfil == 'Tesorería'),
      tr('Primero cree la cuenta de tesorería'),
    );
    exigir(
      nombre.trim().isNotEmpty &&
          clave.trim().length >= 12 &&
          ['Tesorería', 'Conteo', 'Revisión'].contains(perfil),
      tr('Revise nombre, rol y clave de 12 caracteres'),
    );
    final prueba = await proteger(utf8.encode('ACD'), clave);
    final primero = !conPerfiles;
    await operar((d, u) {
      exigir(
        !d.tipo('Perfil').any((r) => normal(r['nombre']) == normal(nombre)),
        tr('Nombre ya registrado'),
      );
      d.registrar('Perfil', u, {
        'nombre': nombre.trim(),
        'rol': perfil,
        'prueba': base64Encode(prueba),
      });
    });
    if (primero) {
      _sesion = nombre.trim();
      notifyListeners();
    }
  }

  Future<void> registrarConteo(Conteo c, String culto) => _encolar(() async {
    exigir(rol == 'Conteo' || autorizado, tr('Sin permiso de conteo'));
    exigir(
      culto.trim().isNotEmpty &&
          c.fecha.year == datos.activo &&
          c.total > 0 &&
          c.cantidades.values.every((v) => v >= 0) &&
          c.cheques >= 0 &&
          c.transferencia >= 0,
      tr('Revise fecha, culto y montos'),
    );
    final copia = Datos.fromJson(datos.toJson());
    copia.libro.conteos.add(c);
    copia.registrar('Conteo', usuario, {'conteoId': c.id, 'culto': culto});
    await _confirmar(datos, copia, usuario, '');
  });

  Future<void> atender(
    Cita cita,
    String estado, {
    String nota = '',
    DateTime? vence,
    String? titulo,
    int? monto,
    String? archivo,
    String? evidencia,
  }) => _encolar(() async {
    final plan = datos.programas.firstWhere((p) => p['id'] == cita.plan['id']);
    exigir(
      autorizado ||
          rol == 'Conteo' &&
              plan['clase'] == 'Tarea' &&
              plan['responsable'] == usuario &&
              titulo == null &&
              monto == null,
      tr('Actividad no autorizada'),
    );
    final copia = Datos.fromJson(datos.toJson());
    copia.avanzar(
      usuario,
      cita,
      estado,
      nota: nota,
      vence: vence,
      titulo: titulo,
      monto: monto,
      archivo: archivo,
      evidencia: evidencia,
    );
    await _confirmar(datos, copia, usuario, '');
  });

  Future<void> operar(void Function(Datos, String) accion, {String motivo = ''}) =>
      _encolar(() async {
        exigir(autorizado, tr('Solo tesorería puede realizar esta operación'));
        final copia = Datos.fromJson(datos.toJson());
        final autor = usuario;
        accion(copia, autor);
        await _confirmar(datos, copia, autor, motivo);
      });

  Future<void> _confirmar(Datos antes, Datos propuesta, String autor, String motivo) async {
    for (final cierre
        in propuesta.registros
            .skip(antes.registros.length)
            .where((r) => r['tipo'] == 'Cierre' && r['cerrado'] == true)) {
      final fecha = DateTime.parse("${cierre['periodo']}-01");
      final pendientes = propuesta
          .agenda(DateTime(fecha.year, fecha.month + 1, 0))
          .where((c) => c.vence.year == fecha.year && c.plan['bloquea'] == true);
      exigir(pendientes.isEmpty, tr('Complete las tareas obligatorias antes de cerrar el mes'));
    }
    // Antes de comparar: la bitácora debe anotar referencias, no archivos completos.
    await _adjuntos.separar(propuesta);
    verificarCambios(antes, propuesta, autor, motivo);
    propuesta.libro.validarReferencias();
    await _escribir(jsonEncode(_envoltura(propuesta)));
    datos = propuesta;
    errorGuardado = null;
    await _leerLogo();
    notifyListeners();
  }

  // Los formularios anteriores conservan referencias al libro abierto.
  /// Devuelve false si no se guardó; el motivo queda en [errorGuardado].
  Future<bool> cambiar(void Function() accion, {String motivo = ''}) => _encolar(() async {
    final antes = Datos.fromJson(datos.toJson());
    final autor = usuario;
    try {
      exigir(autorizado, tr('Solo tesorería puede realizar esta operación'));
      accion();
      await _confirmar(antes, datos, autor, motivo);
      return true;
    } catch (e) {
      datos = antes;
      errorGuardado = tr('No se guardó: {0}', [mensajeError(e)]);
      notifyListeners();
      return false;
    }
  });

  /// Cada prueba de pantalla tiene su propio reloj: la cola de la anterior nunca avanzaría.
  @visibleForTesting
  void olvidarCola() => _cola = null;

  // La cola continúa incluso después de un error de escritura.
  Future<T> _encolar<T>(Future<T> Function() tarea) {
    final anterior = _cola;
    final resultado = anterior == null ? Future.sync(tarea) : anterior.then((_) => tarea());
    _cola = resultado.then<void>((_) {}, onError: (Object _) {});
    return resultado;
  }

  Future<void> guardarSobre(
    List<Ingreso> nuevos, {
    Set<String> reemplazar = const {},
    Aportante? alDirectorio,
  }) =>
      _encolar(() async {
        exigir(autorizado, tr('Acceso restringido'));
        final copia = Datos.fromJson(datos.toJson());
        // Antes que los sobres: sus códigos también cuentan como ocupados.
        if (alDirectorio != null) copia.guardarAportante(usuario, alDirectorio, nuevo: true);
        final ingresos = copia.libro.ingresos;
        ingresos.removeWhere((i) => reemplazar.contains(i.id));
        ingresos.addAll(nuevos);
        copia.libro.validarReferencias();
        Calculo(copia.libro).fijarReglas();
        verificarCambios(datos, copia, usuario, 'Edición del sobre');
        await _adjuntos.separar(copia);
        await _escribir(jsonEncode(_envoltura(copia)));
        datos.registros
          ..clear()
          ..addAll(copia.registros);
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
    'app': 'tesoreria_acd', // Marca del formato, no el nombre: cambiarla invalida los respaldos.
    'version': 7, // 7: otros destinos de la ofrenda. Una app anterior los repartiría mal.
    'creado': DateTime.now().toIso8601String(),
    'datos': (origen ?? datos).toJson(),
  };

  /// Copia completa, con los adjuntos dentro.
  Future<({Uint8List bytes, int faltan})> prepararRespaldo() async {
    exigir(autorizado, tr('Solo tesorería puede exportar el libro'));
    final r = await _adjuntos.incluir(datos);
    return (
      bytes: Uint8List.fromList(utf8.encode(jsonEncode(_envoltura(r.datos)))),
      faltan: r.faltan,
    );
  }

  Future<Uint8List> bytesRespaldo() async => (await prepararRespaldo()).bytes;

  Uint8List _bytesLocales() => Uint8List.fromList(utf8.encode(jsonEncode(_envoltura())));

  String nombreRespaldo() => 'Respaldo_Tesoreria_${fechaIso(DateTime.now())}.json';

  /// Valida un archivo de respaldo sin modificar nada.
  static Datos leerRespaldo(List<int> bytes) {
    final j = jsonDecode(utf8.decode(bytes));
    if (j is! Map || j['app'] != 'tesoreria_acd' || j['datos'] is! Map) {
      throw FormatException(tr('Este archivo no es un respaldo de Tesorería.'));
    }
    final version = j['version'];
    if (version is! int || version < 1 || version > 7) {
      throw FormatException(tr('El respaldo es de una versión más nueva de la app.'));
    }
    final cuerpo = Map<String, dynamic>.from(j['datos'] as Map);
    if (version >= 3 && cuerpo['registros'] is! List)
      throw FormatException(tr('Faltan los expedientes'));
    final datos = Datos.fromJson(cuerpo);
    validarGestion(datos);
    for (final p in datos.programas) {
      validarPlan(p);
    }
    for (final libro in datos.libros.values) {
      libro.validarReferencias();
      Calculo(libro).fijarReglas();
    }
    return datos;
  }

  Future<void> restaurar(Datos nuevos) => _encolar(() async {
    if (listo) exigir(autorizado, tr('Acceso restringido'));
    final validado = leerRespaldo(utf8.encode(jsonEncode(_envoltura(nuevos))));
    await _adjuntos.separar(validado);
    if (listo) {
      await _copias.create(recursive: true);
      await File(
        '${_copias.path}/antes_de_restaurar.json',
      ).writeAsBytes(_bytesLocales(), flush: true);
    }
    await _escribir(jsonEncode(_envoltura(validado)), restaurando: true);
    _sesion = null;
    datos = validado;
    nuevo = false;
    listo = true;
    errorCarga = null;
    errorGuardado = null;
    await _leerLogo();
    _ajustarMes();
    notifyListeners();
  });

  /// Deja la tesorería como recién instalada. Solo borra archivos que creó la app.
  Future<void> eliminarTodo() => _encolar(() async {
    exigir(autorizado, tr('Solo tesorería puede eliminar los datos'));
    for (final f in await copias()) {
      if (RegExp(r'^(auto_.*|antes_de_restaurar)\.json$').hasMatch(_nombre(f))) await f.delete();
    }
    await _adjuntos.eliminar();
    // El libro va al final: si algo falla antes, los registros siguen ahí.
    final libros = [
      await for (final f in _dir.list())
        if (f is File && _nombre(f).startsWith('tesoreria.json')) f,
    ]..sort((a, b) => _nombre(b).compareTo(_nombre(a)));
    for (final f in libros) {
      await f.delete();
    }
    datos = _libroNuevo();
    nuevo = true;
    _sesion = null;
    _oculta = null;
    errorGuardado = null;
    await _leerLogo();
    _ajustarMes();
    notifyListeners();
  });

  Future<void> marcarRespaldo() => cambiar(() => datos.ultimoRespaldo = DateTime.now());

  Future<void> _copia(String nombre) async {
    try {
      await _copias.create(recursive: true);
      await File('${_copias.path}/$nombre.json').writeAsBytes(_bytesLocales(), flush: true);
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
            ? tr('Copia anterior al último cambio')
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
