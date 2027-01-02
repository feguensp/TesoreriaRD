// Quién puede entrar: lista de perfiles, su rol y su PIN.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../almacen.dart';
import '../bloqueo.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../permisos.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'gestion_local.dart' show intentar;
import 'iconos.dart';

/// Pide un PIN con teclado numérico, o la clave larga de un perfil de la 1.0.0.
/// Devuelve true cuando [alCompletar] termina bien.
class PantallaPin extends StatefulWidget {
  const PantallaPin({
    super.key,
    required this.titulo,
    required this.alCompletar,
    this.perfil,
    this.nuevo = false,
    this.conOlvido = false,
    this.boton,
  });
  final String titulo;
  final Future<void> Function(String clave) alCompletar;

  /// De quién es la clave que se comprueba. Sin él no hay límite de intentos que mostrar.
  final Ficha? perfil;

  /// Se escribe dos veces.
  final bool nuevo;
  final bool conOlvido;
  final String? boton;

  @override
  State<PantallaPin> createState() => _PantallaPinState();
}

class _PantallaPinState extends State<PantallaPin> {
  static const _largo = 4;
  final _clave = TextEditingController();
  final _foco = FocusNode();
  String _pin = '';
  String? _primero; // el PIN nuevo, mientras se repite
  String _error = '';
  bool _ocupado = false;
  Timer? _reloj;

  bool get _conTeclado => widget.nuevo || widget.perfil?['pin'] == true;
  Duration get _falta =>
      widget.nuevo || widget.perfil == null ? Duration.zero : almacen.esperaDe(widget.perfil!);

  @override
  void initState() {
    super.initState();
    _contar();
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _clave.dispose();
    _foco.dispose();
    super.dispose();
  }

  /// Redibuja cada segundo mientras haya que esperar.
  void _contar() {
    _reloj?.cancel();
    if (_falta == Duration.zero) return;
    _reloj = Timer.periodic(const Duration(seconds: 1), (reloj) {
      if (_falta == Duration.zero) {
        reloj.cancel();
        _error = '';
      }
      setState(() {});
    });
  }

  void _tecla(String digito) {
    if (_ocupado || _falta > Duration.zero || _pin.length >= _largo) return;
    setState(() {
      _error = '';
      _pin += digito;
    });
    if (_pin.length == _largo) _completo();
  }

  void _borrar() {
    if (_ocupado || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  void _completo() {
    if (!widget.nuevo) {
      _enviar(_pin);
    } else if (_primero == null) {
      setState(() {
        _primero = _pin;
        _pin = '';
      });
    } else if (_primero != _pin) {
      setState(() {
        _primero = null;
        _pin = '';
        _error = tr('No coinciden. Empiece de nuevo.');
      });
    } else {
      _enviar(_pin);
    }
  }

  Future<void> _enviar(String clave) async {
    if (_ocupado || clave.isEmpty) return;
    setState(() => _ocupado = true);
    try {
      await widget.alCompletar(clave);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _pin = '';
        _primero = null;
        _error = mensajeError(e);
      });
      _clave.clear();
      _contar();
    }
  }

