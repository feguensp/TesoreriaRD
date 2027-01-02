import 'dart:math';
import 'contabilidad.dart';
import 'gestion.dart';
import 'idioma.dart';
import 'modelos.dart';

DateTime dia(DateTime f) => DateTime(f.year, f.month, f.day);
DateTime mover(DateTime f, int dias) => DateTime(f.year, f.month, f.day + dias);

const frecuencias = {
  'Una vez': 0,
  'Diaria': -1,
  'Semanal': -7,
  'Cada dos semanas': -14,
  'Mensual': 1,
  'Trimestral': 3,
  'Semestral': 6,
  'Anual': 12,
  'Cada N días': -1,
  'Cada N meses': 1,
};
const reglas = [
  'Mismo día',
  'Último día',
  'Primer día de semana elegido',
  'Segundo día de semana elegido',
  'Tercer día de semana elegido',
  'Cuarto día de semana elegido',
  'Último día de semana elegido',
];
const plantillas = <String, String>{
  'Realizar conteo del sábado': 'Semanal',
  'Registrar sobres pendientes': 'Semanal',
  'Depositar efectivo recaudado': 'Semanal',
  'Actualizar Ecclesia 7': 'Semanal',
  'Descargar estado de cuenta bancario': 'Mensual',
  'Conciliar banco': 'Mensual',
  'Enviar remesa': 'Mensual',
  'Presentar informe a la junta': 'Mensual',
  'Cerrar el mes': 'Mensual',
  'Presentar informe trimestral a la iglesia': 'Trimestral',
  'Revisar presupuesto': 'Trimestral',
  'Preparar presupuesto anual': 'Anual',
  'Preparar auditoría': 'Anual',
  'Realizar respaldo externo': 'Semanal',
  'Verificar restauración de respaldo': 'Mensual',
};

DateTime fechaSugerida(String titulo, DateTime ahora) {
  final hoy = dia(ahora);
  if (plantillas[titulo] == 'Trimestral')
    return DateTime(hoy.year, ((hoy.month - 1) ~/ 3 + 1) * 3 + 1, 0);
  if (plantillas[titulo] == 'Semanal') {
    final semana = titulo.startsWith('Depositar') ? 1 : 6;
    return mover(hoy, (semana - hoy.weekday) % 7);
  }
  if (titulo.startsWith('Descargar'))
    return DateTime(hoy.year, hoy.month + (hoy.day > 5 ? 1 : 0), 5);
  return hoy;
}

/// Se calcula cada fecha desde el origen. Febrero no desplaza el 31 de marzo.
Iterable<DateTime> fechas(Ficha plan, DateTime limite) sync* {
  final inicio = DateTime.parse(plan['inicio']);
  final fin = DateTime.tryParse(plan['fin'] ?? '');
  final paso = frecuencias[plan['frecuencia']]! * (plan['intervalo'] as int? ?? 1);
  final regla = reglas.indexOf(plan['regla'] ?? reglas.first);
  for (int n = 0; ; n++) {
    DateTime fecha;
    if (paso <= 0) {
      fecha = mover(inicio, -paso * n);
    } else {
      final mes = inicio.month + paso * n;
      final primero = DateTime(inicio.year, mes);
      final ultimo = DateTime(inicio.year, mes + 1, 0);
      if (regla == 1) {
        fecha = ultimo;
      } else if (regla == 6) {
        fecha = mover(ultimo, -((ultimo.weekday - inicio.weekday) % 7));
      } else if (regla >= 2) {
        fecha = mover(primero, (inicio.weekday - primero.weekday) % 7 + (regla - 2) * 7);
      } else {
        fecha = DateTime(inicio.year, mes, min(inicio.day, ultimo.day));
      }
    }
    if (fecha.isAfter(limite) || fin != null && fecha.isAfter(fin)) break;
    if (!fecha.isBefore(inicio)) yield fecha;
    if (paso == 0) break;
  }
}

