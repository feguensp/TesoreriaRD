import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../almacen.dart';
import '../agenda.dart';
import 'agenda.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../modelos.dart';
import '../pdf.dart';
import 'comunes.dart';
import 'configuracion.dart';
import 'conteo.dart';
import 'movimientos.dart';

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
                    child: e.value == null
                        ? TextFormField(
                            initialValue: valores[e.key],
                            obscureText: claves.contains(e.key),
                            autocorrect: false,
                            enableSuggestions: false,
                            keyboardType: importes.contains(e.key)
                                ? const TextInputType.numberWithOptions(decimal: true)
                                : TextInputType.text,
                            decoration: InputDecoration(labelText: e.key),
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
                            initialValue: valores[e.key],
                            isExpanded: true,
                            decoration: InputDecoration(labelText: e.key),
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
      aviso(context, e is StateError ? e.message : 'No se completó la operación: $e');
  }
}

class Acceso extends StatelessWidget {
  const Acceso({super.key});
  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final rol = almacen.rol;
    final r = Calculo(d.libro).resumen(almacen.mes);
    return Scaffold(
      appBar: AppBar(
        title: Text(rol == 'Bloqueado' ? 'Tesorería ACD' : '${almacen.usuario} · $rol'),
        actions: [
          IconButton(
            tooltip: 'Ajustes',
            onPressed: () => abrir(context, const PantallaConfiguracion()),
            icon: const Icon(Icons.settings_outlined),
          ),
          if (rol != 'Bloqueado')
            IconButton(
              onPressed: almacen.salir,
              tooltip: 'Cerrar sesión',
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (rol == 'Bloqueado') ...[
            const Text('Seleccione su perfil'),
            for (final p in d.tipo('Perfil'))
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(p['nombre']),
                subtitle: Text(p['rol']),
                onTap: () async {
                  final v = await pedir(
                    context,
                    p['nombre'],
                    {'Clave': null},
                    claves: {'Clave'},
                    boton: 'Entrar',
                  );
                  if (v != null && context.mounted)
                    await intentar(context, () => almacen.entrar(p['nombre'], v['Clave']!));
                },
              ),
          ],
          if (rol == 'Conteo')
            ListTile(
              title: const Text('Mis tareas'),
              onTap: () => abrir(context, const PantallaAgenda()),
            ),
          if (rol == 'Conteo')
            FilledButton.icon(
              icon: const Icon(Icons.calculate),
              label: const Text('Registrar conteo de culto'),
              onPressed: () => abrir(context, const FormConteo(auxiliar: true)),
            ),
          if (rol == 'Revisión') ...[
            SelectorMes(),
            Text('Acumulado a ${periodo(almacen.mes, d.activo)}'),
            for (final e in {
              'Ingresos': r.ingresos,
              'Gastos': r.gastosIglesia,
              'Por remitir': r.pendiente,
              'En cuentas': r.dinero,
            }.entries)
              ListTile(title: Text(e.key), trailing: Text(rd(e.value))),
            ExpansionTile(
              title: const Text('Cambios del libro'),
              children: [
                for (final r
                    in d.tipo('Movimiento').where((r) => r['libro'] == d.activo).toList().reversed)
                  ListTile(
                    title: Text('${r['accion']} · ${r['tabla']}'),
                    subtitle: Text(
                      '${r['usuario']} · ${r['instante'].substring(0, 10)}\n${r['anterior']?['monto'] == null ? '—' : rd(r['anterior']['monto'])} → ${r['actual']?['monto'] == null ? '—' : rd(r['actual']['monto'])}',
                    ),
                  ),
                for (final r in d.delAnio('Cierre'))
                  ListTile(
                    title: Text('${r['periodo']} · ${r['cerrado'] ? 'Cierre' : 'Reapertura'}'),
                    subtitle: Text(r['usuario']),
                  ),
              ],
            ),
            for (final s in Calculo(d.libro).departamentos(almacen.mes))
              ListTile(
                title: Text(s.depto.nombre),
                subtitle: const Text('Saldo disponible'),
                trailing: Text(rd(s.saldo)),
              ),
          ],
        ],
      ),
    );
  }
}

