// Directorio de aportantes. Se guarda como registros: el último de cada código es el vigente.
import 'gestion.dart';
import 'modelos.dart';

class Aportante {
  const Aportante(this.codigo, this.nombre, {this.activo = true});
  final String codigo;
  final String nombre;
  final bool activo;
}

String _clave(String codigo) => normal(codigo);

extension Directorio on Datos {
  /// Une el directorio guardado con los códigos que ya estaban en los sobres.
  List<Aportante> get aportantes {
    final mapa = <String, Aportante>{};
    final anios = libros.keys.toList()..sort();
    for (final a in anios) {
      for (final i in libros[a]!.ingresos) {
        if (i.personaId.isEmpty || i.aportante.trim().isEmpty) continue;
        mapa[_clave(i.personaId)] = Aportante(i.personaId, i.aportante.trim());
      }
    }
    for (final r in tipo('Aportante')) {
      mapa[_clave(r['codigo'])] = Aportante(r['codigo'], r['nombre'], activo: r['activo'] != false);
    }
    return mapa.values.toList()..sort((a, b) => normal(a.nombre).compareTo(normal(b.nombre)));
  }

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
    exigir(codigo.isNotEmpty && nombre.isNotEmpty, 'Indique el nombre y el código');
    final previo = aportante(codigo);
    exigir(!nuevo || previo == null, 'El código $codigo ya pertenece a ${previo?.nombre}');
    registrar('Aportante', usuario, {
      'codigo': previo?.codigo ?? codigo,
      'nombre': nombre,
      'activo': a.activo,
      if (previo != null) 'anterior': previo.nombre,
    });
  }

  /// Nombre para el estado individual. Los nombres anteriores del directorio son de la misma
  /// persona; cualquier otro indica un código compartido por error.
  String nombreDeEstado(String codigo, List<Ingreso> filas) {
    final usados = {for (final i in filas) normal(i.aportante)};
    exigir(usados.isNotEmpty, 'Sin aportes en el período');
    final conocidos = {
      for (final r in tipo('Aportante'))
        if (_clave(r['codigo']) == _clave(codigo))
          for (final n in [r['nombre'], r['anterior']])
            if (n is String) normal(n),
    };
    exigir(
      usados.length == 1 || usados.every(conocidos.contains),
      'Hay nombres distintos bajo el mismo código. Revise los sobres',
    );
    return usados.every(conocidos.contains) ? aportante(codigo)!.nombre : filas.first.aportante;
  }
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
