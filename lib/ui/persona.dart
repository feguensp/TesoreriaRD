// Un aportante: sus sobres, sus datos y su estado de aportes.
import 'package:flutter/material.dart';

import '../almacen.dart';
import '../aportantes.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../permisos.dart';
import '../modelos.dart';
import '../pdf.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'formularios.dart';
import 'gestion_local.dart' show intentar, pedir;
import 'iconos.dart';

/// «Visita inactiva». Ser miembro activo es lo normal.
String describirAportante(Aportante a) => switch ((a.miembro, a.activo)) {
  (true, true) => tr('Miembro activo'),
  (true, false) => tr('Miembro inactivo'),
  (false, true) => tr('Visita'),
  (false, false) => tr('Visita inactiva'),
};

/// Elige entre miembro y visita. Con [valor] nulo no hay ninguno elegido.
class SelectorMiembro extends StatelessWidget {
  const SelectorMiembro(this.valor, this.alCambiar, {super.key});
  final bool? valor;
  final ValueChanged<bool> alCambiar;
  @override
  Widget build(BuildContext context) => SegmentedButton<bool>(
    showSelectedIcon: false,
    emptySelectionAllowed: valor == null,
    segments: [
      ButtonSegment(value: true, label: Text(tr('Miembro'))),
      ButtonSegment(value: false, label: Text(tr('Visita'))),
    ],
    selected: {?valor},
    onSelectionChanged: (v) => alCambiar(v.first),
  );
}

/// Pide nombre y apellido por separado, si es miembro o visita y, si hace falta, el código.
/// [conEstado] permite marcar como inactivo a quien ya está en el directorio.
Future<Aportante?> pedirPersona(
  BuildContext context,
  String titulo,
  Aportante? actual, {
  bool conCodigo = false,
  bool conEstado = false,
  String nota = '',
  String? boton,
}) async {
  var miembro = actual?.miembro ?? true, activo = actual?.activo ?? true;
  final v = await pedir(
    context,
    titulo,
    {'Nombre': null, 'Apellido': null, if (conCodigo) 'Código': null},
    opcionales: {'Apellido'},
    iniciales: {
      'Nombre': actual?.nombres ?? '',
      'Apellido': actual?.apellido ?? '',
      'Código': actual?.codigo ?? '',
    },
    nota: nota,
    boton: boton,
    extra: (refrescar) => [
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: SelectorMiembro(miembro, (v) {
          miembro = v;
          refrescar();
        }),
      ),
      if (conEstado)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('Activo')),
          subtitle: Text(tr('Si lo apaga, no se sugiere al registrar un sobre')),
          value: activo,
          onChanged: (v) {
            activo = v;
            refrescar();
          },
        ),
    ],
  );
  return v == null
      ? null
      : Aportante.partes(
          v['Código'] ?? actual?.codigo ?? '',
          v['Nombre']!,
          v['Apellido']!,
          activo: activo,
          miembro: miembro,
        );
}

Future<void> editarAportante(BuildContext context, Aportante a) => intentar(context, () async {
  final v = await pedirPersona(
    context,
    tr('Editar {0}', [a.codigo]),
    a,
    conEstado: true,
    nota: tr('Los sobres registrados conservan el nombre con que se anotaron.'),
  );
  if (v == null) return;
  await almacen.operar((d, u) => d.guardarAportante(u, v));
});

int _sobresDe(Iterable<Ingreso> filas) =>
    {for (final i in filas) i.sobreId.isEmpty ? i.id : i.sobreId}.length;

String _cuantosSobres(int n) => n == 1 ? tr('1 sobre') : tr('{0} sobres', [n]);

class PantallaAportante extends StatefulWidget {
  const PantallaAportante(this.codigo, {super.key});
  final String codigo;
  @override
  State<PantallaAportante> createState() => _PantallaAportanteState();
}

