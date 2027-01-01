import 'dart:convert';
import 'package:flutter/material.dart';
import '../almacen.dart';
import '../aportantes.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../modelos.dart';
import '../pdf.dart';
import 'comunes.dart';
import 'acceso.dart';
import 'iconos.dart';

typedef Opciones = Map<String, String>;
typedef Valores = Map<String, String>;

// Cada selector devuelve el identificador, aunque los nombres coincidan.
Future<Valores?> pedir(
  BuildContext context,
  String titulo,
  Map<String, Opciones?> campos, {
  String nota = '',
  String boton = 'Guardar',
  Set<String> opcionales = const {},
  Valores iniciales = const {},
  Set<String> claves = const {},
  Set<String> importes = const {},
  Opciones? seleccion,
  Set<String>? marcados,
}) async {
  for (final e in campos.entries) {
    if (e.value != null && e.value!.isEmpty) {
      aviso(context, 'No hay opciones para ${e.key}');
      return null;
    }
  }
  final valores = <String, String>{
    for (final e in campos.entries) e.key: iniciales[e.key] ?? e.value?.keys.first ?? '',
  };
  final form = GlobalKey<FormState>();
  return showDialog<Valores>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, actualizar) => AlertDialog(
        title: Text(titulo),
        scrollable: true,
        content: SizedBox(
          width: 420,
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (nota.isNotEmpty) Text(nota),
                for (final e in campos.entries)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Etiquetado(
                      e.key,
                      e.value == null
                          ? TextFormField(
                              initialValue: valores[e.key],
                              obscureText: claves.contains(e.key),
                              autocorrect: false,
                              enableSuggestions: false,
                              keyboardType: importes.contains(e.key)
                                  ? const TextInputType.numberWithOptions(decimal: true)
                                  : TextInputType.text,
                              onChanged: (v) =>
                                  valores[e.key] = claves.contains(e.key) ? v : v.trim(),
                              validator: (v) =>
                                  !opcionales.contains(e.key) && (v == null || v.trim().isEmpty)
                                  ? 'Campo obligatorio'
                                  : importes.contains(e.key) && (leerMonto(v ?? '') ?? -1) < 0
                                  ? 'Revise el monto'
                                  : null,
                            )
                          : DropdownButtonFormField<String>(
                              icon: const Icono(Iconos.abajo, tamano: 20),
                              style: Theme.of(context).textTheme.bodyLarge,
                              initialValue: valores[e.key],
                              isExpanded: true,
                              items: [
                                for (final o in e.value!.entries)
                                  DropdownMenuItem(
                                    value: o.key,
                                    child: Text(o.value, overflow: TextOverflow.ellipsis),
                                  ),
                              ],
                              onChanged: (v) => valores[e.key] = v!,
                            ),
                    ),
                  ),
                if (seleccion != null)
                  for (final o in seleccion.entries)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(o.value),
                      value: marcados!.contains(o.key),
                      onChanged: (v) => actualizar(() {
                        if (v == true) {
                          marcados.add(o.key);
                        } else {
                          marcados.remove(o.key);
                        }
                      }),
                    ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, valores);
            },
            child: Text(boton),
          ),
        ],
      ),
    ),
  );
}

Future<void> intentar(BuildContext context, Future<void> Function() tarea) async {
  try {
    await tarea();
  } catch (e) {
    if (context.mounted)
      aviso(context, mensajeError(e));
  }
}

enum Seccion {
  cotejo('Cotejo con el campo', Iconos.cotejo),
  remesas('Pagos y acuses de la remesa', Iconos.remesa),
  perfiles('Perfiles y claves', Iconos.perfiles),
  historial('Bitácora de cambios', Iconos.historial),
  presupuesto('Presupuesto y ejecución', Iconos.presupuesto),
  solicitudes('Solicitudes de gasto', Iconos.recibo),
  aportes('Estado de aportes', Iconos.persona);

  const Seccion(this.titulo, this.icono);
  final String titulo;
  final Dibujo icono;
}

class GestionLocal extends StatefulWidget {
  const GestionLocal(this.seccion, {super.key});
  final Seccion seccion;
  @override
  State<GestionLocal> createState() => _GestionLocalState();
}

