// Directorio de aportantes. Se guarda como registros: el último de cada código es el vigente.
import 'gestion.dart';
import 'idioma.dart';
import 'modelos.dart';

class Aportante {
  const Aportante(
    this.codigo,
    this.nombre, {
    this.apellido = '',
    this.activo = true,
    this.miembro = true,
    this.registro,
  });

  /// Une el nombre y el apellido escritos por separado.
  factory Aportante.partes(String codigo, String nombres, String apellido, {
    bool activo = true,
    bool miembro = true,
  }) {
    final a = _limpio(apellido);
    return Aportante(
      codigo,
      _limpio('$nombres $a'),
      apellido: a,
      activo: activo,
      miembro: miembro,
    );
  }
  final String codigo;
  final String nombre; // completo, como sale en los sobres
  final String apellido; // final de [nombre]; '' si no se ha separado
  final bool activo; // si no, no se sugiere al registrar un sobre
  final bool miembro; // si no, es visita
  final DateTime? registro; // desde cuándo está en el directorio

  String get nombres =>
      apellido.isEmpty ? nombre : nombre.substring(0, nombre.length - apellido.length).trim();

  /// «Ruiz, Ana», para las listas por apellido.
  String get porApellido => apellido.isEmpty || nombres.isEmpty ? nombre : '$apellido, $nombres';

  Aportante con({bool? activo, bool? miembro, String? apellido}) => Aportante(
    codigo,
    nombre,
    apellido: apellido ?? this.apellido,
    activo: activo ?? this.activo,
    miembro: miembro ?? this.miembro,
    registro: registro,
  );
}

