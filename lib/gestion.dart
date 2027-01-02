import 'dart:convert';
import 'adjuntos.dart';
import 'contabilidad.dart';
import 'idioma.dart';
import 'modelos.dart';
import 'permisos.dart';

typedef Ficha = Map<String, dynamic>;

void exigir(bool ok, String mensaje) {
  if (!ok) throw StateError(mensaje);
}

/// Texto para el usuario, sin el prefijo técnico de la excepción.
String mensajeError(Object e) => switch (e) {
  StateError(:final message) => message,
  FormatException(:final message) => message,
  _ => '$e',
};

String periodoId(int anio, int mes) => '$anio-${mes.toString().padLeft(2, '0')}';
String normal(String valor) => valor.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

extension Gestion on Datos {
  Iterable<Ficha> tipo(String clase) => registros.where((r) => r['tipo'] == clase);
  Iterable<Ficha> delAnio(String clase) => tipo(clase).where((r) => r['anio'] == activo);
  Ficha registrar(String clase, String usuario, Ficha campos) {
    final r = <String, dynamic>{
      ...campos,
      'tipo': clase,
      'id': nuevoId(),
      'anio': activo,
      'usuario': usuario,
      'instante': DateTime.now().toIso8601String(),
    };
    registros.add(r);
    return r;
  }

  bool cerrado(String periodo) =>
      tipo('Cierre').where((r) => r['periodo'] == periodo).lastOrNull?['cerrado'] == true;
  void cierre(String usuario, int mes, {String motivo = '', String informe = ''}) {
    final p = periodoId(activo, mes);
    final abrir = cerrado(p);
    exigir(
      abrir ? motivo.trim().isNotEmpty : informe.isNotEmpty,
      abrir ? tr('Indique el motivo') : tr('Falta el informe'),
    );
    exigir(abrir || Calculo(libro).resumen(mes).cuadrado, tr('Revise el cuadre antes del cierre'));
    registrar('Cierre', usuario, {
      'periodo': p,
      'cerrado': !abrir,
      'motivo': motivo,
      'informe': informe,
    });
  }

  Set<String> get asignadas =>
      delAnio('Lote').expand((r) => (r['lineas'] as List).cast<String>()).toSet();
  Ficha confirmarLote(
    String usuario,
    Conteo conteo,
    String culto,
    String uno,
    String dos,
    Set<String> ids,
  ) {
    exigir(
      culto.trim().isNotEmpty &&
          uno.trim().isNotEmpty &&
          dos.trim().isNotEmpty &&
          normal(uno) != normal(dos),
      tr('Indique culto y dos responsables distintos'),
    );
    final fecha = fechaIso(conteo.fecha);
    exigir(
      libro.conteos.contains(conteo) &&
          !delAnio('Lote').any(
            (r) =>
                r['conteo'] == conteo.id ||
                (r['fecha'] == fecha && normal(r['culto']) == normal(culto)),
          ),
      tr('Conteo o culto ya registrado'),
    );
    final filas = libro.ingresos.where((i) => ids.contains(i.id)).toList();
    exigir(
      filas.isNotEmpty && filas.length == ids.length && !ids.any(asignadas.contains),
      tr('Revise las líneas del lote'),
    );
    final medios = {
      'Efectivo': conteo.efectivo,
      'Cheque': conteo.cheques,
      'Transferencia': conteo.transferencia,
    };
    final cajas = <String, int>{};
    for (final i in filas) {
      exigir(
        fechaIso(i.fecha) == fecha &&
            medios.containsKey(i.metodo) &&
            libro.lineasSobre(i).every((x) => ids.contains(x.id)),
        tr('Seleccione sobres completos del mismo día'),
      );
      medios[i.metodo] = medios[i.metodo]! - i.monto;
      if (i.metodo == 'Efectivo') {
        exigir(
          !libro.cuentas.firstWhere((c) => c.id == i.cuentaId).esBanco,
          tr('El efectivo debe ingresar en caja'),
        );
        cajas.update(i.cuentaId, (n) => n + i.monto, ifAbsent: () => i.monto);
      }
    }
    exigir(medios.values.every((v) => v == 0), tr('Diferencia en centavos por medio: {0}', [medios]));
    return registrar('Lote', usuario, {
      'fecha': fecha,
      'culto': culto,
      'conteo': conteo.id,
      'lineas': ids.toList(),
      'cajas': cajas,
      'total': conteo.total,
      'responsables': '$uno / $dos',
    });
  }