class _PantallaAportanteState extends State<PantallaAportante> {
  late int anio = almacen.datos.activo;
  int desde = 1;
  int hasta = 12;
  String concepto = '';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final d = almacen.datos;
      final a = d.aportante(widget.codigo);
      if (a == null) {
        return Scaffold(appBar: AppBar(), body: Center(child: Text(tr('Aportante no disponible'))));
      }
      final l = d.libros[anio] ?? d.libro;
      final enUso = l.anio == d.activo;
      final textos = Theme.of(context).textTheme;
      // La misma consulta del PDF: los totales coinciden.
      final periodo = d.estado(a.codigo, desde, hasta, de: l);
      final usados = {for (final i in d.estado(a.codigo, 1, 12, de: l)) i.conceptoId};
      final filas = periodo.where((i) => concepto.isEmpty || i.conceptoId == concepto).toList();
      final sobres = <String, List<Ingreso>>{};
      for (final i in filas) {
        (sobres[i.sobreId.isEmpty ? i.id : i.sobreId] ??= []).add(i);
      }
      final total = filas.fold(0, (n, i) => n + i.monto);
      final registro = a.registro;
      final nombresMes = {for (var m = 1; m <= 12; m++) '$m': meses[m - 1]};
      return Scaffold(
        appBar: AppBar(
          title: Text(tr('Aportante')),
          actions: [
            if (almacen.puede(Permiso.registrar))
              TextButton(onPressed: () => editarAportante(context, a), child: Text(tr('Editar'))),
            const SizedBox(width: 8),
          ],
        ),
        body: ListView(
          padding: margen(context),
          children: [
            Row(
              children: [
                Iniciales(a.nombre),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.nombre, style: textos.titleLarge),
                      Text(
                        registro == null
                            ? a.codigo
                            : tr('{0}, registrado el {1}', [a.codigo, fechaCorta(registro)]),
                        style: textos.bodySmall,
                      ),
                      Text(describirAportante(a), style: textos.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (d.libros.length > 1)
              Selector(
                etiqueta: tr('Año'),
                valor: '${l.anio}',
                opciones: {
                  for (final x in d.libros.keys.toList()..sort((a, b) => b - a)) '$x': '$x',
                },
                alCambiar: (v) => setState(() {
                  anio = int.parse(v);
                  concepto = '';
                }),
              ),
            Pareja(
              Selector(
                etiqueta: tr('Desde'),
                valor: '$desde',
                opciones: nombresMes,
                alCambiar: (v) => setState(() {
                  desde = int.parse(v);
                  if (hasta < desde) hasta = desde;
                }),
              ),
              Selector(
                etiqueta: tr('Hasta'),
                valor: '$hasta',
                opciones: nombresMes,
                alCambiar: (v) => setState(() {
                  hasta = int.parse(v);
                  if (desde > hasta) desde = hasta;
                }),
              ),
            ),
            if (usados.length > 1)
              Selector(
                etiqueta: tr('Concepto'),
                valor: concepto,
                opciones: {
                  '': tr('Todos'),
                  for (final c in l.conceptos)
                    if (usados.contains(c.id)) c.id: c.rotulo,
                },
                alCambiar: (v) => setState(() => concepto = v),
              ),
            TotalPie(_cuantosSobres(sobres.length), total),
            const SizedBox(height: 12),
            if (sobres.isEmpty)
              Text(tr('Sin aportes en el período'))
            else
              Grupo([
                for (final s in sobres.values.toList().reversed)
                  Renglon(
                    fechaBreve(s.first.fecha),
                    nota:
                        '${s.first.recibo.isEmpty ? tr('Sin recibo') : tr('Sobre {0}', [numeroSobre(s.first.recibo)])}: '
                        '${enumerar(s.map((i) => l.nombreConcepto(i.conceptoId).toLowerCase()).toSet())}',
                    monto: s.fold<int>(0, (n, i) => n + i.monto),
                    alTocar: enUso ? () => abrir(context, FormIngreso(original: s.first)) : null,
                  ),
              ]),
            const SizedBox(height: 16),
            if (!enUso)
              Text(
                tr('Para abrir estos sobres o preparar el estado, ponga en uso el año {0}.', [
                  l.anio,
                ]),
                style: textos.bodySmall,
              )
            else if (periodo.isNotEmpty)
              FilledButton(
                onPressed: () =>
                    intentar(context, () => entregarEstado(context, a.codigo, desde, hasta)),
                child: Text(tr('Preparar estado')),
              ),
          ],
        ),
      );
    },
  );
}

