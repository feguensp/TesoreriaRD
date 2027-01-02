import 'package:flutter/material.dart';

import '../almacen.dart';
import '../aportantes.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../permisos.dart';
import '../tema.dart';
import 'adaptable.dart';
import 'agregar_varios.dart';
import 'comunes.dart';
import 'gestion_local.dart' show intentar;
import 'iconos.dart';
import 'persona.dart';

/// Nombre con sugerencias de los ya usados. Se puede escribir uno nuevo.
class CampoNombre extends StatefulWidget {
  const CampoNombre({
    super.key,
    required this.etiqueta,
    required this.nombre,
    required this.sugerencias,
    this.nota,
    this.ayuda,
    this.alElegir,
    this.alEscribir,
  });
  final String etiqueta;
  final TextEditingController nombre;
  final List<Aportante> Function() sugerencias;
  final String Function(Aportante)? nota;
  final String? ayuda;
  final ValueChanged<Aportante>? alElegir;
  final ValueChanged<String>? alEscribir;
  @override
  State<CampoNombre> createState() => _CampoNombreState();
}

class _CampoNombreState extends State<CampoNombre> {
  final _foco = FocusNode();
  late final _todos = widget.sugerencias();

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limites) => RawAutocomplete<Aportante>(
      textEditingController: widget.nombre,
      focusNode: _foco,
      displayStringForOption: (a) => a.nombre,
      optionsBuilder: (v) =>
          v.text.trim().isEmpty ? const <Aportante>[] : buscarAportantes(_todos, v.text).take(6),
      onSelected: widget.alElegir,
      fieldViewBuilder: (context, control, foco, _) => Etiquetado(
        widget.etiqueta,
        TextField(
          contextMenuBuilder: menuDeTexto,
          magnifierConfiguration: lupa(context),
          controller: control,
          focusNode: foco,
          autocorrect: false,
          style: Theme.of(context).textTheme.bodyLarge,
          textCapitalization: TextCapitalization.words,
          onChanged: widget.alEscribir,
        ),
        nota: widget.ayuda,
      ),
      optionsViewBuilder: (context, elegir, opciones) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: limites.maxWidth, maxHeight: 280),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final a in opciones)
                  ListTile(
                    title: Text(a.nombre),
                    subtitle: widget.nota == null ? null : Text(widget.nota!(a)),
                    onTap: () => elegir(a),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Al elegir una persona se completa también su código, si lo tiene.
class CampoAportante extends StatelessWidget {
  const CampoAportante({
    super.key,
    required this.nombre,
    required this.codigo,
    this.nota,
    this.alCambiar,
  });
  final String? nota;
  final TextEditingController nombre;
  final TextEditingController codigo;
  final VoidCallback? alCambiar;

  @override
  Widget build(BuildContext context) => CampoNombre(
    etiqueta: tr('¿De quién es?'),
    nombre: nombre,
    ayuda: nota,
    sugerencias: () => almacen.datos.nombresAportantes,
    nota: (a) => a.codigo.isEmpty ? tr('Sin código') : a.codigo,
    alElegir: (a) {
      codigo.text = a.codigo;
      alCambiar?.call();
    },
    alEscribir: (texto) {
      // Si el nombre deja de ser el de ese código, el código ya no vale.
      final dueno = almacen.datos.aportante(codigo.text);
      if (dueno != null && normal(dueno.nombre) != normal(texto)) codigo.clear();
      alCambiar?.call();
    },
  );
}

class CampoBeneficiario extends StatelessWidget {
  const CampoBeneficiario(this.nombre, {super.key});
  final TextEditingController nombre;

  @override
  Widget build(BuildContext context) => CampoNombre(
    etiqueta: tr('¿A quién?'),
    nombre: nombre,
    sugerencias: () => almacen.datos.nombresBeneficiarios,
  );
}

class PantallaAportantes extends StatefulWidget {
  const PantallaAportantes({super.key});
  @override
  State<PantallaAportantes> createState() => _PantallaAportantesState();
}

class _PantallaAportantesState extends State<PantallaAportantes> {
  String texto = '';
  OrdenDirectorio? _orden; // null: el guardado
  bool? activos, miembros;
  bool sinApellido = false;
  String registrados = ''; // '', 'mes' o un año

  OrdenDirectorio get orden =>
      _orden ??
      OrdenDirectorio.values.asNameMap()[TemaActual.talVez(context)?.ordenDirectorio] ??
      OrdenDirectorio.nombre;

  void _ordenar(String v) {
    setState(() => _orden = OrdenDirectorio.values.byName(v));
    // Si no se puede guardar la preferencia, el orden vale mientras la pantalla esté abierta.
    TemaActual.talVez(context)?.elegirOrdenDirectorio(v).ignore();
  }

  bool _pasa(Aportante a) {
    final r = a.registro, hoy = DateTime.now();
    return (activos == null || a.activo == activos) &&
        (miembros == null || a.miembro == miembros) &&
        (!sinApellido || a.apellido.isEmpty) &&
        switch (registrados) {
          '' => true,
          'mes' => r != null && r.year == hoy.year && r.month == hoy.month,
          _ => '${r?.year}' == registrados,
        };
  }

  Widget _panel(VoidCallback refrescar) {
    final anios = {
      for (final a in almacen.datos.aportantes)
        if (a.registro != null) a.registro!.year,
    }.toList()..sort((a, b) => b - a);
    void cambiar(VoidCallback f) {
      setState(f);
      refrescar();
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('Ordenar y filtrar'), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 14),
            Selector(
              etiqueta: tr('Orden'),
              valor: orden.name,
              opciones: {
                OrdenDirectorio.nombre.name: tr('Por nombre'),
                OrdenDirectorio.apellido.name: tr('Por apellido'),
                OrdenDirectorio.codigo.name: tr('Por código'),
                OrdenDirectorio.fecha.name: tr('Los más recientes primero'),
              },
              alCambiar: (v) {
                _ordenar(v);
                refrescar();
              },
            ),
            Selector(
              etiqueta: tr('Miembros y visitas'),
              valor: miembros == null ? '' : '$miembros',
              opciones: {
                '': tr('Todos'),
                'true': tr('Solo miembros'),
                'false': tr('Solo visitas'),
              },
              alCambiar: (v) => cambiar(() => miembros = v.isEmpty ? null : v == 'true'),
            ),
            Selector(
              etiqueta: tr('Estado'),
              valor: activos == null ? '' : '$activos',
              opciones: {
                '': tr('Todos'),
                'true': tr('Solo activos'),
                'false': tr('Solo inactivos'),
              },
              alCambiar: (v) => cambiar(() => activos = v.isEmpty ? null : v == 'true'),
            ),
            Selector(
              etiqueta: tr('Fecha de registro'),
              valor: registrados,
              opciones: {
                '': tr('Cualquiera'),
                'mes': tr('Este mes'),
                for (final a in anios) '$a': '$a',
              },
              alCambiar: (v) => cambiar(() => registrados = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Solo sin apellido')),
              value: sinApellido,
              onChanged: (v) => cambiar(() => sinApellido = v),
            ),
            FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('Listo'))),
          ],
        ),
      ),
    );
  }

  Future<void> _filtrar() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => StatefulBuilder(builder: (_, refrescar) => _panel(() => refrescar(() {}))),
  );

  List<(String, VoidCallback)> get _filtros => [
    if (miembros != null)
      (miembros! ? tr('Solo miembros') : tr('Solo visitas'), () => miembros = null),
    if (activos != null)
      (activos! ? tr('Solo activos') : tr('Solo inactivos'), () => activos = null),
    if (sinApellido) (tr('Solo sin apellido'), () => sinApellido = false),
    if (registrados.isNotEmpty)
      (
        registrados == 'mes' ? tr('Registrados este mes') : tr('Registrados en {0}', [registrados]),
        () => registrados = '',
      ),
  ];

  Future<void> _agregar() => intentar(context, () async {
    final nuevo = await pedirPersona(
      context,
      tr('Nuevo aportante'),
      Aportante(almacen.datos.siguienteCodigo(), ''),
      conCodigo: true,
    );
    if (nuevo == null || !mounted) return;
    final igual = almacen.datos.aportantes
        .where((a) => normal(a.nombre) == normal(nuevo.nombre))
        .firstOrNull;
    if (igual != null &&
        !await confirmar(
          context,
          tr('Nombre repetido'),
          tr(
            '{0} ya existe con el código {1}. '
            'Continúe solo si es otra persona.',
            [igual.nombre, igual.codigo],
          ),
          boton: tr('Es otra persona'),
        )) {
      return;
    }
    await almacen.operar((d, u) => d.guardarAportante(u, nuevo, nuevo: true));
  });

  Future<void> _elegirComo() async {
    final varios = await showModalBottomSheet<bool>(
      context: context,
      builder: (hoja) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Renglon(
              tr('Una persona'),
              icono: Iconos.persona,
              alTocar: () => Navigator.pop(hoja, false),
            ),
            Renglon(
              tr('Agregar varios'),
              icono: Iconos.departamentos,
              nota: tr('Pegar una lista o importar un archivo'),
              alTocar: () => Navigator.pop(hoja, true),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (varios == null || !mounted) return;
    if (varios) {
      abrir(context, const PantallaAgregarVarios());
    } else {
      await _agregar();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final todos = almacen.datos.aportantes;
      final lista = ordenarAportantes(
        buscarAportantes(todos, texto).where(_pasa).toList(),
        orden,
      );
      final porRevisar = PantallaRevisarApellidos.pendientes().length;
      final filtros = _filtros;
      return Scaffold(
        appBar: AppBar(title: Text(tr('Directorio de aportantes'))),
        body: Column(
          children: [
            Padding(
              padding: margen(context, lado: 12, arriba: 12, abajo: 8),
              child: Row(
                children: [
                  Expanded(child: BuscadorAportantes((v) => setState(() => texto = v))),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: tr('Ordenar y filtrar'),
                    onPressed: _filtrar,
                    icon: const Icono(Iconos.filtrar),
                  ),
                ],
              ),
            ),
            if (filtros.isNotEmpty)
              Wrap(
                spacing: 8,
                children: [
                  for (final (nombre, quitar) in filtros)
                    InputChip(
                      deleteIcon: const Icono(Iconos.quitar, tamano: 18),
                      label: Text(nombre),
                      deleteButtonTooltipMessage: tr('Quitar filtro'),
                      onDeleted: () => setState(quitar),
                    ),
                ],
              ),
            if (porRevisar > 0 && almacen.puede(Permiso.registrar))
              Padding(
                padding: margen(context, lado: 12, arriba: 4, abajo: 4),
                child: Grupo([
                  Renglon(
                    tr('Revisar apellidos'),
                    icono: Iconos.informacion,
                    nota: porRevisar == 1
                        ? tr('1 persona sin apellido separado')
                        : tr('{0} personas sin apellido separado', [porRevisar]),
                    alTocar: () => abrir(context, const PantallaRevisarApellidos()),
                  ),
                ]),
              ),
            Expanded(
              child: lista.isEmpty
                  ? Padding(
                      padding: margen(context, lado: 24, arriba: 24),
                      child: Text(
                        todos.isEmpty
                            ? tr(
                                'Aún no hay aportantes. Toque + o agréguelos al registrar un sobre.',
                              )
                            : tr('Nadie coincide con la búsqueda.'),
                      ),
                    )
                  : ListView.builder(
                      padding: margen(context, lado: 0, arriba: 0, abajo: 80),
                      itemCount: lista.length,
                      itemBuilder: (context, i) {
                        final a = lista[i];
                        final r = a.registro;
                        return ListTile(
                          title: Text(
                            orden == OrdenDirectorio.apellido ? a.porApellido : a.nombre,
                          ),
                          leading: Iniciales(a.nombre),
                          subtitle: Text(
                            [
                              a.codigo,
                              if (!a.miembro || !a.activo) describirAportante(a),
                              if (orden == OrdenDirectorio.fecha && r != null) fechaCorta(r),
                            ].join(', '),
                          ),
                          onTap: () => abrir(context, PantallaAportante(a.codigo)),
                          trailing: !almacen.puede(Permiso.registrar) ? null : PopupMenuButton<String>(
                            icon: const Icono(Iconos.opciones),
                            tooltip: tr('Opciones'),
                            onSelected: (v) => v == 'editar'
                                ? editarAportante(context, a)
                                : intentar(
                                    context,
                                    () => almacen.operar(
                                      (d, u) => d.guardarAportante(u, a.con(activo: !a.activo)),
                                    ),
                                  ),
                            itemBuilder: (_) => [
                              PopupMenuItem(value: 'editar', child: Text(tr('Editar'))),
                              PopupMenuItem(
                                value: 'estado',
                                child: Text(
                                  a.activo ? tr('Marcar como inactivo') : tr('Marcar como activo'),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
        floatingActionButton: !almacen.puede(Permiso.registrar) ? null : FloatingActionButton(
          tooltip: tr('Agregar aportante'),
          onPressed: _elegirComo,
          child: const Icono(Iconos.agregar),
        ),
      );
    },
  );
}
