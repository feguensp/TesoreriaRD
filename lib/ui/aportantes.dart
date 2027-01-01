import 'package:flutter/material.dart';

import '../almacen.dart';
import '../aportantes.dart';
import '../gestion.dart';
import 'comunes.dart';
import 'gestion_local.dart' show intentar, pedir;

/// Nombre con sugerencias del directorio. Al elegir una persona se completa su código.
class CampoAportante extends StatefulWidget {
  const CampoAportante({super.key, required this.nombre, required this.codigo, this.alCambiar});
  final TextEditingController nombre;
  final TextEditingController codigo;
  final VoidCallback? alCambiar;
  @override
  State<CampoAportante> createState() => _CampoAportanteState();
}

class _CampoAportanteState extends State<CampoAportante> {
  final _foco = FocusNode();
  final _activos = almacen.datos.aportantes.where((a) => a.activo).toList();

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  void _escrito(String texto) {
    // Si el nombre deja de ser el de ese código, el código ya no vale.
    final dueno = almacen.datos.aportante(widget.codigo.text);
    if (dueno != null && normal(dueno.nombre) != normal(texto)) widget.codigo.clear();
    widget.alCambiar?.call();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limites) => RawAutocomplete<Aportante>(
      textEditingController: widget.nombre,
      focusNode: _foco,
      displayStringForOption: (a) => a.nombre,
      optionsBuilder: (v) => v.text.trim().isEmpty
          ? const <Aportante>[]
          : buscarAportantes(_activos, v.text).take(6),
      onSelected: (a) {
        widget.codigo.text = a.codigo;
        widget.alCambiar?.call();
      },
      fieldViewBuilder: (context, control, foco, _) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: control,
          focusNode: foco,
          autocorrect: false,
          textCapitalization: TextCapitalization.words,
          onChanged: _escrito,
          decoration: const InputDecoration(labelText: 'Aportante', border: OutlineInputBorder()),
        ),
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
                    subtitle: Text(a.codigo),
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
      'Nuevo aportante',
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
          'Nombre repetido',
          '${igual.nombre} ya existe con el código ${igual.codigo}. '
              'Continúe solo si es otra persona.',
          boton: 'Es otra persona',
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
      'Editar ${a.codigo}',
      {'Nombre': null},
      iniciales: {'Nombre': a.nombre},
      nota: 'Los sobres registrados conservan el nombre con que se anotaron.',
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
        appBar: AppBar(title: const Text('Directorio de aportantes')),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Buscar por nombre o código',
                  isDense: true,
                ),
                onChanged: (v) => setState(() => texto = v),
              ),
            ),
            Expanded(
              child: lista.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        todos.isEmpty
                            ? 'Aún no hay aportantes. Toque + o agréguelos al registrar un sobre.'
                            : 'Nadie coincide con la búsqueda.',
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 80),
                      itemCount: lista.length,
                      itemBuilder: (context, i) {
                        final a = lista[i];
                        return ListTile(
                          title: Text(a.nombre),
                          subtitle: Text(a.activo ? a.codigo : '${a.codigo} · Inactivo'),
                          onTap: () => _renombrar(a),
                          trailing: PopupMenuButton<bool>(
                            tooltip: 'Opciones',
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
                                child: Text(a.activo ? 'Dejar de sugerir' : 'Volver a sugerir'),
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
          tooltip: 'Agregar aportante',
          onPressed: _agregar,
          child: const Icon(Icons.add),
        ),
      );
    },
  );
}