class Cita {
  Cita(this.plan, this.original, this.evento);
  final Ficha plan;
  final DateTime original;
  final Ficha? evento;
  String get clave => '${plan['id']}:${fechaIso(original)}';
  DateTime get vence => DateTime.tryParse(evento?['vence'] ?? '') ?? original;
  String get titulo => evento?['titulo'] ?? plan['titulo'];
  String get clase => plan['clase'];
  String get estado => evento?['estado'] ?? 'Pendiente';
  bool get resuelta => estado == 'Completada' || estado == 'Omitida';
  int get monto => evento?['monto'] ?? plan['monto'] ?? 0;
  String situacion(DateTime hoy) => !resuelta && vence.isBefore(dia(hoy)) ? 'Vencida' : estado;
}

void validarPlan(Ficha p) {
  final inicio = DateTime.parse(p['inicio']);
  final fin = DateTime.tryParse(p['fin'] ?? '');
  exigir(
    inicio.year >= 1900 &&
        inicio.year <= 2200 &&
        ((p['fin'] ?? '') == '' || fin != null && !fin.isBefore(inicio)),
    tr('Revise las fechas'),
  );
  exigir(
    frecuencias.containsKey(p['frecuencia']) &&
        reglas.contains(p['regla'] ?? reglas.first) &&
        (p['intervalo'] ?? 1) > 0 &&
        (p['intervalo'] ?? 1) <= 365,
    tr('Revise el intervalo (1 a 365)'),
  );
  exigir(
    (p['titulo'] as String).trim().isNotEmpty &&
        ['Tarea', 'Ingreso', 'Egreso'].contains(p['clase']),
    tr('Indique el título y el tipo'),
  );
  exigir(
    p['avisos'] == null ||
        p['avisos'] is List && (p['avisos'] as List).every((n) => n is int && n >= 0 && n <= 365),
    tr('Avisos inválidos'),
  );
  if (p['clase'] != 'Tarea') {
    exigir(
      p['cuenta'] is String &&
          p['concepto'] is String &&
          metodosPago.contains(p['metodo']) &&
          p['persona'] is String,
      tr('Faltan datos de la operación'),
    );
  }
  exigir((p['minutos'] ?? 480) >= 0 && (p['minutos'] ?? 480) < 1440, tr('Hora inválida'));
  if (p['clase'] != 'Tarea')
    exigir(p['modo'] == 'Variable' || (p['monto'] ?? 0) > 0, tr('Indique un monto positivo'));
}

const alertaRespaldo = 'Respaldo externo pendiente';

extension Agenda on Datos {
  Ficha get preferencias => tipo('Avisos').lastOrNull ?? {};
  Iterable<Ficha> get programas => tipo('Programa');
  Ficha programar(String autor, Ficha campos) {
    validarPlan(campos);
    return registrar('Programa', autor, campos);
  }

  bool pausado(String id) =>
      tipo('Serie').where((r) => r['plan'] == id).lastOrNull?['pausa'] == true;
  void pausar(String autor, String id, bool pausa, DateTime desde) {
    exigir(programas.any((p) => p['id'] == id) && pausado(id) != pausa, tr('Revise la programación'));
    registrar('Serie', autor, {'plan': id, 'pausa': pausa, 'desde': fechaIso(desde)});
  }

  List<Cita> agenda(DateTime limite, {bool historial = false}) {
    final eventos = {for (final e in tipo('Actividad')) e['clave']: e};
    final lista = <Cita>[];
    for (final p in programas) {
      final cambios = tipo('Serie').where((r) => r['plan'] == p['id']).toList();
      for (final fecha in fechas(p, limite)) {
        final iso = fechaIso(fecha);
        if (p['reemplaza'] != null && eventos.containsKey("${p['reemplaza']}:$iso")) continue;
        final evento = eventos['${p['id']}:$iso'];
        if (evento == null &&
            cambios.where((r) => iso.compareTo(r['desde']) >= 0).lastOrNull?['pausa'] == true)
          continue;
        final c = Cita(p, fecha, evento);
        if ((historial || !c.resuelta) && !c.vence.isAfter(limite)) lista.add(c);
      }
    }
    return lista..sort((a, b) => a.vence.compareTo(b.vence));
  }

