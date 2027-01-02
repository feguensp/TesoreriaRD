import 'dart:convert';
import 'package:flutter/material.dart';
import '../agenda.dart';
import '../almacen.dart';
import '../avisos.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../modelos.dart';
import '../permisos.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'editar_programa.dart';
import 'gestion_local.dart' show pedir, intentar;
import 'iconos.dart';

class PantallaAgenda extends StatefulWidget {
  const PantallaAgenda({super.key, this.vista = 'Próximas'});
  final String vista;
  @override
  State<PantallaAgenda> createState() => _Agenda();
}

class _Agenda extends State<PantallaAgenda> {
  Datos get d => almacen.datos;
  DateTime get hoy => dia(DateTime.now());
  late String vista = widget.vista;
  DateTime elegida = dia(DateTime.now());
  int dias = 30;
  bool ocupado = false;
  Future<void> ejecutar(Future<void> Function() tarea) async {
    if (ocupado) return;
    setState(() => ocupado = true);
    try {
      await intentar(context, tarea);
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> crear(String clase) async {
    String? plantilla;
    if (clase == 'Plantilla') {
      plantilla = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(
            children: [
              for (final e in plantillas.entries)
                ListTile(
                  title: Text(trDato(e.key)),
                  subtitle: Text(trDato(e.value)),
                  onTap: () => Navigator.pop(ctx, e.key),
                ),
            ],
          ),
        ),
      );
      if (plantilla == null || !mounted) return;
      clase = 'Tarea';
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => EditarPrograma(clase: clase, plantilla: plantilla),
      ),
    );
    if (mounted) setState(() => vista = 'Próximas');
  }

  Future<void> movimiento(Cita c) async {
    final l = d.libro;
    final p = c.plan;
    final ingreso = c.clase == 'Ingreso';
    final fecha = await elegirFecha(context, c.vence.isAfter(hoy) ? hoy : c.vence);
    if (!mounted || fecha == null) return;
    final sugerido = d.sugerencia(c);
    final detalle =
        '${p['persona']}, ${l.nombreCuenta(p['cuenta'])}, ${trDato(p['metodo'])}\n${ingreso ? l.nombreConcepto(p['concepto']) : l.nombreCategoria(p['concepto'])}, ${fechaBreve(fecha)}';
    final datos = await pedir(
      context,
      trDato(c.titulo),
      {'Monto real': null},
      iniciales: {if (sugerido > 0) 'Monto real': montoEditable(sugerido)},
      nota: detalle,
      importes: {'Monto real'},
      boton: tr('Revisar'),
    );
    if (!mounted || datos == null) return;
    final monto = leerMonto(datos['Monto real']!)!;
    exigir(monto > 0, tr('Indique un monto positivo'));
    final coincidencias = d.similares(c, fecha, monto);
    String? existente;
    if (coincidencias.isNotEmpty) {
      final elegir = await pedir(
        context,
        tr('Posible duplicado'),
        {
          'Registro': {
            for (final e in coincidencias) e.$1: e.$2,
            'nuevo': tr('Registrar otro movimiento'),
          },
        },
        nota:
            tr('Hay registros del mismo mes por {0}. Vincular uno existente no cambia el saldo.', [rd(monto)]),
        boton: tr('Continuar'),
      );
      if (elegir == null || !mounted) return;
      if (elegir['Registro'] != 'nuevo') existente = elegir['Registro'];
    }
    String referencia = '';
    if (existente == null) {
      final etiqueta = ingreso ? tr('Recibo') : tr('Comprobante');
      final ref = await pedir(
        context,
        tr('Confirmar {0}', [trDato(c.clase).toLowerCase()]),
        {etiqueta: null},
        nota:
            tr('{0}\nMonto: {1}{2}', [detalle, rd(monto), ingreso ? '' : tr('\nImpuesto: {0}', [rd(Calculo(l).impuestoDe(p['cuenta'], p['metodo'], monto, p['exento'] == true))])]),
        boton: tr('Registrar'),
      );
      if (ref == null) return;
      referencia = ref[etiqueta]!;
      if (ingreso) {
        if (!mounted) return;
        final seguir = await revisarIngreso(
          context,
          recibo: referencia,
          lineas: [(p['concepto'], p['depto'] ?? '')],
        );
        if (!seguir) return;
      }
    }
    await almacen.operar(
      (x, u) => x.confirmarMovimiento(
        u,
        c,
        fecha,
        monto,
        referencia,
        existente: existente,
        permitirDuplicado: coincidencias.isNotEmpty,
      ),
    );
  }

  /// Quien cuenta atiende solo sus tareas; quien consulta, ninguna.
  bool _atiende(Cita c) =>
      almacen.puede(Permiso.registrar) ||
      almacen.puede(Permiso.contar) &&
          c.clase == 'Tarea' &&
          c.plan['responsable'] == almacen.usuario;

  Future<void> atender(Cita c) async {
    final opcion = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(trDato(c.titulo)),
                subtitle: Text(
                  [
                    tr('{0} {1}, prioridad {2}', [fechaBreve(c.vence), trDato(c.plan['responsable']), trDato(c.plan['prioridad']).toLowerCase()]),
                    if (almacen.puede(Permiso.ver) && (c.plan['cuenta'] ?? '') != '')
                      d.libro.nombreCuenta(c.plan['cuenta']),
                    c.plan['nota'] ?? '',
                    trDato(c.evento?['nota']),
                  ].where((t) => t != '').join('\n'),
                ),
              ),
              for (final s in [
                if (_atiende(c)) ...[
                  if (c.clase == 'Tarea') 'Completar' else 'Confirmar movimiento',
                  'En proceso',
                  'Posponer',
                  if (almacen.puede(Permiso.registrar)) 'Editar esta vez',
                  'Omitir',
                ],
              ])
                ListTile(
                  title: Text(trDato(s)),
                  trailing: const Icono(Iconos.siguiente),
                  onTap: () => Navigator.pop(ctx, s),
                ),
            ],
          ),
        ),
      ),
    );
    if (opcion == null || !mounted) return;
    if (opcion == 'Confirmar movimiento') return movimiento(c);
    var estado = opcion;
    DateTime? nueva;
    String? titulo, archivo, evidencia;
    int? monto;
    String nota = '';
    if (opcion == 'Completar') {
      estado = 'Completada';
      final v = await pedir(
        context,
        tr('Completar tarea'),
        {
          'Nota': null,
          'Adjuntar soporte': {'no': tr('No'), 'si': tr('Sí')},
        },
        opcionales: {'Nota'},
        boton: tr('Completar'),
      );
      if (v == null) return;
      nota = v['Nota']!;
      if (v['Adjuntar soporte'] == 'si') {
        final soporte = await elegirSoporte(context);
        if (soporte == null) return;
        archivo = soporte.nombre;
        evidencia = base64Encode(soporte.bytes);
      }
    } else if (opcion == 'Posponer') {
      nueva = await fechaAgenda(context, mover(c.vence.isAfter(hoy) ? c.vence : hoy, 1));
      if (nueva == null) return;
      exigir(nueva.isAfter(c.vence) && !nueva.isBefore(hoy), tr('Elija una fecha posterior'));
      estado = 'Pospuesta';
    } else if (opcion == 'Omitir') {
      final v = await pedir(context, tr('Omitir esta vez'), {'Motivo': null}, boton: tr('Omitir'));
      if (v == null) return;
      estado = 'Omitida';
      nota = v['Motivo']!;
    } else if (opcion == 'Editar esta vez') {
      final v = await pedir(
        context,
        tr('Solo esta fecha'),
        {'Título': null, if (c.clase != 'Tarea') 'Monto': null},
        iniciales: {'Título': trDato(c.titulo), 'Monto': montoEditable(d.sugerencia(c))},
        importes: {'Monto'},
      );
      if (v == null) return;
      titulo = v['Título'] == trDato(c.titulo) ? c.titulo : v['Título'];
      estado = c.estado;
      if (c.clase != 'Tarea') monto = leerMonto(v['Monto']!);
      nueva = c.vence;
    }
    await almacen.atender(
      c,
      estado,
      nota: nota,
      vence: nueva,
      titulo: titulo,
      monto: monto,
      archivo: archivo,
      evidencia: evidencia,
    );
  }

  List<Widget> proyeccion() {
    final l = d.libro;
    final inicio = DateTime(l.anio, 1, 1);
    final fin = DateTime(l.anio, 12, 31);
    final desde = hoy.isBefore(inicio) ? inicio : hoy;
    if (desde.isAfter(fin))
      return [Text(tr('Abra el libro vigente para consultar la proyección.'))];
    final limite = mover(desde, dias - 1);
    final hasta = limite.isAfter(fin) ? fin : limite;
    final proy = Proyeccion(d, desde, hasta);
    final real = Calculo(l).resumen(12);
    final base = real.dinero - real.pendiente;
    return [
      Wrap(
        spacing: 6,
        children: [
          for (final n in [7, 30, 90, 366])
            ChoiceChip(
              label: Text(n == 366 ? tr('Fin de año') : tr('{0} días', [n])),
              selected: dias == n,
              onSelected: (_) => setState(() => dias = n),
            ),
        ],
      ),
      Text(tr('Del {0} al {1}', [diaDelMes(desde), diaDelMes(hasta)])),
      for (final e in {
        'Saldo registrado del libro': real.dinero,
        'Por remitir': real.pendiente,
        'Egresos previstos': proy.egresos,
        'Ingresos previstos': proy.ingresos,
        'Saldo local proyectado': base - proy.egresos + proy.ingresos,
      }.entries)
        ListTile(title: Text(trDato(e.key)), trailing: Text(rd(e.value))),
      Text(
        tr('Incluye fondos designados. Se excluyen atrasos y {0} operaciones sin monto. Es una estimación, sin efecto contable.', [proy.sinMonto]),
      ),
      const Divider(),
      for (final f in Calculo(l).departamentos(12))
        if (f.designado != 0)
          ListTile(
            title: Text(f.depto.rotulo),
            subtitle: Text(tr('Aportes designados registrados')),
            trailing: Text(rd(f.designado)),
          ),
    ];
  }

  List<Widget> elementos() {
    if (vista == 'Proyección') return proyeccion();
    if (vista == 'Alertas') {
      final avisos = d.pendientesAutomaticos(hoy, almacen.mes);
      return [
        SelectorMes(),
        if (avisos.isEmpty) Text(tr('Sin alertas para el mes seleccionado.')),
        for (final a in avisos) ListTile(leading: const Icono(Iconos.informacion), title: Text(trDato(a))),
      ];
    }
    if (vista == 'Series')
      return [
        if (d.programas.isEmpty) Text(tr('Cree una actividad desde el botón +.')),
        for (final p in d.programas.toList().reversed.where(
          (p) => !d.programas.any((r) => r['reemplaza'] == p['id']),
        ))
          ListTile(
            title: Text(trDato(p['titulo'])),
            subtitle: Text(
              tr('{0} desde {1}, {2}', [trDato(p['frecuencia']), p['inicio'], d.pausado(p['id']) ? tr('pausada') : tr('activa')]),
            ),
            trailing: !almacen.puede(Permiso.registrar) ? null : PopupMenuButton<String>(
              icon: const Icono(Iconos.opciones),
              onSelected: (v) {
                if (v == 'Editar desde hoy') {
                  abrir(context, EditarPrograma(base: p));
                  return;
                }
                ejecutar(() async {
                  if (await confirmar(
                    context,
                    trDato(v),
                    tr('No se modificarán las fechas anteriores ni las que ya tienen actividad.'),
                    boton: trDato(v),
                  ))
                    await almacen.operar((x, u) => x.pausar(u, p['id'], v == 'Pausar', hoy));
                });
              },
              itemBuilder: (_) => [
                for (final v in [d.pausado(p['id']) ? 'Reanudar' : 'Pausar', 'Editar desde hoy'])
                  PopupMenuItem(value: v, child: Text(trDato(v))),
              ],
            ),
          ),
      ];
    if (vista == 'Historial')
      return [
        if (d.tipo('Actividad').isEmpty) Text(tr('Aún no hay actividad.')),
        for (final r in d.tipo('Actividad').toList().reversed)
          ListTile(
            title: Text('${trDato(r['titulo'])}, ${trDato(r['estado']).toLowerCase()}'),
            subtitle: Text('${r['usuario']}, ${r['instante'].substring(0, 10)}\n${trDato(r['nota'])}'),
            trailing: r['evidencia'] == null
                ? null
                : IconButton(
                    tooltip: tr('Recuperar soporte'),
                    icon: const Icono(Iconos.adjunto),
                    onPressed: () => ejecutar(() async {
                      final bytes = await almacen.adjunto(r['evidencia']);
                      if (!mounted) return;
                      await entregarArchivo(
                      context,
                      'Agenda_${r['id']}_${r['archivo']}'.replaceAll(
                        RegExp(r'[^A-Za-z0-9_.-]'),
                        '_',
                      ),
                      bytes,
                      'application/octet-stream',
                    );
                    }),
                  ),
          ),
      ];
    final hasta = switch (vista) {
      'Calendario' => elegida,
      'Hoy' || 'Vencidas' => hoy,
      'Semana' => mover(hoy, 6),
      'Mes' => DateTime(hoy.year, hoy.month + 1, 0),
      _ => mover(hoy, 366),
    };
    final lista = d.agenda(hasta).where((c) {
      if (!almacen.puede(Permiso.ver) && !_atiende(c)) return false;
      return switch (vista) {
        'Calendario' => c.vence == elegida,
        'Hoy' => c.vence == hoy,
        'Vencidas' => c.vence.isBefore(hoy),
        'Semana' => !c.vence.isBefore(hoy),
        'Mes' => c.vence.month == hoy.month && c.vence.year == hoy.year,
        _ => true,
      };
    }).toList();
    return [
      if (vista == 'Calendario')
        CalendarDatePicker(
          initialDate: elegida,
          firstDate: DateTime(1900),
          lastDate: DateTime(2200, 12, 31),
          onDateChanged: (v) => setState(() => elegida = v),
        ),
      if (vista == 'Próximas') Text(tr('Atrasos y próximos 12 meses')),
      if (lista.isEmpty)
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text(tr('Sin actividades pendientes en este período.')),
        ),
      if (lista.isNotEmpty)
        Grupo([
          for (final c in lista)
            Renglon(
              trDato(c.titulo),
              icono: c.clase == 'Tarea'
                  ? Iconos.completada
                  : c.clase == 'Ingreso'
                  ? Iconos.ingreso
                  : Iconos.egreso,
              color: c.vence.isBefore(hoy) ? Theme.of(context).colorScheme.error : null,
              nota:
                  tr('{0} {1}\n{2}, prioridad {3}', [fechaBreve(c.vence), trDato(c.situacion(hoy)), trDato(c.plan['responsable']), trDato(c.plan['prioridad']).toLowerCase()]),
              monto: c.clase == 'Tarea' || d.sugerencia(c) == 0 ? null : d.sugerencia(c),
              alTocar: () => ejecutar(() => atender(c)),
            ),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final admin = almacen.puede(Permiso.registrar);
      return Scaffold(
        appBar: AppBar(
          title: Text(tr('Agenda')),
          actions: [
            if (admin)
              IconButton(
                tooltip: tr('Preferencias'),
                onPressed: () => abrir(context, const PreferenciasAgenda()),
                icon: const Icono(Iconos.avisos),
              ),
            if (admin)
              PopupMenuButton<String>(
                tooltip: tr('Nueva actividad'),
                icon: const Icono(Iconos.agregar),
                onSelected: crear,
                itemBuilder: (_) => [
                  for (final k in ['Tarea', 'Ingreso', 'Egreso', 'Plantilla'])
                    PopupMenuItem(value: k, child: Text(trDato(k))),
                ],
              ),
          ],
        ),
        body: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: margen(context, lado: 8, arriba: 8, abajo: 8),
              child: Row(
                children: [
                  for (final v in [
                    'Próximas',
                    'Hoy',
                    'Semana',
                    'Mes',
                    'Vencidas',
                    'Calendario',
                    if (almacen.puede(Permiso.ver)) ...['Alertas', 'Series', 'Historial', 'Proyección'],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(trDato(v)),
                        selected: vista == v,
                        onSelected: (_) => setState(() => vista = v),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: ValueKey(vista),
                padding: margen(context, lado: 12, arriba: 12, abajo: 12),
                children: elementos(),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class PreferenciasAgenda extends StatefulWidget {
  const PreferenciasAgenda({super.key});
  @override
  State<PreferenciasAgenda> createState() => _Preferencias();
}

class _Preferencias extends State<PreferenciasAgenda> {
  late final Ficha p = Map.of(almacen.datos.preferencias);
  bool guardando = false;
  Widget opcion(String clave, String titulo, [bool defecto = false]) => SwitchListTile(
    title: Text(titulo),
    value: p[clave] ?? defecto,
    onChanged: (v) => setState(() => p[clave] = v),
  );
  Widget hora(String clave, String titulo, int inicial) => Selector(
    etiqueta: titulo,
    valor: '${p[clave] ?? inicial}',
    opciones: {for (var i = 0; i < 24; i++) '$i': horaAgenda(i * 60)},
    alCambiar: (v) => setState(() => p[clave] = int.parse(v)),
  );
  Widget _horaResumen() {
    final minuto = minutoResumen(p);
    final hoy = DateTime(2000);
    final (fecha, llega) = trasSilencio(p, hoy, minuto);
    return ListTile(
      leading: const Icono(Iconos.hora),
      title: Text(tr('Hora del aviso')),
      subtitle: llega == minuto
          ? null
          : Text(
              fecha == hoy
                  ? tr('Cae en el horario de silencio: llegará a las {0}', [horaAgenda(llega)])
                  : tr('Cae en el horario de silencio: llegará a las {0} del día siguiente', [
                      horaAgenda(llega),
                    ]),
            ),
      trailing: Text(horaAgenda(minuto)),
      onTap: () async {
        final t = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: minuto ~/ 60, minute: minuto % 60),
        );
        if (t != null && mounted) setState(() => p['minutoResumen'] = t.hour * 60 + t.minute);
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Preferencias'))),
    body: ListView(
      padding: margen(context, arriba: 16, abajo: 16),
      children: [
        opcion('activo', tr('Notificaciones del dispositivo')),
        Text(
          tr('Los avisos solo indican que hay que revisar la agenda. Nunca incluyen nombres ni montos.'),
        ),
        opcion('Tarea', tr('Avisos de tareas'), true),
        opcion('Ingreso', tr('Avisos de ingresos'), true),
        opcion('Egreso', tr('Avisos de egresos'), true),
        opcion('sonido', tr('Sonido y vibración'), true),
        opcion('resumen', tr('Aviso si hay pendientes')),
        if (p['resumen'] == true) _horaResumen(),
        hora('silencio', tr('Inicio de silencio'), 21),
        hora('despertar', tr('Fin de silencio'), 7),
        Text(tr('Use la misma hora para desactivar el silencio.')),
        ValueListenableBuilder<String>(
          valueListenable: avisos.estado,
          builder: (_, v, _) => Text(v),
        ),
        FilledButton(
          onPressed: guardando
              ? null
              : () async {
                  setState(() => guardando = true);
                  await intentar(context, () async {
                    await almacen.operar((x, u) => x.registrar('Avisos', u, p));
                    await avisos.programar(pedir: true);
                    if (context.mounted) aviso(context, tr('Preferencias guardadas'));
                  });
                  if (mounted) setState(() => guardando = false);
                },
          child: Text(tr('Guardar preferencias')),
        ),
      ],
    ),
  );
}