  int porDepositar(Ficha lote, String caja) =>
      (lote['cajas'][caja] as int) -
      tipo('Depósito')
          .where((r) => r['lote'] == lote['id'] && r['caja'] == caja)
          .fold<int>(0, (s, r) => s + (r['monto'] as int));
  void depositar(
    String usuario,
    Ficha lote,
    String caja,
    String banco,
    int monto,
    DateTime fecha,
    String ref,
  ) {
    exigir(
      tipo('Lote').contains(lote) &&
          fecha.year == activo &&
          !fecha.isBefore(DateTime.parse(lote['fecha'])) &&
          ref.trim().isNotEmpty,
      tr('Revise fecha y comprobante'),
    );
    exigir(
      libro.cuentas.any((c) => c.id == banco && c.esBanco) &&
          libro.cuentas.any((c) => c.id == caja && !c.esBanco),
      tr('Revise caja y banco'),
    );
    exigir(monto > 0 && monto <= porDepositar(lote, caja), tr('Monto fuera del efectivo pendiente'));
    exigir(
      !libro.trasladosCuenta.any((t) => t.haciaId == banco && normal(t.referencia) == normal(ref)),
      tr('Comprobante repetido'),
    );
    final t = TrasladoCuenta(
      id: nuevoId(),
      fecha: fecha,
      desdeId: caja,
      haciaId: banco,
      monto: monto,
      referencia: ref,
      descripcion: tr('Depósito: {0}', [lote['culto']]),
    );
    libro.trasladosCuenta.add(t);
    registrar('Depósito', usuario, {
      'lote': lote['id'],
      'traslado': t.id,
      'caja': caja,
      'monto': monto,
      'referencia': ref,
      'fecha': fechaIso(fecha),
    });
  }

  Map<String, int> semana(DateTime inicio) {
    final totales = <String, int>{};
    final fin = DateTime(inicio.year, inicio.month, inicio.day + 7);
    for (final l in libros.values) {
      for (final i in l.ingresos) {
        if (!i.fecha.isBefore(inicio) && i.fecha.isBefore(fin))
          totales.update(i.conceptoId, (n) => n + i.monto, ifAbsent: () => i.monto);
      }
    }
    return totales;
  }