  void avanzar(
    String autor,
    Cita cita,
    String estado, {
    String nota = '',
    DateTime? vence,
    String? titulo,
    int? monto,
    String? movimiento,
    String? archivo,
    String? evidencia,
  }) {
    final ultimo = tipo('Actividad').where((r) => r['clave'] == cita.clave).lastOrNull;
    exigir(
      ultimo?['id'] == cita.evento?['id'] && !cita.resuelta,
      tr('La actividad ya cambió. Actualice la agenda.'),
    );
    exigir(
      ['Completada', 'En proceso', 'Pospuesta', 'Omitida', 'Pendiente'].contains(estado),
      tr('Estado desconocido'),
    );
    exigir(estado != 'Omitida' || nota.trim().isNotEmpty, tr('Indique el motivo'));
    exigir(
      estado != 'Pospuesta' || vence != null && !vence.isBefore(cita.vence),
      tr('Seleccione la nueva fecha'),
    );
    if (estado == 'Completada' && cita.clase != 'Tarea') {
      exigir(
        movimiento != null && !tipo('Actividad').any((r) => r['movimiento'] == movimiento),
        tr('Movimiento ausente o ya vinculado'),
      );
      exigir(
        cita.clase == 'Ingreso'
            ? libro.ingresos.any((i) => i.id == movimiento)
            : libro.egresos.any((e) => e.id == movimiento),
        tr('El movimiento debe existir en el libro'),
      );
    }
    registrar('Actividad', autor, {
      'clave': cita.clave,
      'plan': cita.plan['id'],
      'titulo': titulo ?? cita.titulo,
      'estado': estado,
      'vence': fechaIso(vence ?? cita.vence),
      'nota': nota,
      'monto': monto ?? cita.monto,
      if (movimiento != null) 'movimiento': movimiento,
      if (archivo != null) 'archivo': archivo,
      if (evidencia != null) 'evidencia': evidencia,
    });
  }

  int sugerencia(Cita c) {
    if (c.plan['modo'] != 'Promedio' || c.evento?['monto'] != null) return c.monto;
    final valores = tipo('Actividad')
        .where((r) => r['plan'] == c.plan['id'] && r['movimiento'] != null)
        .map((r) => r['monto'] as int)
        .toList();
    return valores.isEmpty ? c.monto : (valores.reduce((a, b) => a + b) / valores.length).round();
  }

  List<(String, String)> similares(Cita c, DateTime fecha, int monto) {
    final usados = tipo('Actividad').map((r) => r['movimiento']).toSet();
    bool coincide(String id, DateTime f, int valor, String cuenta) =>
        !usados.contains(id) &&
        f.month == fecha.month &&
        valor == monto &&
        cuenta == c.plan['cuenta'];
    if (c.clase == 'Ingreso')
      return [
        for (final i in libro.ingresos)
          if (coincide(i.id, i.fecha, i.monto, i.cuentaId) && i.conceptoId == c.plan['concepto'])
            (i.id, '${fechaIso(i.fecha)}, ${i.aportante}, ${i.recibo}'),
      ];
    return [
      for (final e in libro.egresos)
        if (coincide(e.id, e.fecha, e.monto, e.cuentaId) && e.categoriaId == c.plan['concepto'])
          (e.id, '${fechaIso(e.fecha)}, ${e.beneficiario}, ${e.comprobante}'),
    ];
  }