  KeyEventResult _fisica(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _borrar();
      return KeyEventResult.handled;
    }
    final c = e.character;
    if (c == null || !RegExp(r'^\d$').hasMatch(c)) return KeyEventResult.ignored;
    _tecla(c);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final colores = Theme.of(context).colorScheme;
    final falta = _falta;
    final espera = falta > Duration.zero;
    final mensaje = espera
        ? tr('Demasiados intentos. Espere {0}.', [minutosYSegundos(falta)])
        : _error;
    return Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    !_conTeclado
                        ? tr('Escriba su clave')
                        : !widget.nuevo
                        ? tr('Escriba su PIN')
                        : _primero == null
                        ? tr('Elija un PIN de 4 dígitos')
                        : tr('Repita el PIN'),
                    textAlign: TextAlign.center,
                    style: t.titleMedium,
                  ),
                  const SizedBox(height: 20),
                  if (_conTeclado)
                    _Puntos(_pin.length)
                  else
                    TextField(
                      contextMenuBuilder: menuDeTexto,
                      magnifierConfiguration: lupa(context),
                      controller: _clave,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      enabled: !_ocupado && !espera,
                      onSubmitted: _enviar,
                    ),
                  const SizedBox(height: 12),
                  // Alto fijo: el teclado no se mueve cuando aparece un mensaje.
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Center(
                      child: _ocupado
                          ? const SizedBox(width: 120, child: LinearProgressIndicator())
                          : Semantics(
                              // La cuenta atrás cambia cada segundo: no se anuncia entera cada vez.
                              liveRegion: !espera,
                              child: Text(
                                mensaje,
                                textAlign: TextAlign.center,
                                style: t.bodyMedium?.copyWith(color: colores.error),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_conTeclado)
                    Focus(
                      focusNode: _foco,
                      autofocus: true,
                      onKeyEvent: _fisica,
                      child: _Teclado(
                        alTocar: _ocupado || espera ? null : _tecla,
                        alBorrar: _ocupado || _pin.isEmpty ? null : _borrar,
                      ),
                    )
                  else
                    FilledButton(
                      onPressed: _ocupado || espera ? null : () => _enviar(_clave.text),
                      child: Text(widget.boton ?? tr('Continuar')),
                    ),
                  if (widget.conOlvido) ...[
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: _ocupado ? null : () => _olvido(context, widget.perfil!),
                      child: Text(
                        _conTeclado ? tr('¿Olvidó su PIN?') : tr('¿Olvidó su clave?'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Puntos extends StatelessWidget {
  const _Puntos(this.escritos);
  final int escritos;
  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      liveRegion: true,
      label: tr('{0} de 4 dígitos', [escritos]),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < _PantallaPinState._largo; i++)
            Container(
              width: 16,
              height: 16,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < escritos ? color : null,
                border: Border.all(
                  color: i < escritos ? color : Marca.de(context).borde,
                  width: 2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Teclado extends StatelessWidget {
  const _Teclado({required this.alTocar, required this.alBorrar});
  final ValueChanged<String>? alTocar;
  final VoidCallback? alBorrar;

  @override
  Widget build(BuildContext context) {
    final tocar = alTocar;
    final estilo = TextButton.styleFrom(
      minimumSize: const Size.fromHeight(60),
      textStyle: TextStyle(
        fontFamily: Marca.de(context).cifras,
        fontSize: 27,
        fontWeight: FontWeight.w600,
      ),
    );
    Widget tecla(String d) => Expanded(
      child: d.isEmpty
          ? const SizedBox(height: 60)
          : TextButton(
              style: estilo,
              onPressed: tocar == null ? null : () => tocar(d),
              child: Text(d),
            ),
    );
    return Column(
      children: [
        for (final fila in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(children: [for (final d in fila) tecla(d)]),
        Row(
          children: [
            tecla(''),
            tecla('0'),
            Expanded(
              child: IconButton(
                tooltip: tr('Borrar'),
                constraints: const BoxConstraints(minHeight: 60),
                onPressed: alBorrar,
                icon: const Icono(Iconos.atras),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

Future<bool> _pedirPin(BuildContext context, PantallaPin pantalla) async =>
    await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => pantalla)) ?? false;

Future<void> entrarEnPerfil(BuildContext context, Ficha p) async {
  final mensajes = Navigator.of(context);
  final entro = await _pedirPin(
    context,
    PantallaPin(
      titulo: p['nombre'],
      perfil: p,
      conOlvido: true,
      boton: tr('Entrar'),
      alCompletar: (clave) => almacen.entrar(p['nombre'], clave),
    ),
  );
  if (!entro || p['pin'] == true || !mensajes.mounted) return;
  final si = await confirmar(
    mensajes.context,
    tr('Ahora se entra con un PIN'),
    tr('Son 4 dígitos en lugar de la clave larga. Si prefiere, siga con su clave y cámbiela después.'),
    boton: tr('Crear mi PIN'),
    cancelar: tr('Después'),
  );
  if (si && mensajes.mounted) await cambiarMiPin(mensajes.context);
}

/// Pide la clave actual y el PIN nuevo. Cualquier rol puede cambiar el suyo.
Future<void> cambiarMiPin(BuildContext context) async {
  final p = almacen.perfil;
  if (p == null) return;
  var actual = '';
  final sabe = await _pedirPin(
    context,
    PantallaPin(
      titulo: p['pin'] == true ? tr('Su PIN actual') : tr('Su clave actual'),
      perfil: p,
      alCompletar: (v) async {
        await almacen.comprobarMiClave(v);
        actual = v;
      },
    ),
  );
  if (!sabe || !context.mounted) return;
  final hecho = await _pedirPin(
    context,
    PantallaPin(
      titulo: tr('PIN nuevo'),
      nuevo: true,
      alCompletar: (v) => almacen.cambiarMiPin(actual, v),
    ),
  );
  if (hecho && context.mounted) aviso(context, tr('PIN cambiado'));
}

Future<void> _olvido(BuildContext context, Ficha p) async {
  if (!almacen.puedeRestablecer(p)) {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Pida un PIN nuevo')),
        content: Text(tr('El tesorero se lo pone en Iglesia > Perfiles y PIN.')),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(c), child: Text(tr('Entendido'))),
        ],
      ),
    );
    return;
  }
  final si = await confirmar(
    context,
    tr('Restablecer el PIN'),
    tr(
      'Elija un PIN nuevo y confírmelo con la huella o el bloqueo de este dispositivo. '
      'Quedará anotado en la bitácora.',
    ),
    boton: tr('Continuar'),
  );
  if (!si || !context.mounted) return;
  final hecho = await _pedirPin(
    context,
    PantallaPin(
      titulo: tr('PIN nuevo'),
      nuevo: true,
      alCompletar: (v) async => exigir(
        await almacen.restablecerPin(p['id'], v, bloqueo.confirmarIdentidad),
        bloqueo.error ?? tr('No se confirmó la identidad. El PIN no cambió.'),
      ),
    ),
  );
  if (!hecho || !context.mounted) return;
  aviso(context, tr('PIN cambiado. Ya puede entrar.'));
  // La pantalla de abajo guarda el perfil anterior.
  Navigator.pop(context, false);
}

class PantallaPerfiles extends StatelessWidget {
  const PantallaPerfiles({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      if (!almacen.puede(Permiso.administrar)) return const Scaffold();
      final lista = almacen.perfiles.toList();
      return Scaffold(
        appBar: AppBar(title: Text(tr('Perfiles y PIN'))),
        body: ListView(
          padding: margen(context),
          children: [
            Text(
              lista.isEmpty
                  ? tr('Hoy cualquiera que abra la app puede entrar. Cree primero el perfil del tesorero.')
                  : tr('Cada persona entra con su PIN y hace solo lo que permite su rol.'),
            ),
            const SizedBox(height: 16),
            if (lista.isNotEmpty) ...[
              Grupo([
                for (final p in lista)
                  Renglon(
                    p['nombre'],
                    inicial: Iniciales(p['nombre']),
                    nota: [
                      describirRol(p['rol']).nombre,
                      if (p['pin'] != true) tr('entra con su clave anterior'),
                    ].join(', '),
                    alTocar: () => abrir(context, FormPerfil(perfil: p)),
                  ),
              ]),
              const SizedBox(height: 16),
            ],
            FilledButton(
              onPressed: () => abrir(context, const FormPerfil()),
              child: Text(tr('Crear perfil')),
            ),
          ],
        ),
      );
    },
  );
}

class FormPerfil extends StatefulWidget {
  const FormPerfil({super.key, this.perfil});
  final Ficha? perfil;
  @override
  State<FormPerfil> createState() => _FormPerfilState();
}

class _FormPerfilState extends State<FormPerfil> with AvisaAlSalir {
  late final _nombre = TextEditingController(text: widget.perfil?['nombre'] ?? '');
  late String _rol = widget.perfil?['rol'] ?? (almacen.conPerfiles ? 'Asistente' : rolTesorero);
  bool _ocupado = false;
  @override
  bool get guardando => _ocupado;

  @override
  List<Object?> get valores => [_nombre.text, _rol];

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _ejecutar(Future<bool> Function() tarea) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    await intentar(context, () async {
      if (await tarea() && mounted) Navigator.pop(context);
    });
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _guardar() => _ejecutar(() async {
    final p = widget.perfil;
    final nombre = _nombre.text.trim();
    exigir(nombre.isNotEmpty, tr('Escriba el nombre'));
    if (p != null) {
      await almacen.editarPerfil(p['id'], nombre: nombre, rol: _rol);
      return true;
    }
    return _pedirPin(
      context,
      PantallaPin(
        titulo: tr('PIN de {0}', [nombre]),
        nuevo: true,
        alCompletar: (v) => almacen.crearPerfil(nombre, _rol, v),
      ),
    );
  });

  Future<void> _ponerPin(Ficha p) async {
    final hecho = await _pedirPin(
      context,
      PantallaPin(
        titulo: tr('PIN de {0}', [p['nombre']]),
        nuevo: true,
        alCompletar: (v) =>
            almacen.editarPerfil(p['id'], nombre: p['nombre'], rol: p['rol'], pin: v),
      ),
    );
    if (hecho && mounted) aviso(context, tr('PIN cambiado'));
  }

  Future<void> _eliminar(Ficha p) => _ejecutar(() async {
    final tareas = almacen.datos.tipo('Programa').where((t) => t['responsable'] == p['nombre']);
    final si = await confirmar(
      context,
      tr('Eliminar a {0}', [p['nombre']]),
      [
        tr('Ya no podrá entrar. Lo que registró conserva su nombre.'),
        if (tareas.isNotEmpty) tr('Sus tareas de la agenda pasan a Tesorería.'),
      ].join(' '),
    );
    if (!si) return false;
    await almacen.eliminarPerfil(p['id']);
    return true;
  });

  @override
  Widget build(BuildContext context) {
    final p = widget.perfil;
    final primero = !almacen.conPerfiles;
    return protegido(
      Scaffold(
        appBar: AppBar(
          title: Text(p == null ? tr('Nuevo perfil') : tr('Editar perfil')),
          actions: [
            if (p != null)
              IconButton(
                tooltip: tr('Eliminar'),
                icon: const Icono(Iconos.eliminar),
                onPressed: _ocupado ? null : () => _eliminar(p),
              ),
          ],
        ),
        body: CuerpoFormulario(
          campos: [
            Campo(tr('Nombre'), _nombre),
            Titulo(tr('Rol')),
            if (primero)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                child: Text(tr('El primer perfil es el del tesorero. Después podrá crear los demás.')),
              ),
            Card(
              clipBehavior: Clip.antiAlias,
              child: RadioGroup<String>(
                groupValue: _rol,
                onChanged: (v) => setState(() => _rol = v ?? _rol),
                child: Column(
                  children: [
                    for (final r in permisosDeRol.keys)
                      RadioListTile<String>(
                        value: r,
                        enabled: !primero || r == rolTesorero,
                        title: Text(describirRol(r).nombre),
                        subtitle: Text(describirRol(r).nota),
                      ),
                  ],
                ),
              ),
            ),
            if (p != null) ...[
              const SizedBox(height: 12),
              Grupo([
                Renglon(
                  tr('Poner un PIN nuevo'),
                  icono: Iconos.llave,
                  nota: tr('Si lo olvidó. El anterior deja de servir'),
                  alTocar: _ocupado ? null : () => _ponerPin(p),
                ),
              ]),
            ],
          ],
          pie: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _ocupado ? null : _guardar,
              child: Text(p == null ? tr('Elegir el PIN') : tr('Guardar')),
            ),
          ),
        ),
      ),
    );
  }
}
