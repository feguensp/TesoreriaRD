// Qué puede hacer cada rol. Las pantallas lo consultan y el almacén lo comprueba al guardar.
import 'dart:convert';

import 'gestion.dart';
import 'idioma.dart';
import 'modelos.dart';

enum Permiso {
  /// Ver saldos, movimientos, aportes e informes.
  ver,
  exportar,

  /// Sobres, gastos, traslados, conteos, bancos, directorio y agenda.
  registrar,

  /// Solo el conteo del culto y las tareas propias.
  contar,
  anular,

  /// Cerrar o reabrir meses.
  cerrar,

  /// Reglas del libro y datos de la iglesia.
  reglas,

  /// Perfiles, respaldo, restauración y eliminar datos.
  administrar,
}

/// Valores que se guardan en el perfil. El primero es el del tesorero, con el nombre de la 1.0.0.
const rolTesorero = 'Tesorería';
const _consulta = {Permiso.ver, Permiso.exportar};
final Map<String, Set<Permiso>> permisosDeRol = {
  rolTesorero: Permiso.values.toSet(),
  'Asistente': {..._consulta, Permiso.registrar, Permiso.contar},
  'Primer anciano': _consulta,
  'Mayordomía': _consulta,
  'Pastor': _consulta,
  'Auditor': _consulta,
  'Conteo': {Permiso.contar},
  'Revisión': const {},
};

({String nombre, String nota}) describirRol(String rol) => switch (rol) {
  rolTesorero => (nombre: tr('Tesorero'), nota: tr('Acceso completo')),
  'Asistente' => (
    nombre: tr('Asistente de tesorería'),
    nota: tr('Registra y exporta. No anula, no cierra meses ni cambia reglas'),
  ),
  'Primer anciano' => (nombre: tr('Primer anciano'), nota: tr('Ve y exporta todo, sin cambiar nada')),
  'Mayordomía' => (
    nombre: tr('Director de Mayordomía'),
    nota: tr('Ve y exporta todo, sin cambiar nada'),
  ),
  'Pastor' => (nombre: tr('Pastor'), nota: tr('Ve y exporta todo, sin cambiar nada')),
  'Auditor' => (nombre: tr('Auditor'), nota: tr('Ve y exporta todo, sin cambiar nada')),
  'Conteo' => (nombre: tr('Conteo'), nota: tr('Solo cuenta los cultos y ve sus tareas')),
  'Revisión' => (nombre: tr('Revisión'), nota: tr('Solo ve totales, sin aportes por persona')),
  _ => (nombre: rol, nota: ''),
};

const _deReglas = [
  'cuentas', 'departamentos', 'categorias', 'conceptos', 'tasaImpuesto', 'pendienteAnterior', //
];

/// Lo que hace falta para pasar de un libro a otro. Mira los datos, no la pantalla que los cambió.
Set<Permiso> permisosNecesarios(Datos antes, Datos despues) {
  final hacen = <Permiso>{};
  bool igual(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);

  final a = antes.toJson(), b = despues.toJson();
  for (final k in {...a.keys, ...b.keys}) {
    switch (k) {
      case 'libros' || 'registros':
        break; // Se miran abajo.
      case 'activo':
        break; // Consultar otro año no cambia el libro.
      case 'ultimoRespaldo':
        if (!igual(a[k], b[k])) hacen.add(Permiso.administrar);
      default:
        if (!igual(a[k], b[k])) hacen.add(Permiso.reglas);
    }
  }

  if (antes.libros.keys.any((x) => !despues.libros.containsKey(x))) hacen.add(Permiso.administrar);
  for (final nuevo in despues.libros.values) {
    final viejo = antes.libros[nuevo.anio];
    if (viejo == null) {
      hacen.add(Permiso.reglas);
      continue;
    }
    final x = viejo.toJson(), y = nuevo.toJson();
    for (final k in {...x.keys, ...y.keys}) {
      if (igual(x[k], y[k])) continue;
      hacen.add(_deReglas.contains(k) ? Permiso.reglas : Permiso.registrar);
      if (!movimientos.contains(k)) continue;
      final quedan = {for (final f in y[k]) f['id']};
      if (k != 'ingresos') {
        if ((x[k] as List).any((f) => !quedan.contains(f['id']))) hacen.add(Permiso.anular);
        continue;
      }
      // Quitar una línea es editar el sobre; quitar todas es anularlo.
      final sobres = {for (final f in y[k]) f['sobreId']};
      if (viejo.ingresos.any(
        (i) =>
            !quedan.contains(i.id) &&
            !(i.sobreId.isNotEmpty && sobres.contains(i.sobreId)) &&
            !viejo.lineasSobre(i).any((o) => quedan.contains(o.id)),
      )) {
        hacen.add(Permiso.anular);
      }
    }
  }

  final previos = {for (final r in antes.registros) r['id']: r};
  for (final r in despues.registros) {
    final previo = previos.remove(r['id']);
    if (previo != null) {
      if (!igual(previo, r)) hacen.add(Permiso.administrar);
      continue;
    }
    hacen.add(switch (r['tipo']) {
      'Cierre' => Permiso.cerrar,
      'Perfil' || 'Acceso' => Permiso.administrar,
      'Exportación' => Permiso.exportar,
      _ => Permiso.registrar,
    });
  }
  if (previos.isNotEmpty) hacen.add(Permiso.administrar);
  return hacen;
}