  List<String> pendientesAutomaticos(DateTime hoy, int mes) {
    final calc = Calculo(libro);
    final alertas = <String>[];
    if (libro.ingresos.isNotEmpty || libro.egresos.isNotEmpty) {
      if (ultimoRespaldo == null || hoy.difference(ultimoRespaldo!).inDays >= 7)
        alertas.add(alertaRespaldo);
    }
    if (calc.pendiente(mes) > 0) alertas.add(tr('Remesa pendiente'));
    for (final c in libro.cuentas.where((c) => c.esBanco)) {
      if (calc.conciliacion(c.id, mes).estado != 'CONCILIADO' &&
          (calc.saldoCuenta(c.id, mes) != 0 ||
              libro.extractos.any((e) => e.cuentaId == c.id && e.mes == mes)))
        alertas.add(tr('Conciliar {0}', [c.rotulo]));
    }
    for (final conteo in libro.conteos.where((c) => c.fecha.month <= mes)) {
      if (!delAnio('Lote').any((r) => r['conteo'] == conteo.id))
        alertas.add(tr('Conteo sin confirmar: {0}', [fechaIso(conteo.fecha)]));
    }
    for (final i in libro.ingresos.where((i) => i.fecha.month <= mes)) {
      if (i.regla?.deptoId.isNotEmpty != true && libro.designadaSinDestino(i.conceptoId, i.deptoId))
        alertas.add(tr('Ofrenda designada sin departamento: recibo {0}, {1}', [i.recibo, fechaIso(i.fecha)]));
    }
    final sobres = <String, Set<String>>{};
    for (final i in libro.ingresos.where((i) => i.recibo.trim().isNotEmpty)) {
      // Las líneas antiguas sin identificador pueden ser del mismo sobre.
      (sobres['${int.tryParse(i.recibo.trim()) ?? normal(i.recibo)}'] ??= {}).add(
        i.sobreId.isEmpty ? '${fechaIso(i.fecha)}|${i.aportante}' : i.sobreId,
      );
    }
    for (final e in sobres.entries.where((e) => e.value.length > 1)) {
      alertas.add(tr('Recibo repetido: {0} en {1} sobres', [e.key, e.value.length]));
    }
    for (final lote in tipo('Lote')) {
      if ((lote['cajas'] as Map).keys.any((k) => porDepositar(lote, k) > 0))
        alertas.add(tr('Efectivo por depositar: {0}, {1}', [lote['culto'], lote['fecha']]));
    }
    for (final r in delAnio('Remesa')) {
      if (!tipo('Acuse').any((x) => x['pago'] == r['id']))
        alertas.add(tr('Falta acuse: {0}', [r['periodo']]));
    }
    for (final s in delAnio('Solicitud')) {
      if (!tipo('Decisión').any((r) => r['solicitud'] == s['id']))
        alertas.add(tr('Solicitud pendiente: {0}', [s['descripcion']]));
    }
    for (final s in calc.departamentos(mes)) {
      final limite = delAnio(
        'Presupuesto',
      ).where((r) => r['depto'] == s.depto.id).lastOrNull?['monto'];
      if (limite != null && s.gastos > limite)
        alertas.add(tr('Presupuesto excedido: {0}', [s.depto.rotulo]));
    }
    if (DateTime(activo, mes + 1).compareTo(dia(hoy)) <= 0 && !cerrado(periodoId(activo, mes)))
      alertas.add(tr('Mes sin cerrar: {0}', [periodoId(activo, mes)]));
    return alertas;
  }
}

class Proyeccion {
  int ingresos = 0, egresos = 0, sinMonto = 0;
  Proyeccion(Datos datos, DateTime desde, DateTime hasta) {
    for (final c in datos.agenda(hasta)) {
      if (c.clase == 'Tarea' || c.vence.isBefore(dia(desde))) continue;
      final valor = datos.sugerencia(c);
      if (valor == 0) sinMonto++;
      if (c.clase == 'Ingreso') {
        ingresos += valor;
      } else {
        egresos +=
            valor +
            Calculo(
              datos.libro,
            ).impuestoDe(c.plan['cuenta'], c.plan['metodo'], valor, c.plan['exento'] == true);
      }
    }
  }
}

