// Agregar muchas personas al directorio y separar los apellidos de las que ya están.
import 'package:flutter/material.dart';

import '../almacen.dart';
import '../aportantes.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../lista_aportantes.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'iconos.dart';
import 'persona.dart';

class PantallaAgregarVarios extends StatefulWidget {
  const PantallaAgregarVarios({super.key});
  @override
  State<PantallaAgregarVarios> createState() => _PantallaAgregarVariosState();
}

class _PantallaAgregarVariosState extends State<PantallaAgregarVarios> with AvisaAlSalir {
  final texto = TextEditingController();
  @override
  List<Object?> get valores => [texto.text];
  @override
  bool get guardando => false;

  @override
  void dispose() {
    texto.dispose();
    super.dispose();
  }

  Future<void> _revisar(ListaLeida Function() leer) async {
    try {
      final lista = leer();
      FocusScope.of(context).unfocus();
      final n = await Navigator.push<int>(
        context,
        MaterialPageRoute(builder: (_) => RevisarLista(lista)),
      );
      if (n == null || !mounted) return;
      aviso(context, n == 1 ? tr('1 persona agregada') : tr('{0} personas agregadas', [n]));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) aviso(context, mensajeError(e));
    }
  }

  Future<void> _archivo() async {
    try {
      final f = await elegirArchivo(maximo: 5000000);
      if (f == null || !mounted) return;
      await _revisar(() => leerListaDeArchivo(f.bytes));
    } catch (e) {
      if (mounted) aviso(context, tr('No se pudo leer el archivo. {0}', [mensajeError(e)]));
    }
  }

  @override
  Widget build(BuildContext context) => protegido(
    Scaffold(
      appBar: AppBar(title: Text(tr('Agregar varios'))),
      body: CuerpoFormulario(
        campos: [
          const SizedBox(height: 8),
          Text(
            tr('Pegue una lista con un nombre por línea, o impórtela de un archivo .txt, .csv o .xlsx. Verá cada nombre antes de guardar.'),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _archivo,
            icon: const Icono(Iconos.subir, tamano: 20),
            label: Text(tr('Importar un archivo')),
          ),
          const SizedBox(height: 16),
          Etiquetado(
            tr('Lista de nombres'),
            TextField(
              contextMenuBuilder: menuDeTexto,
              magnifierConfiguration: lupa(context),
              controller: texto,
              minLines: 8,
              maxLines: 14,
              autocorrect: false,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.words,
              style: Theme.of(context).textTheme.bodyLarge,
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
        pie: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: texto.text.trim().isEmpty
                ? null
                : () => _revisar(() => leerListaDeTexto(texto.text)),
            child: Text(tr('Revisar la lista')),
          ),
        ),
      ),
    ),
  );
}

class _Persona {
  _Persona(this.datos);
  Aportante datos;
  bool marcada = true;
  String motivo = '';
}

/// Vista previa: nada se guarda hasta tocar el botón. Devuelve cuántas personas se agregaron.
class RevisarLista extends StatefulWidget {
  const RevisarLista(this.lista, {super.key});
  final ListaLeida lista;
  @override
  State<RevisarLista> createState() => _RevisarListaState();
}

