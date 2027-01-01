import 'dart:convert';
import 'package:flutter/material.dart';
import '../agenda.dart';
import '../almacen.dart';
import '../avisos_android.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../modelos.dart';
import 'comunes.dart';
import 'editar_programa.dart';
import 'gestion_local.dart' show pedir, intentar;
import 'movimientos.dart';
import 'iconos.dart';

class ResumenAgenda extends StatelessWidget {
  const ResumenAgenda({super.key});
  @override
  Widget build(BuildContext context) {
    final hoy = dia(DateTime.now());
    final lista = almacen.datos.agenda(mover(hoy, 6));
    final vencidas = lista.where((c) => c.vence.isBefore(hoy)).length;
    final hoyTotal = lista.where((c) => c.vence == hoy).length;
    final proxima = lista.firstOrNull;
    return ListTile(
      leading: Badge.count(
        count: vencidas + hoyTotal,
        isLabelVisible: vencidas + hoyTotal > 0,
        child: const Icono(Iconos.avisos),
      ),
      title: Text('Agenda · $hoyTotal hoy · $vencidas vencidas'),
      subtitle: Text(
        proxima == null
            ? 'Sin pendientes en los próximos 7 días'
            : '${fechaCorta(proxima.vence)} · ${proxima.titulo}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icono(Iconos.siguiente),
      onTap: () => abrir(context, const PantallaAgenda()),
    );
  }
}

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
                  title: Text(e.key),
                  subtitle: Text(e.value),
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
        '${p['persona']} · ${l.nombreCuenta(p['cuenta'])} · ${p['metodo']}\n${ingreso ? l.nombreConcepto(p['concepto']) : l.nombreCategoria(p['concepto'])} · ${fechaCorta(fecha)}';
    final datos = await pedir(
      context,
      c.titulo,
      {'Monto real': null},
      iniciales: {if (sugerido > 0) 'Monto real': montoEditable(sugerido)},
      nota: detalle,
      importes: {'Monto real'},
      boton: 'Revisar',
    );
    if (!mounted || datos == null) return;
    final monto = leerMonto(datos['Monto real']!)!;
    exigir(monto > 0, 'Indique un monto positivo');
    final coincidencias = d.similares(c, fecha, monto);
    String? existente;
    if (coincidencias.isNotEmpty) {
      final elegir = await pedir(
        context,
        'Posible duplicado',
        {
          'Registro': {
            for (final e in coincidencias) e.$1: e.$2,
            'nuevo': 'Registrar otro movimiento',
          },
        },
        nota:
            'Hay registros del mismo mes por ${rd(monto)}. Vincular uno existente no cambia el saldo.',
        boton: 'Continuar',
      );
      if (elegir == null || !mounted) return;
      if (elegir['Registro'] != 'nuevo') existente = elegir['Registro'];
    }
    String referencia = '';
    if (existente == null) {
      final etiqueta = ingreso ? 'Recibo' : 'Comprobante';
      final ref = await pedir(
        context,
        'Confirmar ${c.clase.toLowerCase()}',
        {etiqueta: null},
        nota:
            '$detalle\nMonto: ${rd(monto)}${ingreso ? '' : '\nImpuesto: ${rd(Calculo(l).impuestoDe(p['cuenta'], p['metodo'], monto, p['exento'] == true))}'}',
        boton: 'Registrar',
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
                title: Text(c.titulo),
                subtitle: Text(
                  [
                    '${fechaCorta(c.vence)} · ${c.plan['responsable']} · ${c.plan['prioridad']}',
                    if (almacen.autorizado && (c.plan['cuenta'] ?? '') != '')
                      d.libro.nombreCuenta(c.plan['cuenta']),
                    c.plan['nota'] ?? '',
                    c.evento?['nota'] ?? '',
                  ].where((t) => t != '').join('\n'),
                ),
              ),
              for (final s in [
                if (c.clase == 'Tarea') 'Completar' else 'Confirmar movimiento',
                'En proceso',
                'Posponer',
                if (almacen.autorizado) 'Editar esta vez',
                'Omitir',
              ])
                ListTile(
                  title: Text(s),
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
        'Completar tarea',
        {
          'Nota': null,
          'Adjuntar soporte': {'no': 'No', 'si': 'Sí'},
        },
        opcionales: {'Nota'},
        boton: 'Completar',
      );
      if (v == null) return;
      nota = v['Nota']!;
      if (v['Adjuntar soporte'] == 'si') {
        final soporte = await elegirSoporte();
        if (soporte == null) return;
        archivo = soporte.nombre;
        evidencia = base64Encode(soporte.bytes);
      }
    } else if (opcion == 'Posponer') {
      nueva = await fechaAgenda(context, mover(c.vence.isAfter(hoy) ? c.vence : hoy, 1));
      if (nueva == null) return;
      exigir(nueva.isAfter(c.vence) && !nueva.isBefore(hoy), 'Elija una fecha posterior');
      estado = 'Pospuesta';
    } else if (opcion == 'Omitir') {
      final v = await pedir(context, 'Omitir esta vez', {'Motivo': null}, boton: 'Omitir');
      if (v == null) return;
      estado = 'Omitida';
      nota = v['Motivo']!;
    } else if (opcion == 'Editar esta vez') {
      final v = await pedir(
        context,
        'Solo esta fecha',
        {'Título': null, if (c.clase != 'Tarea') 'Monto': null},
        iniciales: {'Título': c.titulo, 'Monto': montoEditable(d.sugerencia(c))},
        importes: {'Monto'},
      );
      if (v == null) return;
      titulo = v['Título'];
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
      return [const Text('Abra el libro vigente para consultar la proyección.')];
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
              label: Text(n == 366 ? 'Fin de año' : '$n días'),
              selected: dias == n,
              onSelected: (_) => setState(() => dias = n),
            ),
        ],
      ),
      Text('${fechaCorta(desde)} – ${fechaCorta(hasta)}'),
      for (final e in {
        'Saldo registrado del libro': real.dinero,
        'Por remitir': real.pendiente,
        'Egresos previstos': proy.egresos,
        'Ingresos previstos': proy.ingresos,
        'Saldo local proyectado': base - proy.egresos + proy.ingresos,
      }.entries)
        ListTile(title: Text(e.key), trailing: Text(rd(e.value))),
      Text(
        'Incluye fondos designados. Se excluyen atrasos y ${proy.sinMonto} operaciones sin monto. Es una estimación, sin efecto contable.',
      ),
      const Divider(),
      for (final f in Calculo(l).departamentos(12))
        if (f.designado != 0)
          ListTile(
            title: Text(f.depto.nombre),
            subtitle: const Text('Aportes designados registrados'),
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
        if (avisos.isEmpty) const Text('Sin alertas para el mes seleccionado.'),
        for (final a in avisos) ListTile(leading: const Icono(Iconos.informacion), title: Text(a)),
      ];
    }
    if (vista == 'Series')
      return [
        if (d.programas.isEmpty) const Text('Cree una actividad desde el botón +.'),
        for (final p in d.programas.toList().reversed.where(
          (p) => !d.programas.any((r) => r['reemplaza'] == p['id']),
        ))
          ListTile(
            title: Text(p['titulo']),
            subtitle: Text(
              '${p['frecuencia']} · ${p['inicio']} · ${d.pausado(p['id']) ? 'Pausada' : 'Activa'}',
            ),
            trailing: PopupMenuButton<String>(
              icon: const Icono(Iconos.opciones),
              onSelected: (v) {
                if (v == 'Editar desde hoy') {
                  abrir(context, EditarPrograma(base: p));
                  return;
                }
                ejecutar(() async {
                  if (await confirmar(
                    context,
                    v,
                    'No se modificarán las fechas anteriores ni las que ya tienen actividad.',
                    boton: v,
                  ))
                    await almacen.operar((x, u) => x.pausar(u, p['id'], v == 'Pausar', hoy));
                });
              },
              itemBuilder: (_) => [
                for (final v in [d.pausado(p['id']) ? 'Reanudar' : 'Pausar', 'Editar desde hoy'])
                  PopupMenuItem(value: v, child: Text(v)),
              ],
            ),
          ),
      ];
    if (vista == 'Historial')
      return [
        if (d.tipo('Actividad').isEmpty) const Text('Aún no hay actividad.'),
        for (final r in d.tipo('Actividad').toList().reversed)
          ListTile(
            title: Text('${r['titulo']} · ${r['estado']}'),
            subtitle: Text('${r['usuario']} · ${r['instante'].substring(0, 10)}\n${r['nota']}'),
            trailing: r['evidencia'] == null
                ? null
                : IconButton(
                    tooltip: 'Recuperar soporte',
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
      if (!almacen.autorizado && (c.clase != 'Tarea' || c.plan['responsable'] != almacen.usuario))
        return false;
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
      if (vista == 'Próximas') const Text('Atrasos y próximos 12 meses'),
      if (lista.isEmpty)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text('Sin actividades pendientes en este período.'),
        ),
      for (final c in lista)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icono(
            c.clase == 'Tarea'
                ? Iconos.completada
                : c.clase == 'Ingreso'
                ? Iconos.ingreso
                : Iconos.egreso,
            color: c.vence.isBefore(hoy) ? Theme.of(context).colorScheme.error : null,
          ),
          title: Text(c.titulo),
          subtitle: Text(
            '${fechaCorta(c.vence)} · ${c.situacion(hoy)} · ${c.plan['prioridad']}\n${c.clase} · ${c.plan['responsable']}',
          ),
          trailing: c.clase == 'Tarea'
              ? null
              : Text(d.sugerencia(c) == 0 ? 'Variable' : rd(d.sugerencia(c))),
          onTap: () => ejecutar(() => atender(c)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final admin = almacen.autorizado;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Agenda'),
          actions: [
            if (admin)
              IconButton(
                tooltip: 'Preferencias',
                onPressed: () => abrir(context, const PreferenciasAgenda()),
                icon: const Icono(Iconos.avisos),
              ),
            if (admin)
              PopupMenuButton<String>(
                tooltip: 'Nueva actividad',
                icon: const Icono(Iconos.agregar),
                onSelected: crear,
                itemBuilder: (_) => [
                  for (final k in ['Tarea', 'Ingreso', 'Egreso', 'Plantilla'])
                    PopupMenuItem(value: k, child: Text(k)),
                ],
              ),
          ],
        ),
        body: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  for (final v in [
                    'Próximas',
                    'Hoy',
                    'Semana',
                    'Mes',
                    'Vencidas',
                    'Calendario',
                    if (admin) ...['Alertas', 'Series', 'Historial', 'Proyección'],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(v),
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
                padding: const EdgeInsets.all(12),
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
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Preferencias')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        opcion('activo', 'Notificaciones de Android'),
        const Text(
          'Los avisos solo indican que hay que revisar la agenda. Nunca incluyen nombres ni montos.',
        ),
        for (final k in ['Tarea', 'Ingreso', 'Egreso'])
          opcion(k, 'Avisos de ${k.toLowerCase()}s', true),
        opcion('sonido', 'Sonido y vibración', true),
        opcion('resumen', 'Aviso a las 8:00 si hay pendientes'),
        hora('silencio', 'Inicio de silencio', 21),
        hora('despertar', 'Fin de silencio', 7),
        const Text('Use la misma hora para desactivar el silencio.'),
        ValueListenableBuilder<String>(
          valueListenable: avisosAndroid.estado,
          builder: (_, v, _) => Text(v),
        ),
        FilledButton(
          onPressed: guardando
              ? null
              : () async {
                  setState(() => guardando = true);
                  await intentar(context, () async {
                    await almacen.operar((x, u) => x.registrar('Avisos', u, p));
                    await avisosAndroid.programar(pedir: true);
                    if (context.mounted) aviso(context, 'Preferencias guardadas');
                  });
                  if (mounted) setState(() => guardando = false);
                },
          child: const Text('Guardar preferencias'),
        ),
      ],
    ),
  );
}