extension Confirmacion on Datos {
  void confirmarMovimiento(
    String autor,
    Cita c,
    DateTime fecha,
    int monto,
    String referencia, {
    String? existente,
    bool permitirDuplicado = false,
  }) {
    final p = c.plan;
    exigir(
      agenda(c.vence).any((x) => x.clave == c.clave && x.evento?['id'] == c.evento?['id']),
      tr('La actividad ya cambió'),
    );
    exigir(c.clase != 'Tarea' && fecha.year == activo && monto > 0, tr('Revise fecha, tipo y monto'));
    exigir(!cerrado(periodoId(activo, fecha.month)), tr('El mes está cerrado'));
    final opciones = similares(c, fecha, monto);
    if (existente != null) {
      exigir(opciones.any((x) => x.$1 == existente), tr('Revise el movimiento elegido'));
      avanzar(autor, c, 'Completada', movimiento: existente, monto: monto, nota: 'Vínculo manual');
      return;
    }
    exigir(
      opciones.isEmpty || permitirDuplicado,
      tr('Hay movimientos similares. Revise antes de continuar.'),
    );
    exigir(referencia.trim().isNotEmpty, tr('Indique el número de recibo o comprobante'));
    final id = nuevoId();
    final cuenta = p['cuenta'] as String;
    final concepto = p['concepto'] as String;
    final depto = p['depto'] as String? ?? '';
    final metodo = p['metodo'] as String;
    exigir(libro.cuentas.any((x) => x.id == cuenta), tr('La cuenta ya no existe'));
    if (c.clase == 'Ingreso') {
      exigir(libro.conceptos.any((x) => x.id == concepto), tr('Revise el concepto'));
      libro.ingresos.add(
        Ingreso(
          id: id,
          sobreId: nuevoId(),
          fecha: fecha,
          cuentaId: cuenta,
          conceptoId: concepto,
          metodo: metodo,
          recibo: referencia,
          aportante: p['persona'],
          personaId: p['personaId'] ?? '',
          monto: monto,
          deptoId: depto,
          nota: c.titulo,
        ),
      );
    } else {
      exigir(
        concepto != idRemesa && libro.categorias.any((x) => x.id == concepto),
        tr('Revise la categoría'),
      );
      libro.egresos.add(
        Egreso(
          id: id,
          fecha: fecha,
          cuentaId: cuenta,
          categoriaId: concepto,
          metodo: metodo,
          comprobante: referencia,
          beneficiario: p['persona'],
          monto: monto,
          deptoId: depto,
          descripcion: c.titulo,
          exento: p['exento'] == true,
          voto: p['acta'] ?? '',
        ),
      );
    }
    libro.validarReferencias();
    Calculo(libro).fijarReglas();
    avanzar(autor, c, 'Completada', movimiento: id, monto: monto, nota: referencia);
  }
}

/// El resumen de pendientes sale a las 8:00 si no se elige otra hora.
int minutoResumen(Ficha p) => p['minutoResumen'] as int? ?? 480;

/// Un aviso que cae en el horario de silencio espera a que termine.
(DateTime, int) trasSilencio(Ficha p, DateTime fecha, int minuto) {
  final inicio = p['silencio'] as int? ?? 21;
  final fin = p['despertar'] as int? ?? 7;
  final hora = minuto ~/ 60;
  final calla =
      inicio != fin &&
      (inicio < fin ? hora >= inicio && hora < fin : hora >= inicio || hora < fin);
  if (!calla) return (fecha, minuto);
  return (inicio > fin && hora >= inicio ? mover(fecha, 1) : fecha, fin * 60);
}

// Cada hora se expresa en la zona local del teléfono.
List<DateTime> horarios(Datos d, DateTime ahora) {
  final p = d.preferencias;
  final horas = <DateTime>{};
  final hoy = dia(ahora);
  void agregar(DateTime fecha, int minuto) {
    (fecha, minuto) = trasSilencio(p, fecha, minuto);
    final instante = DateTime(fecha.year, fecha.month, fecha.day, minuto ~/ 60, minuto % 60);
    if (instante.isAfter(ahora)) horas.add(instante);
  }

  final resumen = <DateTime>{};
  for (final c in d.agenda(mover(hoy, 370))) {
    if (p[c.clase] == false) continue;
    final minuto = c.plan['minutos'] ?? 480;
    for (final dias in (c.plan['avisos'] as List? ?? [0])) {
      agregar(mover(c.vence, -(dias as int)), minuto);
    }
    if (c.plan['insistir'] == true) {
      for (int i = 1; i <= 30; i++) {
        agregar(mover(c.vence.isBefore(hoy) ? mover(hoy, -1) : c.vence, i), minuto);
      }
    }
    if (!c.vence.isBefore(hoy))
      resumen.add(c.vence);
    else
      resumen.add(hoy);
  }
  if (p['resumen'] == true) {
    for (final f in resumen) {
      agregar(f, minutoResumen(p));
    }
  }
  return (horas.toList()..sort()).take(180).toList();
}