  Ficha cotejar(String usuario, DateTime inicio, String concepto, String codigo, int reportado) {
    exigir(
      RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]*$').hasMatch(codigo) && reportado >= 0,
      tr('Revise código e importe'),
    );
    final codigos = {
      for (final r in tipo('Cotejo').where((r) => r['inicio'] == fechaIso(inicio)))
        r['concepto']: r['codigo'],
    };
    codigos.remove(concepto);
    exigir(
      !codigos.values.any((c) => normal(c) == normal(codigo)),
      tr('Código ya asignado a otro concepto esta semana'),
    );
    final local = semana(inicio)[concepto] ?? 0;
    return registrar('Cotejo', usuario, {
      'inicio': fechaIso(inicio),
      'concepto': concepto,
      'codigo': codigo,
      'local': local,
      'reportado': reportado,
      'diferencia': local - reportado,
    });
  }

  int enviado(String p, {bool confirmado = false}) => tipo('Remesa')
      .where(
        (r) => r['periodo'] == p && (!confirmado || tipo('Acuse').any((a) => a['pago'] == r['id'])),
      )
      .fold<int>(0, (s, r) => s + (r['monto'] as int));
  int obligado(String p) {
    final fecha = DateTime.parse('$p-01');
    return Calculo(libros[fecha.year]!).remesa(fecha.month).total;
  }

  Ficha aplicarPago(String usuario, Egreso e, String periodo, String comprobante) {
    exigir(
      libro.egresos.contains(e) && e.categoriaId == idRemesa && comprobante.trim().isNotEmpty,
      tr('Seleccione un egreso de remesa y su comprobante'),
    );
    exigir(!tipo('Remesa').any((r) => r['egreso'] == e.id), tr('Pago ya aplicado'));
    exigir(
      periodo.compareTo(periodoId(e.fecha.year, e.fecha.month)) <= 0 &&
          e.monto <= obligado(periodo) - enviado(periodo),
      tr('Revise período e importe pendiente'),
    );
    return registrar('Remesa', usuario, {
      'egreso': e.id,
      'periodo': periodo,
      'monto': e.monto,
      'comprobante': comprobante,
      'fecha': fechaIso(e.fecha),
    });
  }

  void acusar(String usuario, Ficha pago, String acuse) {
    exigir(
      tipo('Remesa').contains(pago) &&
          acuse.trim().isNotEmpty &&
          !tipo('Acuse').any((r) => r['pago'] == pago['id']),
      tr('Acuse inválido o repetido'),
    );
    registrar('Acuse', usuario, {'pago': pago['id'], 'acuse': acuse});
  }

  void presupuestar(String usuario, String depto, int monto, String acta) {
    exigir(
      libro.departamentos.any((d) => d.id == depto) && monto >= 0 && acta.trim().isNotEmpty,
      tr('Revise departamento, importe y acta'),
    );
    registrar('Presupuesto', usuario, {'depto': depto, 'monto': monto, 'acta': acta});
  }

  Ficha solicitar(
    String usuario,
    String depto,
    int monto,
    String beneficiario,
    String descripcion,
    String nombre,
    List<int> bytes,
  ) {
    exigir(
      libro.departamentos.any((d) => d.id == depto) &&
          monto > 0 &&
          beneficiario.trim().isNotEmpty &&
          descripcion.trim().isNotEmpty,
      tr('Complete los datos de la solicitud'),
    );
    exigir(bytes.isNotEmpty && bytes.length <= 3000000, tr('Adjunte un comprobante de hasta 3 MB'));
    return registrar('Solicitud', usuario, {
      'depto': depto,
      'beneficiario': beneficiario,
      'descripcion': descripcion,
      'monto': monto,
      'archivo': nombre,
      'soporte': base64Encode(bytes),
    });
  }

  void resolver(
    String usuario,
    Ficha s,
    bool aprobar,
    String acta, {
    String cuenta = '',
    String categoria = '',
    DateTime? fecha,
  }) {
    exigir(
      delAnio('Solicitud').contains(s) &&
          acta.trim().isNotEmpty &&
          !tipo('Decisión').any((r) => r['solicitud'] == s['id']),
      tr('Falta el acta o ya se resolvió'),
    );
    String? egreso;
    if (aprobar) {
      exigir(
        libro.cuentas.any((c) => c.id == cuenta && !c.esBanco) &&
            libro.categorias.any((c) => c.id == categoria && c.id != idRemesa) &&
            fecha?.year == activo,
        tr('Seleccione caja, categoría y fecha del libro'),
      );
      egreso = nuevoId();
      libro.egresos.add(
        Egreso(
          id: egreso,
          fecha: fecha!,
          categoriaId: categoria,
          cuentaId: cuenta,
          deptoId: s['depto'],
          monto: s['monto'],
          beneficiario: s['beneficiario'],
          descripcion: s['descripcion'],
          voto: acta,
          comprobante: s['archivo'],
          tasaAplicada: 0,
        ),
      );
    }
    registrar('Decisión', usuario, {
      'solicitud': s['id'],
      'aprobada': aprobar,
      'acta': acta,
      'egreso': egreso,
    });
  }

  List<Ingreso> estado(String persona, int desde, int hasta, {Libro? de}) {
    exigir(
      persona.trim().isNotEmpty && desde >= 1 && desde <= hasta && hasta <= 12,
      tr('Revise código y período'),
    );
    return (de ?? libro).ingresos
        .where(
          (i) =>
              normal(i.personaId) == normal(persona) &&
              i.aportante.trim().isNotEmpty &&
              i.fecha.month >= desde &&
              i.fecha.month <= hasta,
        )
        .toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
  }
}

