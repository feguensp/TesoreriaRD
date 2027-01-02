import 'dart:convert';

import 'package:flutter/material.dart';
import '../agenda.dart';
import '../almacen.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../permisos.dart';
import '../modelos.dart';
import 'adaptable.dart';
import 'aportantes.dart';
import 'comunes.dart';
import 'iconos.dart';

Future<DateTime?> fechaAgenda(BuildContext context, DateTime valor) => showDatePicker(
  context: context,
  initialDate: valor,
  firstDate: DateTime(1900),
  lastDate: DateTime(2200, 12, 31),
);
String horaAgenda(int minutos) =>
    '${(minutos ~/ 60).toString().padLeft(2, '0')}:${(minutos % 60).toString().padLeft(2, '0')}';

class EditarPrograma extends StatefulWidget {
  const EditarPrograma({super.key, this.base, this.plantilla, this.clase = 'Tarea'});
  final Ficha? base;
  final String? plantilla;
  final String clase;
  @override
  State<EditarPrograma> createState() => _Editor();
}

class _Editor extends State<EditarPrograma> with AvisaAlSalir {
  @override
  bool get guardando => ocupado;
  @override
  List<Object?> get valores => [
    jsonEncode(p),
    (avisos.toList()..sort()).join(','),
    for (final c in controles.values) c.text,
  ];

  late final Ficha p;
  late final DateTime hoy;
  final controles = <String, TextEditingController>{};
  final avisos = <int>{};
  bool ocupado = false;
  bool get movimiento => p['clase'] != 'Tarea';
  bool get ingreso => p['clase'] == 'Ingreso';
  Libro get l => almacen.libro;
  @override
  void initState() {
    super.initState();
    hoy = dia(DateTime.now());
    final plantilla = widget.plantilla ?? '';
    final inicio = fechaSugerida(plantilla, hoy);
    p = {
      'clase': widget.clase,
      'titulo': plantilla,
      'inicio': fechaIso(inicio),
      'fin': '',
      'prioridad': 'Normal',
      'minutos': 480,
      'frecuencia': plantillas[plantilla] ?? (widget.clase == 'Tarea' ? 'Una vez' : 'Mensual'),
      'regla': plantillas[plantilla] == 'Trimestral' ? reglas[1] : reglas.first,
      'intervalo': 1,
      'responsable': 'Tesorería',
      'categoria': 'General',
      'cuenta': widget.clase == 'Tarea' ? '' : l.cuentas.first.id,
      'modo': 'Fijo',
      'metodo': 'Efectivo',
      'depto': '',
      'concepto': widget.clase == 'Ingreso'
          ? l.conceptos.first.id
          : l.categorias.firstWhere((e) => e.id != idRemesa).id,
      ...?widget.base,
    };
    if (DateTime.parse(p['inicio']).isBefore(hoy) && widget.base != null) {
      final siguiente = fechas(
        p,
        DateTime(hoy.year + 5),
      ).where((f) => !f.isBefore(hoy)).firstOrNull;
      p['inicio'] = fechaIso(siguiente ?? hoy);
    }
    avisos.addAll((p['avisos'] as List? ?? [1, 0]).cast<int>());
    for (final k in ['titulo', 'nota', 'persona', 'personaId', 'acta', 'intervalo', 'monto']) {
      controles[k] = TextEditingController(
        text: switch (k) {
          'monto' => p[k] == null ? '' : montoEditable(p[k]),
          'titulo' => trDato(p[k]),
          _ => '${p[k] ?? ''}',
        },
      );
    }
  }

  @override
  void dispose() {
    for (final c in controles.values) c.dispose();
    super.dispose();
  }

  Widget selector(String clave, String titulo, Map<String, String> opciones) {
    if (!opciones.containsKey(p[clave])) p[clave] = opciones.keys.first;
    return Selector(
      key: ValueKey('$clave:${p[clave]}'),
      etiqueta: titulo,
      valor: p[clave],
      opciones: opciones,
      alCambiar: (v) => setState(() => p[clave] = v),
    );
  }