/// Muestra de quién es el estado y, si se confirma, genera el PDF.
Future<void> entregarEstado(BuildContext context, String codigo, int desde, int hasta) async {
  final d = almacen.datos, l = d.libro;
  final filas = d.estado(codigo, desde, hasta);
  final nombre = d.nombreDeEstado(codigo, filas);
  final textos = Theme.of(context).textTheme;
  final si = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(tr('Verifique el destinatario')),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(nombre, style: textos.headlineSmall),
            Text(codigo, style: textos.titleLarge?.copyWith(color: Marca.de(c).suave)),
            const SizedBox(height: 14),
            Text(
              desde == hasta
                  ? mesAnioInicial(desde, l.anio)
                  : tr('De {0} a {1}', [mesEnFrase(desde), mesAnio(hasta, l.anio)]),
            ),
            Text(_cuantosSobres(_sobresDe(filas))),
            const SizedBox(height: 6),
            TotalPie(tr('Total'), filas.fold(0, (n, i) => n + i.monto)),
            const SizedBox(height: 6),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(tr('Ver detalle')),
              children: [
                for (final i in filas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            [
                              fechaBreve(i.fecha),
                              if (i.recibo.isNotEmpty) numeroSobre(i.recibo),
                              l.nombreConcepto(i.conceptoId),
                            ].join(', '),
                            style: textos.bodySmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Cifra(i.monto, tamano: 14),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancelar'))),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(tr('Es para {0}', [nombre]), textAlign: TextAlign.center),
        ),
      ],
    ),
  );
  if (si != true || !context.mounted) return;
  await generarPdf(
    context,
    'Aportes_${l.anio}_${nuevoId()}.pdf',
    () => pdfEstadoIndividual(d, codigo, desde, hasta, logo: almacen.logo),
  );
}

/// Busca entre quienes tienen sobres con código en el año. Devuelve el código.
class ElegirAportante extends StatefulWidget {
  const ElegirAportante({super.key});
  @override
  State<ElegirAportante> createState() => _ElegirAportanteState();
}

class _ElegirAportanteState extends State<ElegirAportante> {
  String texto = '';
  late final List<Aportante> _todos = () {
    final d = almacen.datos;
    final con = {
      for (final i in d.libro.ingresos)
        if (i.personaId.isNotEmpty && i.aportante.trim().isNotEmpty) normal(i.personaId),
    };
    return d.aportantes.where((a) => con.contains(normal(a.codigo))).toList();
  }();

  @override
  Widget build(BuildContext context) {
    final lista = buscarAportantes(_todos, texto);
    return Scaffold(
      appBar: AppBar(title: Text(tr('¿De quién es el estado?'))),
      body: Column(
        children: [
          Padding(
            padding: margen(context, lado: 12, arriba: 12, abajo: 12),
            child: BuscadorAportantes((v) => setState(() => texto = v)),
          ),
          Expanded(
            child: lista.isEmpty
                ? Padding(
                    padding: margen(context, lado: 24, arriba: 24),
                    child: Text(
                      _todos.isEmpty
                          ? tr('Este año no hay sobres con código de aportante.')
                          : tr('Nadie coincide con la búsqueda.'),
                    ),
                  )
                : ListView.builder(
                    padding: margen(context, lado: 0, arriba: 0),
                    itemCount: lista.length,
                    itemBuilder: (context, i) => ListTile(
                      leading: Iniciales(lista[i].nombre),
                      title: Text(lista[i].nombre),
                      subtitle: Text(lista[i].codigo),
                      onTap: () => Navigator.pop(context, lista[i].codigo),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class BuscadorAportantes extends StatelessWidget {
  const BuscadorAportantes(this.alEscribir, {super.key});
  final ValueChanged<String> alEscribir;
  @override
  Widget build(BuildContext context) => TextField(
    contextMenuBuilder: menuDeTexto,
    magnifierConfiguration: lupa(context),
    decoration: InputDecoration(
      prefixIcon: const Icono(Iconos.buscar),
      hintText: tr('Buscar por nombre o código'),
      isDense: true,
    ),
    onChanged: alEscribir,
  );
}