const movimientos = ['ingresos', 'egresos', 'trasladosDepto', 'trasladosCuenta', 'conteos'];
String hastaMes(Libro l, int mes) {
  final j = l.toJson();
  for (final k in movimientos) {
    j[k] = (j[k] as List).where((x) => DateTime.parse(x['fecha']).month <= mes).toList();
  }
  j['extractos'] = (j['extractos'] as List).where((e) => e['mes'] <= mes).toList();
  // El orden de los conceptos es solo de presentación: se puede cambiar con meses cerrados.
  j['conceptos'] = [...j['conceptos'] as List]
    ..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
  // Tampoco cambian las cifras el icono, el color ni la clase de cuenta de banco. Pasar de efectivo
  // a banco sí: cambia el impuesto y la conciliación.
  for (final x in [...j['conceptos'] as List, ...j['categorias'] as List]) {
    x
      ..remove('icono')
      ..remove('color');
  }
  for (final x in j['cuentas'] as List) {
    if (tiposBanco.contains(x['tipo'])) x['tipo'] = 'Banco';
  }
  final fin = DateTime(l.anio, mes + 1);
  for (final k in [...movimientos, 'transito']) {
    for (final x in j[k]) {
      final f = DateTime.tryParse(x['fechaBanco'] ?? '');
      if (f != null && !f.isBefore(fin)) x['fechaBanco'] = '';
    }
  }
  return jsonEncode(j);
}

// Comparar el estado previo también cubre ediciones que muevan una fecha fuera del cierre.
void verificarCambios(Datos antes, Datos despues, String autor, String motivo) {
  for (final l in antes.libros.values) {
    final nuevo = despues.libros[l.anio]!;
    for (var m = 12; m >= 1; m--) {
      final p = periodoId(l.anio, m);
      if (antes.cerrado(p)) {
        exigir(
          hastaMes(l, m) == hastaMes(nuevo, m) &&
              antes.iglesia == despues.iglesia &&
              antes.distrito == despues.distrito &&
              antes.asociacion == despues.asociacion &&
              antes.tesorero == despues.tesorero,
          tr('Reabra {0} antes de modificar el período o sus saldos', [p]),
        );
        break;
      }
    }
    final original = l.toJson(), actual = nuevo.toJson();
    for (final clave in [
      'cuentas',
      'departamentos',
      'categorias',
      'conceptos',
      'tasaImpuesto',
      'pendienteAnterior',
      'extractos',
      'transito',
    ]) {
      if (jsonEncode(original[clave]) != jsonEncode(actual[clave])) {
        despues.registrar('Ajuste', autor, {
          'libro': l.anio,
          'tabla': clave,
          'anterior': original[clave],
          'actual': actual[clave],
        });
      }
    }
    for (final tipo in movimientos) {
      final prev = {for (final f in original[tipo]) f['id']: f};
      final post = {for (final f in actual[tipo]) f['id']: f};
      exigir(post.length == actual[tipo].length, tr('Identificador repetido'));
      for (final id in {...prev.keys, ...post.keys}) {
        final a = prev[id], b = post[id];
        if (jsonEncode(a) == jsonEncode(b)) continue;
        final vinculo = antes.registros.any(
          (r) =>
              r['anio'] == l.anio &&
              ((tipo == 'ingresos' && r['tipo'] == 'Lote' && r['lineas'].contains(id)) ||
                  (tipo == 'conteos' && r['conteo'] == id) ||
                  (tipo == 'trasladosCuenta' && r['traslado'] == id) ||
                  (tipo == 'egresos' && r['egreso'] == id)),
        );
        if (vinculo) {
          final anterior = Map.of(a)..remove('fechaBanco');
          exigir(
            b != null && jsonEncode(anterior) == jsonEncode(Map.of(b)..remove('fechaBanco')),
            tr('Registro vinculado a un expediente confirmado'),
          );
        }
        if (b == null) exigir(motivo.trim().isNotEmpty, tr('Indique el motivo de anulación'));
        despues.registrar('Movimiento', autor, {
          'libro': l.anio,
          'tabla': tipo,
          'accion': b == null
              ? 'Anulación'
              : a == null
              ? 'Alta'
              : 'Edición',
          'anterior': a,
          'actual': b,
          'motivo': motivo,
        });
      }
    }
  }
}

