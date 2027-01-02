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
import 'formato.dart';
import 'idioma.dart';
import 'modelos.dart';
import 'gestion.dart';
import 'agenda.dart';
import 'intentos.dart';
import 'permisos.dart';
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
  Almacen({Directory? directorio, DateTime Function()? reloj})
    : _directorio = directorio,
      _ahora = reloj ?? DateTime.now;
  final Directory? _directorio;
  final DateTime Function() _ahora;

  late Datos datos;
  late Directory _dir;
  late Intentos _intentos;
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
      _intentos = Intentos(File('${_dir.path}/intentos.json'));
      await _intentos.cargar();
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

  String? _sesion; // id del perfil: el nombre se puede cambiar
  Iterable<Ficha> get perfiles => datos.tipo('Perfil');
  bool get conPerfiles => perfiles.isNotEmpty;

  /// El perfil que entró.
  Ficha? get perfil =>
      _sesion == null ? null : perfiles.where((p) => p['id'] == _sesion).firstOrNull;
  String get usuario =>
      perfil?['nombre'] ?? (datos.tesorero.trim().isEmpty ? 'Tesorería local' : datos.tesorero);
  String get rol => !conPerfiles ? rolTesorero : perfil?['rol'] ?? 'Bloqueado';

  bool puede(Permiso p) => permisosDeRol[rol]?.contains(p) ?? false;
  void exigirPermiso(Permiso p) => exigir(puede(p), tr('Su perfil no tiene permiso para esto'));

  void salir() {
    _sesion = null;
    _oculta = null;
    notifyListeners();
  }

  DateTime? _oculta;

  void ocultar([DateTime? ahora]) => _oculta = ahora ?? DateTime.now();

  /// Cierra la sesión si la app estuvo oculta [espera] o más. Devuelve true si la cerró.
  bool reanudar(Duration espera, [DateTime? ahora]) {
    final desde = _oculta;
    _oculta = null;
    if (_sesion == null || desde == null) return false;
    final fuera = (ahora ?? DateTime.now()).difference(desde);
    // Negativo: se atrasó el reloj mientras la app estaba oculta.
    if (!fuera.isNegative && fuera < espera) return false;
    salir();
    return true;
  }

  void descartarError() {
    errorGuardado = null;
    notifyListeners();
  }

  /// Entra sin comprobar la clave, que es lenta a propósito.
  @visibleForTesting
  void abrirSesionDePrueba(String id) => _sesion = id;

  bool _comprobando = false;

  /// Lo que falta para volver a probar la clave de un perfil.
  Duration esperaDe(Ficha perfil) => _intentos.falta(perfil['id'], _ahora());

  Future<void> _verificar(Ficha p, String clave) async {
    exigir(!_comprobando, tr('Espere un momento'));
    _comprobando = true;
    try {
      final falta = esperaDe(p);
      exigir(falta == Duration.zero, tr('Demasiados intentos. Espere {0}.', [minutosYSegundos(falta)]));
      await _intentos.anotar(p['id'], _ahora());
      try {
        await abrirProtegido(base64Decode(p['prueba']), clave);
      } catch (_) {
        throw StateError(p['pin'] == true ? tr('PIN incorrecto') : tr('Clave incorrecta'));
      }
      await _intentos.olvidar(p['id']);
    } finally {
      _comprobando = false;
    }
  }

  Future<void> entrar(String nombre, String clave) async {
    final p = perfiles.firstWhere((r) => r['nombre'] == nombre);
    await _verificar(p, clave);
    exigir(perfiles.any((x) => x['id'] == p['id']), tr('Perfil no disponible'));
    _sesion = p['id'];
    _oculta = null;
    notifyListeners();
  }

  static final _formaPin = RegExp(r'^\d{4}$');

  static void _exigirForma(String pin) =>
      exigir(_formaPin.hasMatch(pin), tr('El PIN tiene 4 dígitos'));

  /// Lo que se guarda en lugar del PIN. La clave del respaldo es otra, y más larga.
  Future<Ficha> _guardarPin(String pin) async {
    _exigirForma(pin);
    return {'prueba': base64Encode(await proteger(utf8.encode('ACD'), pin)), 'pin': true};
  }

  /// Un cambio de acceso ya comprobado por quien llama.
  Future<void> _cambiarAcceso(String autor, void Function(Datos) cambio) async {
    final copia = Datos.fromJson(datos.toJson());
    cambio(copia);
    exigir(
      copia.tipo('Perfil').any((p) => p['rol'] == rolTesorero),
      tr('Debe quedar al menos un tesorero'),
    );
    await _confirmar(datos, copia, autor, '', comprobado: true);
  }

  static void _anotarAcceso(Datos d, String autor, String accion, Ficha perfil, [String? antes]) =>
      d.registrar('Acceso', autor, {
        'accion': accion,
        'perfil': perfil['nombre'],
        'rol': perfil['rol'],
        if (antes != null && antes != perfil['nombre']) 'anterior': antes,
      });

  Future<void> crearPerfil(String nombre, String rol, String pin) async {
    exigirPermiso(Permiso.administrar);
    final guardado = await _guardarPin(pin);
    await _encolar(() async {
      exigirPermiso(Permiso.administrar);
      exigir(conPerfiles || rol == rolTesorero, tr('Cree primero el perfil del tesorero'));
      final autor = usuario, primero = !conPerfiles;
      late final Ficha nuevo;
      await _cambiarAcceso(autor, (d) {
        _validarPerfil(d, nombre, rol);
        nuevo = d.registrar('Perfil', autor, {'nombre': nombre.trim(), 'rol': rol, ...guardado});
        _anotarAcceso(d, autor, 'Perfil creado', nuevo);
      });
      if (primero) {
        _sesion = nuevo['id'];
        notifyListeners();
      }
    });
  }

  static void _validarPerfil(Datos d, String nombre, String rol, {String? id}) {
    exigir(nombre.trim().isNotEmpty, tr('Escriba el nombre'));
    exigir(permisosDeRol.containsKey(rol), tr('Elija un rol'));
    // «Tesorería» es el responsable común de la agenda.
    exigir(
      normal(nombre) != normal(rolTesorero) &&
          !d.tipo('Perfil').any((r) => r['id'] != id && normal(r['nombre']) == normal(nombre)),
      tr('Nombre ya registrado'),
    );
  }

  /// Cambia el nombre, el rol o el PIN de un perfil. Las tareas siguen a la persona.
  Future<void> editarPerfil(String id, {required String nombre, required String rol, String? pin}) async {
    exigirPermiso(Permiso.administrar);
    final guardado = pin == null ? null : await _guardarPin(pin);
    await _encolar(() async {
      exigirPermiso(Permiso.administrar);
      final autor = usuario;
      await _cambiarAcceso(autor, (d) {
        final p = d.tipo('Perfil').firstWhere((r) => r['id'] == id);
        _validarPerfil(d, nombre, rol, id: id);
        final String antes = p['nombre'], rolAntes = p['rol'];
        p
          ..['nombre'] = nombre.trim()
          ..['rol'] = rol;
        _pasarTareas(d, antes, p['nombre']);
        if (antes != p['nombre'] || rolAntes != rol) {
          _anotarAcceso(d, autor, 'Perfil editado', p, antes);
        }
        if (guardado != null) {
          p.addAll(guardado);
          _anotarAcceso(d, autor, 'PIN nuevo', p);
        }
      });
      if (guardado != null) await _intentos.olvidar(id);
    });
  }

  static void _pasarTareas(Datos d, String de, String a) {
    for (final t in d.programas) {
      if (t['responsable'] == de) t['responsable'] = a;
    }
  }

  /// La bitácora conserva el nombre. Sus tareas pasan a Tesorería.
  Future<void> eliminarPerfil(String id) => _encolar(() async {
    exigirPermiso(Permiso.administrar);
    final autor = usuario;
    await _cambiarAcceso(autor, (d) {
      final p = d.tipo('Perfil').firstWhere((r) => r['id'] == id);
      _pasarTareas(d, p['nombre'], rolTesorero);
      _anotarAcceso(d, autor, 'Perfil eliminado', p);
      d.registros.removeWhere((r) => r['id'] == id);
    });
    await _intentos.olvidar(id);
    if (_sesion == id) salir();
  });

  /// Comprueba la clave de quien tiene la sesión abierta, con el mismo límite de intentos.
  Future<void> comprobarMiClave(String clave) => _verificar(perfil!, clave);

  /// Cualquier rol puede cambiar su propio PIN.
  Future<void> cambiarMiPin(String actual, String nuevo) async {
    final id = perfil!['id'];
    _exigirForma(nuevo);
    await _verificar(perfil!, actual);
    final guardado = await _guardarPin(nuevo);
    await _encolar(() async {
      exigir(_sesion == id, tr('Perfil no disponible'));
      await _ponerPin(id, guardado, 'PIN nuevo');
    });
  }

  Future<void> _ponerPin(String id, Ficha guardado, String accion) async {
    final autor = perfiles.firstWhere((p) => p['id'] == id)['nombre'] as String;
    await _cambiarAcceso(autor, (d) {
      final p = d.tipo('Perfil').firstWhere((r) => r['id'] == id)..addAll(guardado);
      _anotarAcceso(d, autor, accion, p);
    });
    await _intentos.olvidar(id);
  }

  /// Solo el único tesorero recupera su acceso con el bloqueo del dispositivo.
  bool puedeRestablecer(Ficha p) =>
      p['rol'] == rolTesorero && perfiles.where((x) => x['rol'] == rolTesorero).length == 1;

  /// [identidad] pide la huella o el PIN del dispositivo. Devuelve false si no se confirmó.
  Future<bool> restablecerPin(String id, String pin, Future<bool> Function() identidad) async {
    bool permitido() => perfiles.any((p) => p['id'] == id && puedeRestablecer(p));
    exigir(permitido(), tr('Pida un PIN nuevo a otro tesorero'));
    final guardado = await _guardarPin(pin);
    if (!await identidad()) return false;
    await _encolar(() async {
      exigir(permitido(), tr('Pida un PIN nuevo a otro tesorero'));
      await _ponerPin(id, guardado, 'PIN restablecido con el bloqueo del dispositivo');
    });
    return true;
  }

  /// Quien solo consulta también puede exportar, pero queda anotado.
  Future<void> anotarExportacion(String archivo) => _encolar(() async {
    exigirPermiso(Permiso.exportar);
    if (puede(Permiso.registrar)) return;
    final autor = usuario;
    final copia = Datos.fromJson(datos.toJson())..registrar('Exportación', autor, {'archivo': archivo});
    await _confirmar(datos, copia, autor, '');
  });

  Future<void> registrarConteo(Conteo c, String culto) => _encolar(() async {
    exigirPermiso(Permiso.contar);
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
    await _confirmar(datos, copia, usuario, '', comprobado: true);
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
      puede(Permiso.registrar) ||
          puede(Permiso.contar) &&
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
    await _confirmar(datos, copia, usuario, '', comprobado: true);
  });

  Future<void> operar(void Function(Datos, String) accion, {String motivo = ''}) =>
      _encolar(() async {
        exigirPermiso(Permiso.ver);
        final copia = Datos.fromJson(datos.toJson());
        final autor = usuario;
        accion(copia, autor);
        await _confirmar(datos, copia, autor, motivo);
      });

  /// Compara los dos libros: así ninguna pantalla puede saltarse los permisos.
  void _comprobarPermisos(Datos antes, Datos propuesta) {
    final tengo = permisosDeRol[rol] ?? const {};
    if (tengo.length == Permiso.values.length) return;
    permisosNecesarios(antes, propuesta).forEach(exigirPermiso);
  }

  /// [comprobado] si quien llama ya revisó el permiso de una acción que otros roles no tienen.
  Future<void> _confirmar(
    Datos antes,
    Datos propuesta,
    String autor,
    String motivo, {
    bool comprobado = false,
  }) async {
    if (!comprobado) _comprobarPermisos(antes, propuesta);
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
      exigirPermiso(Permiso.ver);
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
        exigirPermiso(Permiso.registrar);
        final copia = Datos.fromJson(datos.toJson());
        // Antes que los sobres: sus códigos también cuentan como ocupados.
        if (alDirectorio != null) copia.guardarAportante(usuario, alDirectorio, nuevo: true);
        final ingresos = copia.libro.ingresos;
        ingresos.removeWhere((i) => reemplazar.contains(i.id));
        ingresos.addAll(nuevos);
        copia.libro.validarReferencias();
        Calculo(copia.libro).fijarReglas();
        _comprobarPermisos(datos, copia);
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
    exigirPermiso(Permiso.administrar);
    final r = await _adjuntos.incluir(datos);
    return (
      bytes: Uint8List.fromList(utf8.encode(jsonEncode(_envoltura(r.datos)))),
      faltan: r.faltan,
    );
  }

  Future<Uint8List> bytesRespaldo() async => (await prepararRespaldo()).bytes;

  Uint8List _bytesLocales() => Uint8List.fromList(utf8.encode(jsonEncode(_envoltura())));

  String nombreRespaldo() => 
      'Respaldo_Tesoreria_${fechaIso(DateTime.now())}.$extensionRespaldo';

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
    if (listo) exigirPermiso(Permiso.administrar);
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
    exigirPermiso(Permiso.administrar);
    for (final f in await copias()) {
      if (RegExp(r'^(auto_.*|antes_de_restaurar)\.json$').hasMatch(_nombre(f))) await f.delete();
    }
    await _adjuntos.eliminar();
    await _intentos.eliminar();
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