enum Seccion {
  lotes('Lotes y depósitos', Icons.inventory_2_outlined),
  cotejo('Cotejo semanal', Icons.compare_arrows),
  remesas('Expedientes de remesa', Icons.send_outlined),
  perfiles('Perfiles locales', Icons.manage_accounts),
  historial('Bitácora', Icons.history),
  cierres('Cierres mensuales', Icons.lock_clock_outlined),
  presupuesto('Presupuesto de junta', Icons.account_balance_wallet_outlined),
  solicitudes('Solicitudes de gasto', Icons.receipt_long),
  aportes('Estado individual', Icons.person_outline);

  const Seccion(this.titulo, this.icono);
  final String titulo;
  final IconData icono;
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
    child: FilledButton.tonal(onPressed: ocupado ? null : () => ejecutar(fn), child: Text(nombre)),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      if (!almacen.autorizado) return const Acceso();
      return Scaffold(
        appBar: AppBar(title: Text(widget.seccion.titulo)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (ocupado) const LinearProgressIndicator(),
            Text('Libro ${d.activo} · ${almacen.usuario}'),
            ...switch (widget.seccion) {
              Seccion.lotes => lotes(),
              Seccion.cotejo => cotejo(),
              Seccion.remesas => remesas(),
              Seccion.perfiles => perfiles(),
              Seccion.historial => historial(),
              Seccion.cierres => cierres(),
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
    for (final p in d.tipo('Perfil')) ListTile(title: Text(p['nombre']), subtitle: Text(p['rol'])),
  ];

  List<Widget> historial() => [
    if (d.registros.isEmpty) const Text('Sin operaciones registradas'),
    for (final r in d.registros.reversed)
      ExpansionTile(
        title: Text('${r['tipo']} · ${r['accion'] ?? r['periodo'] ?? r['usuario']}'),
        subtitle: Text('${r['instante'].substring(0, 16)} · ${r['usuario']}'),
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

  List<Widget> cierres() {
    final mes = almacen.mes;
    final p = periodoId(d.activo, mes);
    final cerrado = d.cerrado(p);
    final pendientes = d
        .agenda(DateTime(d.activo, mes + 1, 0))
        .where((c) => c.vence.year == d.activo)
        .toList();
    return [
      SelectorMes(),
      Text(
        cerrado
            ? 'Cerrado. Para modificar saldos anteriores, reabra primero el último cierre.'
            : 'El cierre protege los movimientos acumulados y los ajustes del libro.',
      ),
      accion(cerrado ? 'Reabrir mes' : 'Cerrar mes', () async {
        if (cerrado) {
          final v = await pedir(context, 'Reabrir $p', {'Motivo': null}, boton: 'Reabrir');
          if (v != null) await almacen.operar((x, u) => x.cierre(u, mes, motivo: v['Motivo']!));
        } else if (await confirmar(
          context,
          'Cerrar $p',
          'Se conservará una copia del informe mensual. Actividades pendientes: ${pendientes.length}.',
          boton: 'Cerrar mes',
        )) {
          final pdf = await pdfInformeMensual(d, mes);
          await almacen.operar((x, u) => x.cierre(u, mes, informe: base64Encode(pdf)));
        }
      }),
      for (final r in d.tipo('Cierre').where((r) => r['periodo'] == p).toList().reversed)
        ListTile(
          title: Text(r['cerrado'] ? 'Informe archivado' : 'Reapertura · ${r['motivo']}'),
          subtitle: Text('${r['usuario']} · ${r['instante']}'),
          trailing: r['cerrado']
              ? IconButton(
                  icon: const Icon(Icons.picture_as_pdf),
                  tooltip: 'Ver informe',
                  onPressed: () => entregarArchivo(
                    context,
                    'Cierre_${p}_${r['id']}.pdf',
                    base64Decode(r['informe']),
                    mimePdf,
                  ),
                )
              : null,
        ),
    ];
  }

  List<Widget> lotes() => [
    const Text(
      'Registre los sobres y la ofrenda suelta como ingresos. Deje el aportante vacío para la ofrenda anónima. Use un conteo por culto.',
    ),
    accion('Nuevo conteo', () async {
      abrir(context, const FormConteo());
    }),
    for (final c in l.conteos.where((c) => !d.delAnio('Lote').any((r) => r['conteo'] == c.id)))
      accion(
        'Cuadrar ${fechaCorta(c.fecha)} · ${rd(c.total)} · ${d.tipo('Conteo').where((r) => r['conteoId'] == c.id).firstOrNull?['culto'] ?? c.id}',
        () async {
          final ocupadas = d.asignadas;
          final disponibles = l.ingresos.where(
            (i) => fechaIso(i.fecha) == fechaIso(c.fecha) && !ocupadas.contains(i.id),
          );
          final grupos = <String, List<Ingreso>>{};
          for (final i in disponibles) {
            (grupos[i.sobreId.isEmpty ? i.id : i.sobreId] ??= []).add(i);
          }
          exigir(grupos.isNotEmpty, 'Registre primero los ingresos del culto');
          final elegidos = <String>{};
          final v = await pedir(
            context,
            'Cuadrar culto',
            {'Culto': null, 'Contado por': null, 'Revisado por': null},
            nota:
                'Efectivo ${rd(c.efectivo)} · Cheques ${rd(c.cheques)} · Transferencias ${rd(c.transferencia)}. Marque los sobres del culto.',
            seleccion: {
              for (final e in grupos.entries)
                e.key:
                    '${e.value.first.recibo} · ${e.value.first.aportante.isEmpty ? "Suelta" : e.value.first.aportante} · ${e.value.first.metodo} · ${rd(e.value.fold<int>(0, (a, i) => a + i.monto))}',
            },
            marcados: elegidos,
            boton: 'Confirmar',
          );
          if (v == null) return;
          final ids = elegidos.expand((k) => grupos[k]!.map((i) => i.id)).toSet();
          await almacen.operar(
            (x, u) => x.confirmarLote(
              u,
              x.libro.conteos.firstWhere((a) => a.id == c.id),
              v['Culto']!,
              v['Contado por']!,
              v['Revisado por']!,
              ids,
            ),
          );
        },
      ),
    for (final r in d.tipo('Lote').toList().reversed) ...[
      const Divider(),
      ListTile(
        title: Text('${r['fecha']} · ${r['culto']}'),
        subtitle: Text(r['responsables']),
        trailing: Text(rd(r['total'])),
      ),
      for (final t in d.tipo('Depósito').where((t) => t['lote'] == r['id']))
        Text('Depósito ${t['referencia']} · ${t['fecha']} · ${rd(t['monto'])}'),
      for (final caja in (r['cajas'] as Map).keys)
        if (d.porDepositar(r, caja) == 0)
          const Text('Efectivo depositado')
        else
          accion(
            'Depositar · ${l.nombreCuenta(caja)} · pendiente ${rd(d.porDepositar(r, caja))}',
            () async {
              final fecha = await elegirFecha(context, DateTime.parse(r['fecha']));
              if (fecha == null || !mounted) return;
              final v = await pedir(
                context,
                'Registrar depósito',
                {
                  'Banco': {for (final c in l.cuentas.where((c) => c.esBanco)) c.id: c.nombre},
                  'Monto': null,
                  'Referencia': null,
                },
                importes: {'Monto'},
              );
              if (v != null)
                await almacen.operar(
                  (x, u) => x.depositar(
                    u,
                    x.tipo('Lote').firstWhere((a) => a['id'] == r['id']),
                    caja,
                    v['Banco']!,
                    leerMonto(v['Monto']!)!,
                    fecha,
                    v['Referencia']!,
                  ),
                );
            },
          ),
    ],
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
            for (final c in l.conceptos) c.id: '${c.nombre} · ${rd(locales[c.id] ?? 0)}',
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
      accion('Exportar cotejo · $semana', () async {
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
        ListTile(
          title: Text('${r['codigo']} · ${l.nombreConcepto(r['concepto'])}'),
          subtitle: Text('Local ${rd(r['local'])} · Campo ${rd(r['reportado'])}'),
          trailing: Text(rd(r['diferencia'])),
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
          for (final e in pagos) e.id: '${fechaCorta(e.fecha)} · ${e.comprobante} · ${rd(e.monto)}',
        },
        'Período': {
          for (final p in periodosRemesa())
            if (d.obligado(p) > d.enviado(p)) p: '$p · ${rd(d.obligado(p) - d.enviado(p))}',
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
          '$p · Pendiente ${rd(d.obligado(p) - d.enviado(p))}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text('Enviado ${rd(d.enviado(p))} · Confirmado ${rd(d.enviado(p, confirmado: true))}'),
        for (final r in d.tipo('Remesa').where((r) => r['periodo'] == p)) ...[
          Text('${r['fecha']} · ${r['comprobante']} · ${rd(r['monto'])}'),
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
    SelectorMes(),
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
    for (final s in Calculo(l).departamentos(almacen.mes))
      Builder(
        builder: (_) {
          final plan = d.delAnio('Presupuesto').where((r) => r['depto'] == s.depto.id).lastOrNull;
          return ListTile(
            title: Text(s.depto.nombre),
            subtitle: Text(
              '${plan == null ? "Sin presupuesto" : "Aprobado ${rd(plan['monto'])} · Acta ${plan['acta']}"}\nEjecutado ${rd(s.gastos)} · Saldo del fondo ${rd(s.saldo)}',
            ),
          );
        },
      ),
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
      final f = await FilePicker.pickFile();
      if (f == null) return;
      final bytes = await f.readAsBytes();
      final nombre = f.name.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
      exigir(
        RegExp(r'\.(pdf|jpe?g|png)$', caseSensitive: false).hasMatch(nombre),
        'Adjunte un PDF, JPG o PNG',
      );
      await almacen.operar(
        (x, u) => x.solicitar(
          u,
          v['Departamento']!,
          leerMonto(v['Monto']!)!,
          v['Beneficiario']!,
          v['Descripción']!,
          nombre,
          bytes,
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
              Text('${s['beneficiario']} · ${rd(s['monto'])} · ${deptos[s['depto']]}'),
              Text(s['descripcion']),
              accion('Soporte · ${s['archivo']}', () async {
                await entregarArchivo(
                  context,
                  'Soporte_${s['id']}_${s['archivo']}'.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_'),
                  base64Decode(s['soporte']),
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
                      nota: '${s['beneficiario']} · ${rd(s['monto'])}',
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
                  '${decision['aprobada'] ? "Aprobada" : "Rechazada"} · Acta ${decision['acta']} ${decision['egreso'] ?? ""}',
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
              i.personaId: '${i.aportante} · ${i.personaId}',
        },
        'Desde': mesesLibro,
        'Hasta': mesesLibro,
      });
      if (v == null || !mounted) return;
      final filas = d.estado(v['Aportante']!, int.parse(v['Desde']!), int.parse(v['Hasta']!));
      exigir(filas.isNotEmpty, 'Sin aportes en el período');
      exigir(
        filas.map((i) => normal(i.aportante)).toSet().length == 1,
        'Hay nombres distintos bajo el mismo código. Revise los sobres',
      );
      final total = filas.fold<int>(0, (n, i) => n + i.monto);
      final nombre = '${filas.first.aportante} · ${v['Aportante']}';
      final texto = [
        '${d.iglesia} · Estado de aportes ${l.anio}',
        nombre,
        '${mesesLibro[v['Desde']]} – ${mesesLibro[v['Hasta']]}',
        for (final i in filas)
          '${fechaCorta(i.fecha)} · Recibo ${i.recibo} · ${l.nombreConcepto(i.conceptoId)} · ${rd(i.monto)}',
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
          ),
        );
      }
    }),
  ];
}