class _GestionLocalState extends State<GestionLocal> {
  Datos get d => almacen.datos;
  Libro get l => d.libro;
  Opciones get deptos => {for (final x in l.departamentos) x.id: x.nombre};
  Opciones get mesesLibro => {for (var i = 1; i <= 12; i++) '$i': meses[i - 1]};
  bool ocupado = false;
  Future<void> ejecutar(Future<void> Function() fn) async {
    if (ocupado) return;
    setState(() => ocupado = true);
    try {
      await intentar(context, fn);
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Widget accion(String nombre, Future<void> Function() fn) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: OutlinedButton(onPressed: ocupado ? null : () => ejecutar(fn), child: Text(nombre)),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      if (!almacen.autorizado) return const Acceso();
      return Scaffold(
        appBar: AppBar(title: Text(widget.seccion.titulo)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            if (ocupado) const LinearProgressIndicator(),
            ...switch (widget.seccion) {
              Seccion.cotejo => cotejo(),
              Seccion.remesas => remesas(),
              Seccion.perfiles => perfiles(),
              Seccion.historial => historial(),
              Seccion.presupuesto => presupuesto(),
              Seccion.solicitudes => solicitudes(),
              Seccion.aportes => aportes(),
            },
          ],
        ),
      );
    },
  );

  List<Widget> perfiles() => [
    const Text(
      'Cree primero un perfil de tesorería. Al reiniciar se solicitará la clave. Guárdela fuera del teléfono. Cierre sesión antes de entregar el equipo.',
    ),
    accion('Crear perfil', () async {
      final v = await pedir(
        context,
        'Nuevo perfil',
        {
          'Nombre': null,
          'Rol': {
            'Tesorería': 'Tesorería',
            if (almacen.conPerfiles) ...{'Conteo': 'Conteo', 'Revisión': 'Revisión'},
          },
          'Clave': null,
          'Repetir clave': null,
        },
        nota: 'Mínimo 12 caracteres',
        claves: {'Clave', 'Repetir clave'},
      );
      if (v == null) return;
      exigir(v['Clave'] == v['Repetir clave'], 'Las claves no coinciden');
      await almacen.crearPerfil(v['Nombre']!, v['Rol']!, v['Clave']!);
    }),
    const SizedBox(height: 12),
    if (almacen.conPerfiles)
      Grupo([
        for (final p in d.tipo('Perfil'))
          Renglon(p['nombre'], inicial: Iniciales(p['nombre']), nota: p['rol']),
      ]),
  ];

  List<Widget> historial() => [
    if (d.registros.isEmpty) const Text('Sin operaciones registradas'),
    for (final r in d.registros.reversed)
      ExpansionTile(
        title: Text('${r['tipo']}, ${r['accion'] ?? r['periodo'] ?? r['usuario']}'),
        subtitle: Text('${r['usuario']}, ${r['instante'].substring(0, 16).replaceFirst('T', ' ')}'),
        children: [
          SelectableText(
            const JsonEncoder.withIndent('  ').convert(
              Map.of(r)
                ..remove('prueba')
                ..remove('informe')
                ..remove('evidencia')
                ..remove('soporte'),
            ),
          ),
        ],
      ),
  ];

  List<Widget> cotejo() => [
    const Text(
      'Elija el primer día del período de siete días. Use el código del campo para cada concepto. Se conserva cada revisión.',
    ),
    accion('Comparar con el campo', () async {
      final fecha = await elegirFecha(context, null);
      if (fecha == null || !mounted) return;
      final locales = d.semana(fecha);
      final v = await pedir(
        context,
        'Semana del ${fechaCorta(fecha)}',
        {
          'Concepto': {
            for (final c in l.conceptos) c.id: '${c.nombre}, ${rd(locales[c.id] ?? 0)}',
          },
          'Código del campo': null,
          'Reportado': null,
        },
        importes: {'Reportado'},
      );
      if (v != null)
        await almacen.operar(
          (x, u) => x.cotejar(
            u,
            fecha,
            v['Concepto']!,
            v['Código del campo']!,
            leerMonto(v['Reportado']!)!,
          ),
        );
    }),
    for (final semana in d.delAnio('Cotejo').map((r) => r['inicio'] as String).toSet()) ...[
      accion('Exportar la semana del ${diaDelMes(DateTime.parse(semana))}', () async {
        final filas = ultimos(semana);
        final texto = [
          'Semana,Código,Local DOP,Reportado DOP,Diferencia DOP',
          for (final r in filas)
            '$semana,"${r['codigo']}",${montoEditable(r['local'])},${montoEditable(r['reportado'])},${montoEditable(r['diferencia'])}',
        ].join('\r\n');
        await entregarArchivo(
          context,
          'Cotejo_$semana.csv',
          utf8.encode('\uFEFF$texto'),
          'text/csv',
        );
      }),
      for (final r in ultimos(semana))
        Renglon(
          '${r['codigo']} ${l.nombreConcepto(r['concepto'])}',
          nota: 'Libro ${cifra(r['local'])}, campo ${cifra(r['reportado'])}',
          cola: Cifra(r['diferencia'], alerta: true),
        ),
    ],
  ];
  Iterable<Ficha> ultimos(String semana) => {
    for (final r in d.delAnio('Cotejo').where((r) => r['inicio'] == semana)) r['concepto']: r,
  }.values;

  List<Widget> remesas() => [
    const Text(
      'Vincule un egreso de remesa existente al mes de origen. Los saldos de esta vista corresponden a los pagos vinculados.',
    ),
    accion('Aplicar pago', () async {
      final pagos = l.egresos.where(
        (e) => e.categoriaId == idRemesa && !d.tipo('Remesa').any((p) => p['egreso'] == e.id),
      );
      final v = await pedir(context, 'Aplicar pago registrado', {
        'Egreso': {
          for (final e in pagos) e.id: '${fechaBreve(e.fecha)} ${e.comprobante}, ${rd(e.monto)}',
        },
        'Período': {
          for (final p in periodosRemesa())
            if (d.obligado(p) > d.enviado(p)) p: '$p, ${rd(d.obligado(p) - d.enviado(p))}',
        },
        'Comprobante': null,
      });
      if (v != null)
        await almacen.operar(
          (x, u) => x.aplicarPago(
            u,
            x.libro.egresos.firstWhere((e) => e.id == v['Egreso']),
            v['Período']!,
            v['Comprobante']!,
          ),
        );
    }),
    for (final p in periodosRemesa())
      if (d.obligado(p) != 0 || d.enviado(p) != 0) ...[
        const Divider(),
        Text(
          '$p, pendiente ${rd(d.obligado(p) - d.enviado(p))}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text('Enviado ${rd(d.enviado(p))}, confirmado ${rd(d.enviado(p, confirmado: true))}'),
        for (final r in d.tipo('Remesa').where((r) => r['periodo'] == p)) ...[
          Text('${r['fecha']}, ${r['comprobante']}, ${rd(r['monto'])}'),
          if (!d.tipo('Acuse').any((a) => a['pago'] == r['id']))
            accion('Registrar acuse', () async {
              final v = await pedir(context, 'Confirmación del campo', {'Acuse': null});
              if (v != null)
                await almacen.operar(
                  (x, u) => x.acusar(
                    u,
                    x.tipo('Remesa').firstWhere((a) => a['id'] == r['id']),
                    v['Acuse']!,
                  ),
                );
            })
          else
            Text('Acuse ${d.tipo('Acuse').firstWhere((a) => a['pago'] == r['id'])['acuse']}'),
        ],
      ],
  ];
  Iterable<String> periodosRemesa() sync* {
    for (final a in d.libros.keys) for (var m = 1; m <= 12; m++) yield periodoId(a, m);
  }

  List<Widget> presupuesto() => [
    const Align(alignment: Alignment.centerLeft, child: SelectorMes()),
    accion('Registrar presupuesto anual', () async {
      final v = await pedir(
        context,
        'Acuerdo de junta',
        {'Departamento': deptos, 'Monto': null, 'Acta': null},
        importes: {'Monto'},
      );
      if (v != null)
        await almacen.operar(
          (x, u) => x.presupuestar(u, v['Departamento']!, leerMonto(v['Monto']!)!, v['Acta']!),
        );
    }),
    const SizedBox(height: 12),
    Grupo([
      for (final s in Calculo(l).departamentos(almacen.mes))
        Builder(
          builder: (_) {
          final plan = d.delAnio('Presupuesto').where((r) => r['depto'] == s.depto.id).lastOrNull;
          return Renglon(
            s.depto.nombre,
            nota:
                '${plan == null ? 'Sin presupuesto' : 'Aprobado ${cifra(plan['monto'])}, acta ${plan['acta']}'}\n'
                'Gastado ${cifra(s.gastos)}, saldo ${cifra(s.saldo)}',
          );
        },
      ),
    ]),
  ];

  List<Widget> solicitudes() => [
    accion('Nueva solicitud', () async {
      final v = await pedir(
        context,
        'Solicitar gasto',
        {'Departamento': deptos, 'Beneficiario': null, 'Descripción': null, 'Monto': null},
        importes: {'Monto'},
        boton: 'Adjuntar soporte',
      );
      if (v == null) return;
      final soporte = await elegirSoporte();
      if (soporte == null) return;
      await almacen.operar(
        (x, u) => x.solicitar(
          u,
          v['Departamento']!,
          leerMonto(v['Monto']!)!,
          v['Beneficiario']!,
          v['Descripción']!,
          soporte.nombre,
          soporte.bytes,
        ),
      );
    }),
    for (final s in d.delAnio('Solicitud').toList().reversed)
      Builder(
        builder: (_) {
          final decision = d.tipo('Decisión').where((r) => r['solicitud'] == s['id']).firstOrNull;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Divider(),
              Text(
                '${s['beneficiario']}, ${rd(s['monto'])}, ${deptos[s['depto']]}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(s['descripcion']),
              accion('Ver soporte ${s['archivo']}', () async {
                final bytes = await almacen.adjunto(s['soporte']);
                if (!mounted) return;
                await entregarArchivo(
                  context,
                  'Soporte_${s['id']}_${s['archivo']}'.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_'),
                  bytes,
                  'application/octet-stream',
                );
              }),
              if (decision == null)
                for (final aprobar in [true, false])
                  accion(aprobar ? 'Aprobar y pagar en efectivo' : 'Rechazar', () async {
                    final fecha = aprobar ? await elegirFecha(context, null) : null;
                    if (!mounted || (aprobar && fecha == null)) return;
                    final v = await pedir(
                      context,
                      aprobar ? 'Aprobar y registrar egreso' : 'Rechazar solicitud',
                      {
                        'Acta': null,
                        if (aprobar) ...{
                          'Caja': {
                            for (final c in l.cuentas.where((c) => !c.esBanco)) c.id: c.nombre,
                          },
                          'Categoría': {
                            for (final c in l.categorias.where((c) => c.id != idRemesa))
                              c.id: c.nombre,
                          },
                        },
                      },
                      nota: '${s['beneficiario']}, ${rd(s['monto'])}',
                    );
                    if (v != null)
                      await almacen.operar(
                        (x, u) => x.resolver(
                          u,
                          x.delAnio('Solicitud').firstWhere((a) => a['id'] == s['id']),
                          aprobar,
                          v['Acta']!,
                          cuenta: v['Caja'] ?? '',
                          categoria: v['Categoría'] ?? '',
                          fecha: fecha,
                        ),
                      );
                  })
              else
                Text(
                  '${decision['aprobada'] ? 'Aprobada' : 'Rechazada'}, acta ${decision['acta']}',
                ),
            ],
          );
        },
      ),
  ];

  List<Widget> aportes() => [
    const Text(
      'Asigne un código único en cada sobre. Los aportes sin código o sin nombre no se incluyen.',
    ),
    accion('Preparar estado', () async {
      final v = await pedir(context, 'Estado de aportes', {
        'Aportante': {
          for (final i in l.ingresos)
            if (i.personaId.isNotEmpty && i.aportante.isNotEmpty)
              i.personaId: '${i.aportante}, ${i.personaId}',
        },
        'Desde': mesesLibro,
        'Hasta': mesesLibro,
      });
      if (v == null || !mounted) return;
      final filas = d.estado(v['Aportante']!, int.parse(v['Desde']!), int.parse(v['Hasta']!));
      final quien = d.nombreDeEstado(v['Aportante']!, filas);
      final total = filas.fold<int>(0, (n, i) => n + i.monto);
      final nombre = '$quien, código ${v['Aportante']}';
      final texto = [
        '${d.iglesia}. Estado de aportes ${l.anio}',
        nombre,
        'De ${mesesLibro[v['Desde']]} a ${mesesLibro[v['Hasta']]}',
        for (final i in filas)
          '${fechaBreve(i.fecha)} Recibo ${i.recibo}, ${l.nombreConcepto(i.conceptoId)}, ${rd(i.monto)}',
        'Total ${rd(total)}',
      ].join('\n');
      if (await confirmar(
            context,
            'Verifique el destinatario',
            '$texto\n\nEntregue el estado únicamente a $nombre.',
            boton: 'Continuar',
          ) &&
          mounted) {
        await generarPdf(
          context,
          'Aportes_${l.anio}_${nuevoId()}.pdf',
          () => pdfEstadoIndividual(
            d,
            v['Aportante']!,
            int.parse(v['Desde']!),
            int.parse(v['Hasta']!),
            logo: almacen.logo,
          ),
        );
      }
    }),
  ];
}
