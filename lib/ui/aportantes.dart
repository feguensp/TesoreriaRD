import 'package:flutter/material.dart';

import '../almacen.dart';
import '../aportantes.dart';
import '../gestion.dart';
import '../idioma.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'gestion_local.dart' show intentar, pedir;
import 'iconos.dart';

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

  Future<void> _agregar() => intentar(context, () async {
    final v = await pedir(
      context,
      tr('Nuevo aportante'),
      {'Nombre': null, 'Código': null},
      iniciales: {'Código': almacen.datos.siguienteCodigo()},
    );
    if (v == null || !mounted) return;
    final nombre = v['Nombre']!;
    final igual = almacen.datos.aportantes
        .where((a) => normal(a.nombre) == normal(nombre))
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
    await almacen.operar(
      (d, u) => d.guardarAportante(u, Aportante(v['Código']!, nombre), nuevo: true),
    );
  });

  Future<void> _renombrar(Aportante a) => intentar(context, () async {
    final v = await pedir(
      context,
      tr('Editar {0}', [a.codigo]),
      {'Nombre': null},
      iniciales: {'Nombre': a.nombre},
      nota: tr('Los sobres registrados conservan el nombre con que se anotaron.'),
    );
    if (v == null) return;
    await almacen.operar(
      (d, u) => d.guardarAportante(u, Aportante(a.codigo, v['Nombre']!, activo: a.activo)),
    );
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final todos = almacen.datos.aportantes;
      final lista = buscarAportantes(todos, texto);
      return Scaffold(
        appBar: AppBar(title: Text(tr('Directorio de aportantes'))),
        body: Column(
          children: [
            Padding(
              padding: margen(context, lado: 12, arriba: 12, abajo: 12),
              child: TextField(
                contextMenuBuilder: menuDeTexto,
                magnifierConfiguration: lupa(context),
                decoration: InputDecoration(
                  prefixIcon: const Icono(Iconos.buscar),
                  hintText: tr('Buscar por nombre o código'),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => texto = v),
              ),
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
                        return ListTile(
                          title: Text(a.nombre),
                          leading: Iniciales(a.nombre),
                          subtitle: Text(
                            a.activo ? a.codigo : tr('{0}, no se sugiere', [a.codigo]),
                          ),
                          onTap: () => _renombrar(a),
                          trailing: PopupMenuButton<bool>(
                            icon: const Icono(Iconos.opciones),
                            tooltip: tr('Opciones'),
                            onSelected: (activo) => intentar(
                              context,
                              () => almacen.operar(
                                (d, u) => d.guardarAportante(
                                  u,
                                  Aportante(a.codigo, a.nombre, activo: activo),
                                ),
                              ),
                            ),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: !a.activo,
                                child: Text(
                                  a.activo ? tr('Dejar de sugerir') : tr('Volver a sugerir'),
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
        floatingActionButton: FloatingActionButton(
          tooltip: tr('Agregar aportante'),
          onPressed: _agregar,
          child: const Icono(Iconos.agregar),
        ),
      );
    },
  );
}