String _limpio(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Propone dónde termina el nombre y empieza el apellido. Es una suposición: la persona la confirma.
/// «Juan de la Cruz» es Juan + de la Cruz; con tres partes, las dos últimas son apellidos.
(String nombres, String apellido) dividirNombre(String completo) {
  final partes = <String>[];
  var enlace = '';
  for (final p in _limpio(completo).split(' ')) {
    if (partes.isNotEmpty && const {'de', 'del', 'la', 'las', 'los', 'y'}.contains(p.toLowerCase())) {
      enlace += '$p ';
    } else {
      partes.add('$enlace$p');
      enlace = '';
    }
  }
  if (enlace.isNotEmpty) partes.last += ' ${enlace.trim()}';
  final n = partes.length < 2 ? partes.length : (partes.length > 3 ? 2 : 1);
  return (partes.take(n).join(' '), partes.skip(n).join(' '));
}

enum OrdenDirectorio { nombre, apellido, codigo, fecha }

List<Aportante> ordenarAportantes(List<Aportante> lista, OrdenDirectorio orden) {
  int porNombre(Aportante a, Aportante b) => sinAcentos(a.nombre).compareTo(sinAcentos(b.nombre));
  int numero(Aportante a) => int.tryParse(a.codigo.replaceAll(RegExp(r'\D'), '')) ?? 1 << 40;
  int comparar(Aportante a, Aportante b) => switch (orden) {
    OrdenDirectorio.nombre => 0,
    // Sin apellido van al final, y los más recientes primero.
    OrdenDirectorio.apellido =>
      a.apellido.isEmpty != b.apellido.isEmpty
          ? (a.apellido.isEmpty ? 1 : -1)
          : sinAcentos(a.apellido).compareTo(sinAcentos(b.apellido)),
    OrdenDirectorio.codigo => numero(a).compareTo(numero(b)),
    OrdenDirectorio.fecha => (b.registro ?? DateTime(0)).compareTo(a.registro ?? DateTime(0)),
  };
  return [...lista]..sort((a, b) {
    final c = comparar(a, b);
    return c != 0 ? c : porNombre(a, b);
  });
}

String _clave(String codigo) => normal(codigo);

extension Directorio on Datos {
  /// Une el directorio guardado con los códigos que ya estaban en los sobres.
  List<Aportante> get aportantes {
    final mapa = <String, Aportante>{};
    final sobres = <String, DateTime>{}, altas = <String, DateTime>{}, cambios = <String, DateTime>{};
    final anios = libros.keys.toList()..sort();
    for (final a in anios) {
      for (final i in libros[a]!.ingresos) {
        if (i.personaId.isEmpty || i.aportante.trim().isEmpty) continue;
        final k = _clave(i.personaId);
        mapa[k] = Aportante(i.personaId, i.aportante.trim());
        if (sobres[k]?.isAfter(i.fecha) ?? true) sobres[k] = i.fecha;
      }
    }
    for (final r in tipo('Aportante')) {
      final k = _clave(r['codigo']);
      final nombre = r['nombre'] as String, apellido = r['apellido'];
      final cuando = DateTime.tryParse('${r['instante']}');
      // Con «anterior» ya existía: es un cambio, no su registro.
      if (cuando != null) (r['anterior'] == null ? altas : cambios).putIfAbsent(k, () => cuando);
      mapa[k] = Aportante(
        r['codigo'],
        nombre,
        apellido: apellido is String && nombre.endsWith(apellido) ? apellido : '',
        activo: r['activo'] != false,
        miembro: r['miembro'] != false,
      );
    }
    return [
      for (final MapEntry(key: k, value: a) in mapa.entries)
        Aportante(
          a.codigo,
          a.nombre,
          apellido: a.apellido,
          activo: a.activo,
          miembro: a.miembro,
          registro: altas[k] ?? sobres[k] ?? cambios[k],
        ),
    ]..sort((a, b) => normal(a.nombre).compareTo(normal(b.nombre)));
  }

  /// Todos los nombres ya escritos en los sobres, con código o sin él.
  List<Aportante> get nombresAportantes {
    final directorio = aportantes;
    // Quien está inactivo tampoco aparece por sus sobres sin código.
    final conocidos = {for (final a in directorio) normal(a.nombre)};
    return [
      ...directorio.where((a) => a.activo),
      ..._unicos([
        for (final l in _librosEnOrden)
          for (final i in l.ingresos)
            if (i.personaId.isEmpty) i.aportante,
      ]).where((a) => !conocidos.contains(normal(a.nombre)) && sinAcentos(a.nombre) != 'anonimo'),
    ]..sort((a, b) => normal(a.nombre).compareTo(normal(b.nombre)));
  }

  List<Aportante> get nombresBeneficiarios => _unicos([
    for (final l in _librosEnOrden)
      for (final e in l.egresos) e.beneficiario,
    for (final s in tipo('Solicitud')) '${s['beneficiario'] ?? ''}',
  ]);

  List<Libro> get _librosEnOrden => [for (final a in libros.keys.toList()..sort()) libros[a]!];

  Aportante? aportante(String codigo) =>
      aportantes.where((a) => _clave(a.codigo) == _clave(codigo)).firstOrNull;

  /// A001, A002… sin reutilizar un código existente.
  String siguienteCodigo() {
    var mayor = 0;
    for (final a in aportantes) {
      final n = int.tryParse(RegExp(r'^[Aa](\d{1,9})$').firstMatch(a.codigo)?.group(1) ?? '') ?? 0;
      if (n > mayor) mayor = n;
    }
    return 'A${(mayor + 1).toString().padLeft(3, '0')}';
  }

  void guardarAportante(String usuario, Aportante a, {bool nuevo = false}) {
    final codigo = a.codigo.trim(), nombre = a.nombre.trim();
    exigir(codigo.isNotEmpty && nombre.isNotEmpty, tr('Indique el nombre y el código'));
    final previo = aportante(codigo);
    exigir(!nuevo || previo == null, tr('El código {0} ya pertenece a {1}', [codigo, previo?.nombre]));
    registrar('Aportante', usuario, {
      'codigo': previo?.codigo ?? codigo,
      'nombre': nombre,
      if (a.apellido.isNotEmpty && nombre.endsWith(a.apellido)) 'apellido': a.apellido,
      'activo': a.activo,
      'miembro': a.miembro,
      if (previo != null) 'anterior': previo.nombre,
    });
  }

  /// Agrega varias personas de una vez. Sin código, o con uno ocupado, reciben el siguiente.
  void guardarAportantes(String usuario, List<Aportante> nuevos) {
    final ocupados = {for (final a in aportantes) _clave(a.codigo)};
    final pedidos = {for (final a in nuevos) _clave(a.codigo)};
    var siguiente = int.parse(siguienteCodigo().substring(1));
    for (final a in nuevos) {
      exigir(a.nombre.trim().isNotEmpty, tr('Indique el nombre y el código'));
      var codigo = a.codigo.trim();
      if (codigo.isEmpty || !ocupados.add(_clave(codigo))) {
        do {
          codigo = 'A${(siguiente++).toString().padLeft(3, '0')}';
        } while (pedidos.contains(_clave(codigo)) || !ocupados.add(_clave(codigo)));
      }
      registrar('Aportante', usuario, {
        'codigo': codigo,
        'nombre': a.nombre,
        if (a.apellido.isNotEmpty) 'apellido': a.apellido,
        'activo': true,
        'miembro': a.miembro,
      });
    }
  }

  /// Quienes firman entran al directorio. Si ya están, no se repiten; si cambian, los anteriores siguen.
  void anotarFirmantes(String usuario) {
    for (final n in [tesorero, anciano]) {
      final nombre = _limpio(n);
      if (nombre.isEmpty || aportantes.any((a) => sinAcentos(a.nombre) == sinAcentos(nombre))) continue;
      guardarAportante(usuario, Aportante(siguienteCodigo(), nombre), nuevo: true);
    }
  }

  /// Nombre para el estado individual. Los nombres anteriores del directorio son de la misma
  /// persona; cualquier otro indica un código compartido por error.
  String nombreDeEstado(String codigo, List<Ingreso> filas) {
    final usados = {for (final i in filas) normal(i.aportante)};
    exigir(usados.isNotEmpty, tr('Sin aportes en el período'));
    final conocidos = {
      for (final r in tipo('Aportante'))
        if (_clave(r['codigo']) == _clave(codigo))
          for (final n in [r['nombre'], r['anterior']])
            if (n is String) normal(n),
    };
    exigir(
      usados.length == 1 || usados.every(conocidos.contains),
      tr('Hay nombres distintos bajo el mismo código. Revise los sobres'),
    );
    return usados.every(conocidos.contains) ? aportante(codigo)!.nombre : filas.first.aportante;
  }
}

/// Un nombre por persona. Si cambia la escritura, queda la más reciente.
List<Aportante> _unicos(Iterable<String> nombres) {
  final mapa = <String, Aportante>{
    for (final n in nombres)
      if (n.trim().isNotEmpty) normal(n): Aportante('', n.trim()),
  };
  return mapa.values.toList()..sort((a, b) => normal(a.nombre).compareTo(normal(b.nombre)));
}

/// Coincidencias por nombre o código, sin distinguir mayúsculas ni acentos.
List<Aportante> buscarAportantes(List<Aportante> lista, String texto) {
  final palabras = sinAcentos(texto).split(' ').where((p) => p.isNotEmpty);
  return [
    for (final a in lista)
      if (palabras.every(sinAcentos('${a.nombre} ${a.codigo}').contains)) a,
  ];
}

String sinAcentos(String s) {
  const con = 'áéíóúüàèìòùâêîôûäëïöñç', sin = 'aeiouuaeiouaeiouaeionc';
  return normal(s).split('').map((c) {
    final i = con.indexOf(c);
    return i < 0 ? c : sin[i];
  }).join();
}