void validarGestion(Datos datos) {
  const tipos = {
    'Aportante','Programa','Actividad','Serie','Avisos',
    'Ajuste',
    'Perfil',
    'Cierre',
    'Conteo',
    'Lote',
    'Depósito',
    'Cotejo',
    'Remesa',
    'Acuse',
    'Presupuesto',
    'Solicitud',
    'Decisión',
    'Movimiento',
    'Acceso',
    'Exportación',
  };
  final ids = <String>{};
  final perfiles = <String>{};
  final asignadas = <String>{};
  final pagos = <String>{};
  final decisiones = <String>{};
  void comprobar(bool valido) {
    if (!valido) throw FormatException(tr('Expediente incompleto o vínculo inválido'));
  }

  bool esFecha(Object? v) => v is String && DateTime.tryParse(v) != null;

  for (final r in datos.registros) {
    comprobar(
      tipos.contains(r['tipo']) &&
          r['id'] is String &&
          ids.add(r['id']) &&
          r['usuario'] is String &&
          DateTime.tryParse('${r['instante']}') != null &&
          datos.libros.containsKey(r['anio']),
    );
    final libro = datos.libros[r['anio']]!;
    switch (r['tipo']) {
      case 'Perfil':
        comprobar(
          perfiles.add(normal(r['nombre'])) &&
              permisosDeRol.containsKey(r['rol']) &&
              r['pin'] is bool? &&
              base64Decode(r['prueba']).isNotEmpty,
        );
      case 'Lote':
        comprobar(libro.conteos.any((c) => c.id == r['conteo']) && r['cajas'] is Map);
        for (final id in r['lineas']) {
          comprobar(asignadas.add('${libro.anio}-$id') && libro.ingresos.any((i) => i.id == id));
        }
      case 'Depósito':
        comprobar(
          datos.tipo('Lote').any((l) => l['id'] == r['lote']) &&
              libro.trasladosCuenta.any(
                (t) => t.id == r['traslado'] && t.monto == r['monto'] && t.desdeId == r['caja'],
              ),
        );
      case 'Remesa':
        comprobar(
          pagos.add(r['egreso']) &&
              libro.egresos.any(
                (e) => e.id == r['egreso'] && e.categoriaId == idRemesa && e.monto == r['monto'],
              ),
        );
      case 'Acuse':
        comprobar(datos.tipo('Remesa').any((p) => p['id'] == r['pago']));
      case 'Solicitud':
        comprobar(esAdjunto(r['soporte']) || base64Decode(r['soporte']).isNotEmpty);
      case 'Aportante':
        comprobar(
          r['codigo'] is String &&
              (r['codigo'] as String).trim().isNotEmpty &&
              r['nombre'] is String &&
              r['activo'] is bool? &&
              r['miembro'] is bool? &&
              r['apellido'] is String? &&
              r['anterior'] is String?,
        );
      case 'Decisión':
        comprobar(
          decisiones.add(r['solicitud']) &&
              datos.tipo('Solicitud').any((s) => s['id'] == r['solicitud']) &&
              (r['aprobada'] == false || libro.egresos.any((e) => e.id == r['egreso'])),
        );
      case 'Cotejo':
        comprobar(
          RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]*$').hasMatch(r['codigo']) &&
              fechaIso(DateTime.parse(r['inicio'])) == r['inicio'],
        );
      case 'Cierre':
        comprobar(
          r['cerrado'] is bool &&
              RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch('${r['periodo']}') &&
              r['informe'] is String,
        );
      // Estos campos se leen al dibujar el Tablero: un valor inválido impediría abrir la app.
      case 'Serie':
        comprobar(r['plan'] is String && r['pausa'] is bool && esFecha(r['desde']));
      case 'Actividad':
        comprobar(
          r['clave'] is String &&
              r['plan'] is String &&
              r['titulo'] is String &&
              r['estado'] is String &&
              r['monto'] is int &&
              esFecha(r['vence']),
        );
      case 'Presupuesto':
        comprobar(r['depto'] is String && r['monto'] is int);
      case 'Avisos':
        for (final k in ['activo', 'sonido', 'resumen', 'Tarea', 'Ingreso', 'Egreso']) {
          comprobar(r[k] is bool?);
        }
        for (final k in ['silencio', 'despertar']) {
          final hora = r[k];
          comprobar(hora == null || hora is int && hora >= 0 && hora < 24);
        }
        final resumen = r['minutoResumen'];
        comprobar(resumen == null || resumen is int && resumen >= 0 && resumen < 1440);
    }
  }
  comprobar(perfiles.isEmpty || datos.tipo('Perfil').any((r) => r['rol'] == rolTesorero));
}