class _RevisarListaState extends State<RevisarLista> {
  late final personas = [
    for (final p in widget.lista.personas)
      _Persona(Aportante.partes(p.codigo, p.nombres, p.apellido)),
  ];
  late final _directorio = almacen.datos.aportantes;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _marcarRepetidos();
  }

  /// Los repetidos salen sin marcar. Dos personas pueden llamarse igual, así que se pueden marcar.
  void _marcarRepetidos() {
    final porNombre = {for (final a in _directorio) sinAcentos(a.nombre): a};
    final vistos = <String>{};
    for (final p in personas) {
      final clave = sinAcentos(p.datos.nombre);
      final ya = porNombre[clave];
      p.motivo = ya != null
          ? tr('Ya está en el directorio ({0})', [ya.codigo])
          : vistos.contains(clave)
          ? tr('Repetido en la lista')
          : '';
      vistos.add(clave);
      p.marcada = p.motivo.isEmpty;
    }
  }

  void _intercambiar() => setState(() {
    for (final p in personas) {
      if (p.datos.apellido.isEmpty) continue;
      p.datos = Aportante.partes(
        p.datos.codigo,
        p.datos.apellido,
        p.datos.nombres,
        miembro: p.datos.miembro,
      );
    }
    _marcarRepetidos();
  });

  Future<void> _editar(_Persona p) async {
    final v = await pedirPersona(context, tr('Nombre y apellido'), p.datos);
    if (v == null || !mounted) return;
    setState(() {
      p.datos = v;
      _marcarRepetidos();
    });
  }

  Future<void> _guardar() async {
    if (_guardando) return;
    setState(() => _guardando = true);
    final nuevas = [for (final p in personas) if (p.marcada) p.datos];
    try {
      await almacen.operar((d, u) => d.guardarAportantes(u, nuevas));
      if (mounted) Navigator.pop(context, nuevas.length);
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      aviso(context, mensajeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = personas.where((p) => p.marcada).length;
    final repetidos = personas.where((p) => p.motivo.isNotEmpty).length;
    final tipos = {for (final p in personas) p.datos.miembro};
    return Scaffold(
      appBar: AppBar(title: Text(tr('Revise los nombres'))),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: margen(context, lado: 0),
              itemCount: personas.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            tr('{0} nombres leídos.', [personas.length]),
                            if (repetidos > 0) tr('{0} repetidos, sin marcar.', [repetidos]),
                            tr('La app propone el apellido. Toque un nombre para corregirlo.'),
                          ].join(' '),
                        ),
                        if (widget.lista.enColumnas)
                          TextButton(
                            onPressed: _intercambiar,
                            child: Text(tr('Intercambiar nombre y apellido')),
                          ),
                        const SizedBox(height: 12),
                        Text(tr('Toda la lista entra como:')),
                        const SizedBox(height: 6),
                        SelectorMiembro(
                          tipos.length == 1 ? tipos.first : null,
                          (v) => setState(() {
                            for (final p in personas) {
                              p.datos = p.datos.con(miembro: v);
                            }
                          }),
                        ),
                      ],
                    ),
                  );
                }
                final p = personas[i - 1];
                return _FilaPersona(
                  p.datos,
                  marcada: p.marcada,
                  aviso: p.motivo,
                  alMarcar: (v) => setState(() => p.marcada = v),
                  alTocar: () => _editar(p),
                );
              },
            ),
          ),
          PieAccion(
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: n == 0 || _guardando ? null : _guardar,
                child: Text(n == 1 ? tr('Agregar 1 persona') : tr('Agregar {0} personas', [n])),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaPersona extends StatelessWidget {
  const _FilaPersona(
    this.datos, {
    required this.marcada,
    required this.alMarcar,
    required this.alTocar,
    this.aviso = '',
  });
  final Aportante datos;
  final bool marcada;
  final String aviso;
  final ValueChanged<bool> alMarcar;
  final VoidCallback alTocar;
  @override
  Widget build(BuildContext context) => ListTile(
    leading: Checkbox(
      semanticLabel: datos.nombre,
      value: marcada,
      onChanged: (v) => alMarcar(v == true),
    ),
    title: Text(datos.nombres),
    subtitle: Text(
      [
        datos.apellido.isEmpty ? tr('Sin apellido') : tr('Apellido: {0}', [datos.apellido]),
        if (!datos.miembro) tr('Visita'),
        if (aviso.isNotEmpty) aviso,
      ].join('\n'),
    ),
    onTap: alTocar,
  );
}

/// Propone el apellido de quienes están con el nombre completo. Solo se guarda lo que se marque.
class PantallaRevisarApellidos extends StatefulWidget {
  const PantallaRevisarApellidos({super.key});

  static List<Aportante> pendientes() => [
    for (final a in almacen.datos.aportantes)
      if (a.apellido.isEmpty && dividirNombre(a.nombre).$2.isNotEmpty) a,
  ];

  @override
  State<PantallaRevisarApellidos> createState() => _PantallaRevisarApellidosState();
}

class _PantallaRevisarApellidosState extends State<PantallaRevisarApellidos> {
  late final personas = [
    for (final a in PantallaRevisarApellidos.pendientes())
      _Persona(a.con(apellido: dividirNombre(a.nombre).$2))..marcada = false,
  ];
  bool _guardando = false;

  Future<void> _editar(_Persona p) async {
    final v = await pedirPersona(context, tr('Editar {0}', [p.datos.codigo]), p.datos, conEstado: true);
    if (v == null || !mounted) return;
    setState(() {
      p
        ..datos = v
        ..marcada = true;
    });
  }

  Future<void> _guardar() async {
    if (_guardando) return;
    setState(() => _guardando = true);
    final elegidas = [for (final p in personas) if (p.marcada) p.datos];
    try {
      await almacen.operar((d, u) {
        for (final a in elegidas) {
          d.guardarAportante(u, a);
        }
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      aviso(context, mensajeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = personas.where((p) => p.marcada).length;
    final todas = n == personas.length;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Revisar apellidos'))),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: margen(context, lado: 0),
              itemCount: personas.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Marque los que estén bien. Toque un nombre para corregirlo. El nombre completo no cambia.'),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            for (final p in personas) {
                              p.marcada = !todas;
                            }
                          }),
                          child: Text(todas ? tr('Quitar las marcas') : tr('Marcar todos')),
                        ),
                      ],
                    ),
                  );
                }
                final p = personas[i - 1];
                return _FilaPersona(
                  p.datos,
                  marcada: p.marcada,
                  alMarcar: (v) => setState(() => p.marcada = v),
                  alTocar: () => _editar(p),
                );
              },
            ),
          ),
          PieAccion(
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: n == 0 || _guardando ? null : _guardar,
                child: Text(n == 1 ? tr('Guardar 1 apellido') : tr('Guardar {0} apellidos', [n])),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