  Widget lista(String k, String titulo, Iterable<String> valores) =>
      selector(k, titulo, {for (final v in valores) v: trDato(v)});
  Widget fecha(String clave, String nombre) {
    final actual = DateTime.tryParse(p[clave]);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(nombre),
      subtitle: Text(actual == null ? tr('Sin fecha final') : fechaCorta(actual)),
      leading: const Icono(Iconos.fecha),
      trailing: clave == 'fin' && actual != null
          ? IconButton(
              tooltip: tr('Quitar fecha final'),
              onPressed: () => setState(() => p[clave] = ''),
              icon: const Icono(Iconos.quitar),
            )
          : null,
      onTap: () async {
        final f = await fechaAgenda(context, actual ?? DateTime.parse(p['inicio']));
        if (f != null && mounted) setState(() => p[clave] = fechaIso(f));
      },
    );
  }

  Future<void> guardar() async {
    if (ocupado) return;
    setState(() => ocupado = true);
    try {
      final resultado = Ficha.from(p);
      for (final k in ['titulo', 'nota', 'persona', 'personaId', 'acta'])
        resultado[k] = controles[k]!.text.trim();
      // El título de una plantilla se muestra traducido, pero se guarda el original.
      if (resultado['titulo'] == trDato(p['titulo'])) resultado['titulo'] = p['titulo'];
      resultado['intervalo'] = (p['frecuencia'] as String).startsWith('Cada N')
          ? int.tryParse(controles['intervalo']!.text) ?? 0
          : 1;
      resultado['avisos'] = avisos.toList();
      if (movimiento) {
        exigir(resultado['persona'].isNotEmpty, tr('Indique el nombre'));
        resultado['monto'] = p['modo'] == 'Variable' ? 0 : leerMonto(controles['monto']!.text) ?? 0;
      }
      if (widget.base != null) {
        exigir(
          !DateTime.parse(resultado['inicio']).isBefore(hoy),
          tr('La nueva serie debe comenzar hoy o después'),
        );
        resultado['reemplaza'] = widget.base!['id'];
      }
      if (resultado['frecuencia'] == 'Una vez') resultado['fin'] = '';
      validarPlan(resultado);
      exigir(
        fechas(resultado, DateTime(2200, 12, 31)).isNotEmpty,
        tr('La regla no produce fechas en ese intervalo'),
      );
      await almacen.operar((d, u) {
        if (widget.base != null && !d.pausado(widget.base!['id']))
          d.pausar(u, widget.base!['id'], true, hoy);
        d.programar(u, resultado);
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) aviso(context, e is StateError ? e.message : tr('No se guardó la programación: {0}', [e]));
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final frecuencia = p['frecuencia'] as String;
    final mensual = frecuencias[frecuencia]! > 0;
    return protegido(Scaffold(
      appBar: AppBar(title: Text(widget.base != null ? tr('Editar desde hoy') : tr('Nueva actividad'))),
      body: ListView(
        padding: margen(context, arriba: 16, abajo: 16),
        children: [
          if (widget.base != null)
            Text(
              tr('Se pausará la serie anterior desde hoy. Se conservan sus tareas atrasadas y los cambios individuales.'),
            ),
          Text(trDato(p['clase']), style: Theme.of(context).textTheme.titleLarge),
          Campo(tr('Título'), controles['titulo']!),
          if (!movimiento) ...[
            lista('categoria', tr('Categoría'), [
              'General',
              'Bancos',
              'Informes',
              'Remesas',
              'Conteo',
              'Auditoría',
              'Respaldo',
            ]),
            lista('responsable', tr('Responsable'), {
              'Tesorería',
              for (final perfil in almacen.datos.tipo('Perfil'))
                // Quien solo consulta no puede completarlas.
                if (permisosDeRol[perfil['rol']]!.contains(Permiso.contar))
                  perfil['nombre'] as String,
              // Puede ser de alguien que después cambió de rol.
              p['responsable'] as String,
            }),
            selector('cuenta', tr('Cuenta relacionada'), {
              '': tr('Ninguna'),
              for (final c in l.cuentas) c.id: c.rotulo,
            }),
            SwitchListTile(
              title: Text(tr('Exigir antes del cierre mensual')),
              value: p['bloquea'] == true,
              onChanged: (v) => setState(() => p['bloquea'] = v),
            ),
          ] else ...[
            Text(tr('El registro contable requiere confirmación.')),
            if (ingreso)
              CampoAportante(nombre: controles['persona']!, codigo: controles['personaId']!)
            else
              CampoBeneficiario(controles['persona']!),
            if (ingreso)
              Campo(tr('Código del aportante (opcional)'), controles['personaId']!)
            else
              Campo(tr('Acta de junta (opcional)'), controles['acta']!),
            selector(
              'concepto',
              ingreso ? tr('Concepto') : tr('Categoría'),
              ingreso
                  ? {for (final c in l.conceptos) c.id: c.rotulo}
                  : {
                      for (final c in l.categorias)
                        if (c.id != idRemesa) c.id: c.rotulo,
                    },
            ),
            selector('depto', tr('Departamento'), {
              '': ingreso ? tr('Según el concepto') : tr('Gastos generales'),
              for (final f in l.departamentos) f.id: f.rotulo,
            }),
            selector('cuenta', tr('Cuenta'), {for (final c in l.cuentas) c.id: c.rotulo}),
            lista('metodo', tr('Método'), metodosPago),
            if (!ingreso)
              SwitchListTile(
                title: Text(tr('Exento de impuesto bancario')),
                value: p['exento'] == true,
                onChanged: (v) => setState(() => p['exento'] = v),
              ),
            lista('modo', tr('Monto'), ['Fijo', 'Variable', 'Estimado', 'Promedio']),
            if (p['modo'] != 'Variable')
              Campo(
                p['modo'] == 'Promedio' ? tr('Monto inicial en RD\$') : tr('Monto en RD\$'),
                controles['monto']!,
                numero: true,
              ),
          ],
          lista('prioridad', tr('Prioridad'), ['Alta', 'Normal', 'Baja']),
          Campo(tr('Notas (opcional)'), controles['nota']!),
          const Divider(),
          fecha('inicio', tr('Primera fecha')),
          lista('frecuencia', tr('Repetición'), frecuencias.keys),
          if (frecuencia.startsWith('Cada N'))
            Campo(tr('Intervalo (N)'), controles['intervalo']!, teclado: TextInputType.number),
          if (mensual) ...[
            lista('regla', tr('Día del mes'), reglas),
            if (reglas.indexOf(p['regla']) >= 2)
              Text(
                tr('Día elegido según la primera fecha: {0}.', [diaEnFrase(DateTime.parse(p['inicio']).weekday)]),
              ),
          ],
          if (frecuencia != 'Una vez') fecha('fin', tr('Finaliza')),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icono(Iconos.hora),
            title: Text(tr('Hora del aviso')),
            trailing: Text(horaAgenda(p['minutos'])),
            onTap: () async {
              final t = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(
                  hour: p['minutos'] ~/ 60,
                  minute: (p['minutos'] as int) % 60,
                ),
              );
              if (t != null && mounted) setState(() => p['minutos'] = t.hour * 60 + t.minute);
            },
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final n in [7, 3, 1, 0])
                FilterChip(
                  label: Text(
                    n == 0
                        ? tr('El mismo día')
                        : n == 1
                        ? tr('1 día antes')
                        : tr('{0} días antes', [n]),
                  ),
                  selected: avisos.contains(n),
                  onSelected: (v) => setState(() {
                    if (v) {
                      avisos.add(n);
                    } else {
                      avisos.remove(n);
                    }
                  }),
                ),
            ],
          ),
          SwitchListTile(
            title: Text(tr('Repetir a diario si se vence')),
            value: p['insistir'] == true,
            onChanged: (v) => setState(() => p['insistir'] = v),
          ),
          if (almacen.datos.preferencias['activo'] != true)
            Text(
              tr('Avisos del dispositivo desactivados. Puede activarlos en Agenda > Preferencias.'),
            ),
          const SizedBox(height: 16),
          FilledButton(onPressed: ocupado ? null : guardar, child: Text(tr('Guardar actividad'))),
        ],
      ),
    ));
  }
}
