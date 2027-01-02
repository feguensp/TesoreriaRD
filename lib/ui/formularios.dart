// Formularios de registro.
import 'dart:convert';

import 'package:flutter/material.dart';

import '../adjuntos.dart';
import '../almacen.dart';
import '../animaciones.dart';
import '../aportantes.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../permisos.dart';
import '../modelos.dart';
import '../pdf.dart';
import 'adaptable.dart';
import 'aportantes.dart';
import 'comunes.dart';
import 'iconos.dart';
import 'persona.dart';

/// Con letra grande o poco ancho, el texto se ajusta para dejar sitio al total.
Widget _botonGuardar(String texto, VoidCallback alPulsar) => ConstrainedBox(
  constraints: const BoxConstraints(maxWidth: 200),
  child: FilledButton(
    onPressed: alPulsar,
    child: FittedBox(fit: BoxFit.scaleDown, child: Text(texto)),
  ),
);

List<Widget> _accionBorrar(BuildContext context, bool visible, Future<void> Function(String) borrar, {String? titulo}) => [
      if (visible && almacen.puede(Permiso.anular))
        IconButton(
          tooltip: titulo ?? tr('Anular registro'),
          icon: const Icono(Iconos.eliminar),
          onPressed: () async {
            final si = await confirmar(
                context, titulo ?? tr('Anular registro'), tr('Se conservará el original en la bitácora.'),boton:tr('Continuar'));
            if (!si || !context.mounted) return;
            final motivo=await pedirMotivo(context);
            if(motivo==null||!context.mounted)return;
            try{await borrar(motivo);}catch(e){if(context.mounted)aviso(context,mensajeError(e));return;}
            if(!context.mounted)return;
            Navigator.pop(context);
          },
        ),
    ];

class _Linea {
  _Linea(this.conceptoId, this.deptoId, String monto, {this.fija = false})
      : monto = TextEditingController(text: monto);
  String conceptoId;
  String deptoId;
  final TextEditingController monto;
  final bool fija; // renglón de siempre: solo se escribe el monto
  int get centavos => leerMonto(monto.text) ?? 0;
}

/// Un sobre puede tener varios conceptos; cada línea es un ingreso.
class FormIngreso extends StatefulWidget {
  const FormIngreso({super.key, this.original});
  final Ingreso? original;
  @override
  State<FormIngreso> createState() => _FormIngresoState();
}

class _FormIngresoState extends State<FormIngreso> with AvisaAlSalir {
  @override
  bool get guardando => _guardando;
  @override
  List<Object?> get valores => [
        fecha, fechaBanco, cuentaId, metodo, _alDirectorio,
        recibo.text, persona.text, aportante.text, nota.text,
        for (final x in lineas) ...[x.conceptoId, x.deptoId, x.monto.text],
        _partes?.$2, _visita,
      ];

  late DateTime fecha;
  DateTime? fechaBanco;
  late String cuentaId;
  late String metodo;
  final recibo = TextEditingController();
  final persona = TextEditingController();
  final aportante = TextEditingController();
  final nota = TextEditingController();
  late final List<Ingreso> originales;
  late String sobreId;
  bool _guardando = false;
  bool? _alDirectorio; // null: según el caso
  bool _visita = false;
  (String texto, String apellido)? _partes; // separación elegida para ese texto
  final lineas = <_Linea>[];
  bool _verRecibo = false, _verEntrada = false, _verNota = false;

  @override
  void initState() {
    super.initState();
    final o = widget.original;
    final l = almacen.libro;
    fecha = o?.fecha ?? fechaPorDefecto();
    fechaBanco = o?.fechaBanco;
    cuentaId = o?.cuentaId ?? l.cuentas.first.id;
    metodo = o?.metodo ?? 'Efectivo';
    recibo.text = o?.recibo ?? _siguienteRecibo(l);
    persona.text = o?.personaId ?? '';
    aportante.text = o?.aportante ?? '';
    nota.text = o?.nota ?? '';
    originales = o == null ? [] : l.lineasSobre(o);
    sobreId = o == null || o.sobreId.isEmpty ? nuevoId() : o.sobreId;
    if (o == null) _lineasDeSiempre(l);
    _verNota = nota.text.isNotEmpty;
    for (final original in originales) {
      lineas.add(_Linea(original.conceptoId, original.deptoId, montoEditable(original.monto)));
    }
  }

  void _lineasDeSiempre(Libro l) {
    for (final id in conceptosFijos) {
      if (l.conceptos.any((c) => c.id == id)) lineas.add(_Linea(id, '', '', fija: true));
    }
    if (lineas.isEmpty) lineas.add(_Linea(l.conceptos.first.id, '', '', fija: true));
  }

  /// Deja listo el siguiente sobre. Se conservan la fecha, la cuenta y el método.
  void _otroSobre() {
    final usadas = [...lineas];
    setState(() {
      sobreId = nuevoId(); // También redibuja los campos desde cero.
      for (final c in [persona, aportante, nota]) {
        c.clear();
      }
      recibo.text = _siguienteRecibo(almacen.libro);
      fechaBanco = null;
      _alDirectorio = null;
      _partes = null;
      _visita = false;
      _verRecibo = _verEntrada = _verNota = false;
      lineas.clear();
      _lineasDeSiempre(almacen.libro);
      _guardando = false;
      reiniciarValores();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final x in usadas) {
        x.monto.dispose();
      }
    });
  }

  /// Nombre y apellido con que entrará al directorio.
  Aportante _personaNueva(String codigo) {
    final texto = aportante.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final elegida = _partes;
    final apellido = elegida != null && elegida.$1 == texto ? elegida.$2 : dividirNombre(texto).$2;
    final nombres = texto.endsWith(apellido) ? texto.substring(0, texto.length - apellido.length) : texto;
    return Aportante.partes(codigo, nombres, apellido, miembro: !_visita);
  }

  Future<void> _separarNombre() async {
    final p = _personaNueva('');
    final v = await pedirPersona(context, tr('Nombre y apellido'), p);
    if (v == null || !mounted) return;
    setState(() {
      aportante.text = v.nombre;
      _partes = (v.nombre, v.apellido);
      _visita = !v.miembro;
    });
  }

  bool get _puedeAgregar =>
      persona.text.trim().isEmpty &&
      !const {'', 'anonimo'}.contains(sinAcentos(aportante.text));
  List<Aportante> get _homonimos => [
    for (final a in almacen.datos.aportantes)
      if (normal(a.nombre) == normal(aportante.text)) a,
  ];
  Aportante? get _homonimo => _homonimos.firstOrNull;

  /// Un inactivo no sale en la lista, pero escribir su nombre completo lo reconoce.
  Aportante? get _inactivo {
    if (!_puedeAgregar) return null;
    final a = _homonimos.singleOrNull;
    return a == null || a.activo ? null : a;
  }

  // Al editar un sobre antiguo o con un homónimo, la decisión es del usuario.
  bool get _agregar =>
      _puedeAgregar && (_alDirectorio ?? (widget.original == null && _homonimo == null));

  void _agregarLinea() => setState(() {
    final usados = lineas.map((x) => x.conceptoId).toSet();
    final libres = almacen.libro.conceptos.where((c) => !usados.contains(c.id));
    lineas.add(_Linea((libres.firstOrNull ?? almacen.libro.conceptos.first).id, '', ''));
  });

  /// Las reglas de una línea: las que tenía el sobre, o las de hoy.
  Concepto? _regla(Libro l, int i) {
    final x = lineas[i];
    final anterior = i < originales.length && originales[i].conceptoId == x.conceptoId ? originales[i].regla : null;
    return anterior ?? l.conceptos.where((c) => c.id == x.conceptoId).firstOrNull;
  }

  /// El departamento solo se pregunta si el concepto no dice a dónde va. Un sobre antiguo conserva el suyo.
  bool _pideDepto(Libro l, int i) {
    final c = _regla(l, i);
    return lineas[i].deptoId.isNotEmpty || c != null && c.deptoId.isEmpty && c.local > 0.0000001;
  }

  /// A dónde va el dinero de un concepto.
  String _destino(Libro l, Concepto? c) {
    if (c == null) return '';
    if (c.local <= 0.0000001) return tr('Todo va al campo');
    final depto = c.deptoId.isEmpty ? '' : l.nombreDepto(c.deptoId);
    if (c.local >= 0.9999999) return depto.isEmpty ? tr('Todo queda en la iglesia') : tr('Todo va a {0}', [depto]);
    return tr('{0} queda en la iglesia', [pct(c.local)]);
  }

  /// Lo que se queda en la iglesia si se guarda ahora.
  int _local(Libro l) {
    final calc = Calculo(l);
    var suma = 0;
    for (final (i, x) in lineas.indexed) {
      if (x.centavos <= 0) continue;
      final igual = i < originales.length && originales[i].conceptoId == x.conceptoId;
      suma += calc
          .reparto(
            Ingreso(
              id: '',
              fecha: fecha,
              conceptoId: x.conceptoId,
              cuentaId: cuentaId,
              monto: x.centavos,
              regla: igual ? originales[i].regla : null,
            ),
          )
          .local;
    }
    return suma;
  }

  String _siguienteRecibo(Libro l) {
    var mayor = 0;
    for (final i in l.ingresos) {
      final n = int.tryParse(i.recibo) ?? 0;
      if (n > mayor) mayor = n;
    }
    return (mayor + 1).toString().padLeft(4, '0');
  }

  @override
  void dispose() {
    recibo.dispose();
    persona.dispose();
    aportante.dispose();
    nota.dispose();
    for (final x in lineas) {
      x.monto.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (lineas.any((x) => !montoValido(x.monto.text) || x.centavos < 0)) {
      aviso(context, avisoMonto);
      return;
    }
    // En un sobre nuevo, lo que se deja en blanco no se guarda.
    final usadas = widget.original == null ? lineas.where((x) => x.centavos > 0).toList() : lineas;
    if (usadas.isEmpty || usadas.any((x) => x.centavos <= 0)) {
      aviso(
        context,
        widget.original == null
            ? tr('Escriba al menos un monto')
            : tr('Escriba un monto mayor que cero en cada línea'),
      );
      return;
    }
    final o = widget.original;
    final nombre = aportante.text.trim();
    final dueno = almacen.datos.aportante(persona.text);
    final mismaPersona = o != null && o.personaId == persona.text.trim() && o.aportante == nombre;
    if (dueno != null && nombre.isNotEmpty && !mismaPersona && normal(dueno.nombre) != normal(nombre)) {
      aviso(context, tr('El código {0} pertenece a {1}', [dueno.codigo, dueno.nombre]));
      return;
    }
    if (_guardando) return;
    _guardando = true;
    final numero = limpiarRecibo(recibo.text);
    final seguir = await revisarIngreso(
      context,
      recibo: o != null && o.recibo == numero ? null : numero,
      excepto: originales.map((i) => i.id).toSet(),
      lineas: usadas.map((x) => (x.conceptoId, x.deptoId)),
    );
    if (!seguir || !mounted) {
      _guardando = false;
      return;
    }
    final nuevo = _agregar ? _personaNueva(almacen.datos.siguienteCodigo()) : null;
    final codigo = nuevo?.codigo ?? dueno?.codigo ?? _inactivo?.codigo ?? persona.text.trim();
    final nuevos = <Ingreso>[
      for (var i = 0; i < usadas.length; i++)
        Ingreso(
          id: i < originales.length ? originales[i].id : nuevoId(),
          regla: i < originales.length && originales[i].conceptoId == usadas[i].conceptoId ? originales[i].regla : null,
          sobreId: sobreId,
          fecha: fecha,
          recibo: numero,
          personaId: nombre.isEmpty ? '' : codigo,
          aportante: nombre,
          conceptoId: usadas[i].conceptoId,
          deptoId: usadas[i].deptoId,
          cuentaId: cuentaId,
          metodo: metodo,
          monto: usadas[i].centavos,
          fechaBanco: i < originales.length && fechaBanco == o?.fechaBanco
              ? originales[i].fechaBanco : fechaBanco,
          nota: nota.text.trim(),
        ),
    ];
    try {
      await almacen.guardarSobre(nuevos,
          reemplazar: originales.map((i) => i.id).toSet(), alDirectorio: nuevo);
    } catch (e) {
      _guardando = false;
      if (mounted) aviso(context, tr('No se guardó el sobre. Reintente. {0}', [mensajeError(e)]));
      return;
    }
    if (!mounted) return;
    if (o != null) {
      Navigator.pop(context);
      return;
    }
    FocusScope.of(context).unfocus();
    // El aviso puede seguir a la vista después de salir de esta pantalla.
    final navegador = Navigator.of(context);
    _otroSobre();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      aviso(
        context,
        numero.isEmpty ? tr('Sobre guardado') : tr('Sobre {0} guardado', [numeroSobre(numero)]),
        accion: SnackBarAction(
          label: tr('Compartir recibo'),
          onPressed: () {
            if (navegador.mounted) compartirRecibo(navegador.context, nuevos.first);
          },
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = almacen.libro;
    final o = widget.original;
    final textos = Theme.of(context).textTheme;
    final colores = Theme.of(context).colorScheme;
    final m = Marca.de(context);
    final total = lineas.fold<int>(0, (a, x) => a + x.centavos);
    final local = _local(l);
    final dueno = almacen.datos.aportante(persona.text);
    final otros = {for (final c in l.conceptos) if (!lineas.any((x) => x.fija && x.conceptoId == c.id)) c.id};

    Widget linea(int i) {
      final x = lineas[i];
      final monto = CampoMonto(
        x.fija ? l.nombreConcepto(x.conceptoId) : tr('Monto'),
        x.monto,
        alCambiar: () => setState(() {}),
      );
      if (x.fija) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.nombreConcepto(x.conceptoId), style: textos.bodyLarge),
                    Text(_destino(l, _regla(l, i)), style: textos.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              monto,
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Selector(
              etiqueta: tr('Concepto'),
              valor: x.conceptoId,
              opciones: {
                for (final e in opcionesConceptos(l).entries)
                  if (otros.contains(e.key) || e.key == x.conceptoId) e.key: e.value,
              },
              alCambiar: (v) => setState(() {
                x.conceptoId = v;
                x.deptoId = '';
              }),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _pideDepto(l, i)
                      ? Selector(
                          etiqueta: tr('Departamento'),
                          valor: x.deptoId,
                          opciones: {'': tr('Según el concepto'), ...opcionesDeptos(l)},
                          alCambiar: (v) => setState(() => x.deptoId = v),
                        )
                      : Padding(
                          padding: const EdgeInsets.only(top: 34),
                          child: Text(_destino(l, _regla(l, i)), style: textos.bodySmall),
                        ),
                ),
                const SizedBox(width: 12),
                SizedBox(width: 124, child: Etiquetado(tr('Monto'), monto)),
              ],
            ),
            Row(
              children: [
                Expanded(child: Text(
                  x.deptoId.isNotEmpty
                      ? tr('Designado a {0}', [l.nombreDepto(x.deptoId)])
                      : _pideDepto(l, i)
                      ? _destino(l, _regla(l, i))
                      : '',
                  style: textos.bodySmall,
                )),
                if (lineas.length > 1 && (o == null || i == lineas.length - 1))
                  TextButton(
                    onPressed: () => setState(() => lineas.removeAt(i).monto.dispose()),
                    child: Text(tr('Quitar')),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    return protegido(Scaffold(
      appBar: AppBar(
        title: Text(
          recibo.text.trim().isEmpty ? tr('Sobre') : tr('Sobre {0}', [numeroSobre(recibo.text)]),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (o != null)
            IconButton(
                tooltip: tr('Compartir recibo'),
                icon: const Icono(Iconos.recibo), onPressed: () => compartirRecibo(context, o)),
          ..._accionBorrar(context, o != null,
              (m) => almacen.operar((d,u) => d.libro.ingresos.removeWhere((x) => originales.any((i) => i.id == x.id)), motivo:m), titulo: tr('Anular sobre completo ({0} líneas)', [originales.length])),
          BotonFecha(fecha, (v) => setState(() => fecha = v)),
          const SizedBox(width: 8),
        ],
      ),
      body: CuerpoFormulario(
        permiso: Permiso.registrar,
        key: ValueKey(sobreId),
        campos: [
          if (o != null && l.ambiguo(o))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(tr('Recibo antiguo con líneas coincidentes. Revise el original. Solo se editará o imprimirá esta línea.')),
            ),
          CampoAportante(
            nombre: aportante,
            codigo: persona,
            nota: dueno == null
                ? (aportante.text.trim().isEmpty ? tr('Déjelo en blanco si es anónimo') : null)
                : tr('Está en el directorio con el código {0}', [dueno.codigo]),
            alCambiar: () => setState(() {}),
          ),
          if (_puedeAgregar)
            SwitchListTile(
              contentPadding: const EdgeInsets.only(bottom: 12),
              title: Text(tr('Agregar al directorio')),
              subtitle: Text(_homonimo == null
                  ? tr('Se le asignará el código {0}', [almacen.datos.siguienteCodigo()])
                  : _inactivo != null
                  ? tr('{0} ({1}) está inactivo. El sobre llevará su código. Active esto si es otra persona.', [_inactivo!.nombre, _inactivo!.codigo])
                  : tr('Ya existe {0} ({1}). Elíjalo en la lista o active esto si es otra persona.', [_homonimo!.nombre, _homonimo!.codigo])),
              value: _agregar,
              onChanged: (v) => setState(() => _alDirectorio = v),
            ),
          if (_agregar) ...[
            SelectorMiembro(!_visita, (v) => setState(() => _visita = !v)),
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _personaNueva('').apellido.isEmpty
                          ? tr('Entrará sin apellido')
                          : tr('Nombre: {0}. Apellido: {1}', [_personaNueva('').nombres, _personaNueva('').apellido]),
                      style: textos.bodySmall,
                    ),
                  ),
                  TextButton(onPressed: _separarNombre, child: Text(tr('Cambiar'))),
                ],
              ),
            ),
          ],
          Material(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: CustomPaint(
              painter: _Solapa(m.linea),
              child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 40, 16, 6),
              child: Acomodar(child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(o == null ? tr('Llene solo lo que trae el sobre') : tr('Lo que trae el sobre'),
                      style: textos.titleMedium),
                  for (var i = 0; i < lineas.length; i++) ...[
                    linea(i),
                    const Divider(height: 1),
                  ],
                  if (o == null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _agregarLinea,
                        icon: const Icono(Iconos.agregar, tamano: 20),
                        label: Text(tr('Otro concepto o departamento')),
                      ),
                    )
                  else
                    const SizedBox(height: 10),
                ],
              )),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Grupo([
            Renglon(
              tr('Entra en {0}, {1}', [l.nombreCuenta(cuentaId), _modo(metodo)]),
              icono: Iconos.cuentas,
              cola: Text(_verEntrada ? tr('Listo') : tr('Cambiar'), style: textos.titleSmall),
              alTocar: () => setState(() => _verEntrada = !_verEntrada),
            ),
            if (_verEntrada)
              _Dentro([
                Pareja(
                  Selector(
                      etiqueta: tr('Cuenta donde entra'),
                      valor: cuentaId,
                      opciones: opcionesCuentas(l),
                      alCambiar: (v) => setState(() => cuentaId = v)),
                  Selector(
                      etiqueta: tr('Método'),
                      valor: metodo,
                      opciones: opcionesMetodos,
                      alCambiar: (v) => setState(() => metodo = v)),
                ),
                if (l.cuentas.any((c) => c.id == cuentaId && c.esBanco))
                  CampoFecha(
                      etiqueta: tr('Fecha en banco'),
                      valor: fechaBanco,
                      opcional: true,
                      alCambiar: (v) => setState(() => fechaBanco = v)),
              ]),
            Renglon(
              recibo.text.trim().isEmpty ? tr('Sin número de recibo') : tr('Recibo {0}', [numeroSobre(recibo.text)]),
              icono: Iconos.recibo,
              nota: persona.text.trim().isEmpty ? null : tr('Código del aportante {0}', [persona.text.trim()]),
              cola: Text(_verRecibo ? tr('Listo') : tr('Cambiar'), style: textos.titleSmall),
              alTocar: () => setState(() => _verRecibo = !_verRecibo),
            ),
            if (_verRecibo)
              _Dentro([
                Pareja(
                  Campo(tr('Recibo o sobre No.'), recibo, alCambiar: (_) => setState(() {})),
                  Campo(tr('Código del aportante'), persona, alCambiar: (_) => setState(() {})),
                ),
              ]),
            if (_verNota)
              _Dentro([Campo(tr('Nota'), nota, enfocar: o == null)])
            else
              Renglon(tr('Agregar una nota'),
                  icono: Iconos.agregar, alTocar: () => setState(() => _verNota = true)),
          ]),
        ],
        pie: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (total > 0) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(tr('Iglesia {0}', [cifra(local)]),
                        style: textos.titleSmall?.copyWith(color: colores.secondary)),
                  ),
                  Text(tr('Campo {0}', [cifra(total - local)]),
                      style: textos.titleSmall?.copyWith(color: colores.tertiary)),
                ],
              ),
              const SizedBox(height: 6),
              BarraDosColores(local / total, alto: 14, radio: 4),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(child: TotalPie(tr('Total'), total)),
                const SizedBox(width: 12),
                _botonGuardar(tr('Guardar sobre'), _guardar),
              ],
            ),
          ],
        ),
      ),
    ));
  }
}

String _modo(String metodo) => switch (metodo) {
  'Efectivo' => tr('en efectivo'),
  'Tarjeta débito' => tr('con tarjeta'),
  _ => tr('por {0}', [trDato(metodo).toLowerCase()]),
};

/// Campos que aparecen al abrir una fila.
class _Dentro extends StatelessWidget {
  const _Dentro(this.hijos);
  final List<Widget> hijos;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos),
  );
}

/// Solapa del sobre de diezmo.
class _Solapa extends CustomPainter {
  _Solapa(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) => canvas.drawPath(
    Path()..addPolygon([Offset.zero, Offset(s.width, 0), Offset(s.width / 2, 32)], true),
    Paint()..color = color,
  );
  @override
  bool shouldRepaint(_Solapa o) => o.color != color;
}

Future<void> compartirRecibo(BuildContext context, Ingreso i) async {
  final l = almacen.libro;
  if (l.ambiguo(i)) {
    final seguir = await confirmar(context, tr('Recibo antiguo'),
        tr('Existen líneas coincidentes sin identificador de sobre. El PDF incluirá únicamente esta línea.'),
        boton: tr('Continuar'));
    if (!seguir || !context.mounted) return;
  }
  final lineas = l.lineasSobre(i);
  final numero = numeroSobre(i.recibo).replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  return generarPdf(context, 'Recibo_${numero}_${fechaIso(i.fecha)}.pdf',
      () => pdfRecibo(almacen.datos, lineas, logo: almacen.logo));
}

class FormEgreso extends StatefulWidget {
  const FormEgreso({super.key, this.original, this.remesa = false});
  final Egreso? original;
  final bool remesa; // pago de la remesa al campo
  @override
  State<FormEgreso> createState() => _FormEgresoState();
}

class _FormEgresoState extends State<FormEgreso> with GuardarUnaVez, AvisaAlSalir {
  @override
  List<Object?> get valores => [
        fecha, fechaBanco, categoriaId, deptoId, cuentaId, metodo, exento,
        comprobante.text, beneficiario.text, descripcion.text, monto.text, voto.text, ncf.text, soporte,
      ];

  late DateTime fecha;
  DateTime? fechaBanco;
  late String soporte = widget.original?.soporte ?? '';
  late String soporteNombre = widget.original?.soporteNombre ?? '';
  late String categoriaId;
  late String deptoId;
  late String cuentaId;
  late String metodo;
  late bool exento;
  final comprobante = TextEditingController();
  final beneficiario = TextEditingController();
  final descripcion = TextEditingController();
  final monto = TextEditingController();
  final voto = TextEditingController();
  final ncf = TextEditingController();

  @override
  void initState() {
    super.initState();
    final o = widget.original;
    final l = almacen.libro;
    fecha = o?.fecha ?? fechaPorDefecto();
    fechaBanco = o?.fechaBanco;
    categoriaId = o?.categoriaId ??
        (widget.remesa ? idRemesa : l.categorias.firstWhere((c) => c.id != idRemesa).id);
    deptoId = (o == null || o.deptoId.isEmpty) ? idGastosGenerales : o.deptoId;
    cuentaId = o?.cuentaId ?? l.cuentas.first.id;
    metodo = o?.metodo ?? 'Efectivo';
    exento = o?.exento ?? false;
    comprobante.text = o?.comprobante ?? '';
    beneficiario.text = o?.beneficiario ?? '';
    descripcion.text = o?.descripcion ?? '';
    monto.text = o == null ? '' : montoEditable(o.monto);
    voto.text = o?.voto ?? '';
    ncf.text = o?.ncf ?? '';
  }

  @override
  void dispose() {
    for (final c in [comprobante, beneficiario, descripcion, monto, voto, ncf]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    final m = leerMonto(monto.text) ?? 0;
    if (m <= 0) {
      aviso(context, tr('Escriba un monto mayor que cero'));
      return;
    }
    final l = almacen.libro;
    final o = widget.original;
    final nuevo = Egreso(
      id: o?.id ?? nuevoId(),
      fecha: fecha,
      comprobante: comprobante.text.trim(),
      beneficiario: beneficiario.text.trim(),
      descripcion: descripcion.text.trim(),
      categoriaId: categoriaId,
      deptoId: categoriaId == idRemesa ? '' : deptoId,
      cuentaId: cuentaId,
      metodo: metodo,
      monto: m,
      tasaAplicada: o != null && o.cuentaId == cuentaId ? o.tasaAplicada :
          (Calculo(l).cuenta(cuentaId)?.esBanco == true ? l.tasaImpuesto : 0),
      exento: exento,
      voto: voto.text.trim(),
      ncf: ncf.text.trim(),
      soporte: soporte,
      soporteNombre: soporteNombre,
      fechaBanco: fechaBanco,
    );
    await guardarYCerrar(() {
      if (o != null) l.egresos.removeWhere((x) => x.id == o.id);
      l.egresos.add(nuevo);
    });
  }

  Future<void> _adjuntar() async {
    try {
      final f = await elegirSoporte(context);
      if (f == null || !mounted) return;
      setState(() {
        soporte = base64Encode(f.bytes);
        soporteNombre = f.nombre;
      });
    } catch (e) {
      if (mounted) aviso(context, mensajeError(e));
    }
  }

  Future<void> _verSoporte() async {
    try {
      final bytes = esAdjunto(soporte) ? await almacen.adjunto(soporte) : base64Decode(soporte);
      if (mounted) await entregarArchivo(context, soporteNombre, bytes, 'application/octet-stream');
    } catch (e) {
      if (mounted) aviso(context, tr('No se pudo abrir el archivo. {0}', [mensajeError(e)]));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = almacen.libro;
    final o = widget.original;
    final m = leerMonto(monto.text) ?? 0;
    final imp = Calculo(l).impuestoDe(cuentaId, metodo, m, exento, tasa: o?.cuentaId == cuentaId ? o?.tasaAplicada : null);
    final textos = Theme.of(context).textTheme;
    final remesa = categoriaId == idRemesa;
    final banco = l.cuentas.any((c) => c.id == cuentaId && c.esBanco);
    final categoria = Selector(
        etiqueta: tr('Categoría'),
        valor: categoriaId,
        opciones: opcionesCategorias(l),
        alCambiar: (v) => setState(() => categoriaId = v));
    return protegido(Scaffold(
      appBar: AppBar(
        title: Text(remesa ? tr('Pago de remesa') : tr('Gasto')),
        actions: [
          if (soporte.isNotEmpty && !almacen.puede(Permiso.registrar))
            IconButton(
              tooltip: tr('Ver el comprobante'),
              icon: const Icono(Iconos.adjunto),
              onPressed: _verSoporte,
            ),
          ..._accionBorrar(context, o != null,
            (m) => almacen.operar((d,u) => d.libro.egresos.removeWhere((x) => x.id == o?.id),motivo:m), titulo: tr('Anular gasto')),
          BotonFecha(fecha, (v) => setState(() => fecha = v)),
          const SizedBox(width: 8),
        ],
      ),
      body: CuerpoFormulario(
        permiso: Permiso.registrar,
        campos: [
          Etiquetado(
            tr('¿Cuánto se pagó?'),
            TextField(contextMenuBuilder: menuDeTexto, magnifierConfiguration: lupa(context), 
              controller: monto,
              textAlign: TextAlign.end,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: textos.displayMedium?.copyWith(fontFamily: Marca.de(context).cifras),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: '0.00',
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(left: 16, right: 8),
                  child: Text('RD\$', style: textos.titleLarge?.copyWith(color: Marca.de(context).suave)),
                ),
                prefixIconConstraints: const BoxConstraints(),
              ),
            ),
          ),
          CampoBeneficiario(beneficiario),
          Campo(tr('¿Por qué?'), descripcion),
          if (remesa)
            categoria
          else
            Pareja(
              Selector(
                  etiqueta: tr('Departamento'),
                  valor: deptoId,
                  opciones: opcionesDeptos(l),
                  alCambiar: (v) => setState(() => deptoId = v)),
              categoria,
            ),
          Pareja(
            Selector(
                etiqueta: tr('Cuenta que paga'),
                valor: cuentaId,
                opciones: opcionesCuentas(l),
                alCambiar: (v) => setState(() => cuentaId = v)),
            Selector(
                etiqueta: tr('Método'),
                valor: metodo,
                opciones: opcionesMetodos,
                alCambiar: (v) => setState(() => metodo = v)),
          ),
          Titulo(tr('Comprobantes')),
          Pareja(
            Campo(
              metodo == 'Cheque' ? tr('Cheque No.') : tr('Comprobante No.'),
              comprobante,
              // Otros comprobantes pueden llevar letras.
              teclado: metodo == 'Cheque' ? TextInputType.number : null,
            ),
            Campo(tr('NCF o factura'), ncf),
          ),
          Pareja(
            Campo(tr('Voto o acta No.'), voto),
            Etiquetado(
              tr('Foto o PDF'),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 48),
                  side: BorderSide(color: Marca.de(context).borde),
                ),
                onPressed: soporte.isEmpty ? _adjuntar : _verSoporte,
                icon: const Icono(Iconos.adjunto, tamano: 20),
                label: Text(soporte.isEmpty ? tr('Adjuntar') : tr('Ver'), overflow: TextOverflow.ellipsis),
              ),
            ),
          ),
          if (soporte.isNotEmpty)
            Row(
              children: [
                Expanded(child: Text(soporteNombre, style: textos.bodySmall)),
                TextButton(
                  onPressed: () => setState(() => soporte = soporteNombre = ''),
                  child: Text(tr('Quitar archivo')),
                ),
              ],
            ),
          if (banco)
            CampoFecha(
                etiqueta: tr('Fecha en banco'),
                valor: fechaBanco,
                opcional: true,
                alCambiar: (v) => setState(() => fechaBanco = v)),
          Grupo([
            SwitchListTile(
              title: Text(tr('Exento del impuesto bancario')),
              value: exento,
              onChanged: (v) => setState(() => exento = v),
            ),
          ]),
        ],
        pie: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (imp > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(child: Text(tr('Impuesto bancario'), style: textos.bodySmall)),
                    Cifra(imp, tamano: 14.5),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(child: TotalPie(banco ? tr('Sale del banco') : tr('Sale de la caja'), m + imp)),
                const SizedBox(width: 12),
                _botonGuardar(remesa ? tr('Guardar pago') : tr('Guardar gasto'), _guardar),
              ],
            ),
          ],
        ),
      ),
    ));
  }
}

class FormTrasladoDepto extends StatefulWidget {
  const FormTrasladoDepto({super.key, this.original, this.desde, this.hacia});
  final String? desde;
  final String? hacia;
  final TrasladoDepto? original;
  @override
  State<FormTrasladoDepto> createState() => _FormTrasladoDeptoState();
}

class _FormTrasladoDeptoState extends State<FormTrasladoDepto> with GuardarUnaVez, AvisaAlSalir {
  @override
  List<Object?> get valores => [
        fecha, desde, hacia, monto.text, motivo.text, voto.text,
      ];

  late DateTime fecha;
  late String desde;
  late String hacia;
  final monto = TextEditingController();
  final motivo = TextEditingController();
  final voto = TextEditingController();

  @override
  void initState() {
    super.initState();
    final o = widget.original;
    final l = almacen.libro;
    fecha = o?.fecha ?? fechaPorDefecto();
    final otro = l.departamentos.firstWhere((d) => d.id != idGastosGenerales).id;
    hacia = o?.haciaId ?? widget.hacia ?? (widget.desde == otro ? idGastosGenerales : otro);
    desde = o?.desdeId ?? widget.desde ?? (hacia == idGastosGenerales ? otro : idGastosGenerales);
    monto.text = o == null ? '' : montoEditable(o.monto);
    motivo.text = o?.motivo ?? '';
    voto.text = o?.voto ?? '';
  }

  @override
  void dispose() {
    monto.dispose();
    motivo.dispose();
    voto.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final m = leerMonto(monto.text) ?? 0;
    if (m <= 0 || desde == hacia) {
      aviso(context, tr('Revise el monto y que los departamentos sean distintos'));
      return;
    }
    final l = almacen.libro;
    final o = widget.original;
    final nuevo = TrasladoDepto(
        id: o?.id ?? nuevoId(), fecha: fecha, desdeId: desde, haciaId: hacia, monto: m,
        motivo: motivo.text.trim(), voto: voto.text.trim());
    await guardarYCerrar(() {
      if (o != null) l.trasladosDepto.removeWhere((x) => x.id == o.id);
      l.trasladosDepto.add(nuevo);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = almacen.libro;
    final o = widget.original;
    return protegido(Scaffold(
      appBar: AppBar(
        title: Text(tr('Entre departamentos')),
        actions: [
          ..._accionBorrar(context, o != null,
            (m) => almacen.operar((d,u) => d.libro.trasladosDepto.removeWhere((x) => x.id == o?.id),motivo:m)),
          BotonFecha(fecha, (v) => setState(() => fecha = v)),
          const SizedBox(width: 8),
        ],
      ),
      body: CuerpoFormulario(
        permiso: Permiso.registrar,
        pie: Row(
          children: [
            Expanded(child: TotalPie(tr('Se mueve'), leerMonto(monto.text) ?? 0)),
            const SizedBox(width: 12),
            _botonGuardar(tr('Guardar traslado'), _guardar),
          ],
        ),
        campos: [
          Selector(
              etiqueta: tr('Desde'),
              valor: desde,
              opciones: opcionesDeptos(l),
              alCambiar: (v) => setState(() => desde = v)),
          Selector(
              etiqueta: tr('Hacia'),
              valor: hacia,
              opciones: opcionesDeptos(l),
              alCambiar: (v) => setState(() => hacia = v)),
          Campo(tr('Monto'), monto, numero: true, alCambiar: (_) => setState(() {})),
          Campo(tr('Motivo'), motivo),
          Campo(tr('Voto o acta No.'), voto),
        ],
      ),
    ));
  }
}

class FormTrasladoCuenta extends StatefulWidget {
  const FormTrasladoCuenta({super.key, this.original});
  final TrasladoCuenta? original;
  @override
  State<FormTrasladoCuenta> createState() => _FormTrasladoCuentaState();
}

class _FormTrasladoCuentaState extends State<FormTrasladoCuenta> with GuardarUnaVez, AvisaAlSalir {
  @override
  List<Object?> get valores => [
        fecha, fechaBanco, desde, hacia, monto.text, referencia.text, descripcion.text,
      ];

  late DateTime fecha;
  DateTime? fechaBanco;
  late String desde;
  late String hacia;
  final monto = TextEditingController();
  final referencia = TextEditingController();
  final descripcion = TextEditingController();

  @override
  void initState() {
    super.initState();
    final o = widget.original;
    final l = almacen.libro;
    fecha = o?.fecha ?? fechaPorDefecto();
    fechaBanco = o?.fechaBanco;
    desde = o?.desdeId ?? l.cuentas.first.id;
    hacia = o?.haciaId ?? l.cuentas.last.id;
    monto.text = o == null ? '' : montoEditable(o.monto);
    referencia.text = o?.referencia ?? '';
    descripcion.text = o?.descripcion ?? '';
  }

  @override
  void dispose() {
    monto.dispose();
    referencia.dispose();
    descripcion.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final m = leerMonto(monto.text) ?? 0;
    if (m <= 0 || desde == hacia) {
      aviso(context, tr('Revise el monto y que las cuentas sean distintas'));
      return;
    }
    final l = almacen.libro;
    final o = widget.original;
    final nuevo = TrasladoCuenta(
        id: o?.id ?? nuevoId(), fecha: fecha, desdeId: desde, haciaId: hacia, monto: m,
        referencia: referencia.text.trim(), descripcion: descripcion.text.trim(),
        fechaBanco: fechaBanco);
    await guardarYCerrar(() {
      if (o != null) l.trasladosCuenta.removeWhere((x) => x.id == o.id);
      l.trasladosCuenta.add(nuevo);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = almacen.libro;
    final o = widget.original;
    return protegido(Scaffold(
      appBar: AppBar(
        title: Text(tr('Entre cuentas')),
        actions: [
          ..._accionBorrar(context, o != null,
            (m) => almacen.operar((d,u) => d.libro.trasladosCuenta.removeWhere((x) => x.id == o?.id),motivo:m)),
          BotonFecha(fecha, (v) => setState(() => fecha = v)),
          const SizedBox(width: 8),
        ],
      ),
      body: CuerpoFormulario(
        permiso: Permiso.registrar,
        pie: Row(
          children: [
            Expanded(child: TotalPie(tr('Se mueve'), leerMonto(monto.text) ?? 0)),
            const SizedBox(width: 12),
            _botonGuardar(tr('Guardar traslado'), _guardar),
          ],
        ),
        campos: [
          Selector(
              etiqueta: tr('Sale de'),
              valor: desde,
              opciones: opcionesCuentas(l),
              alCambiar: (v) => setState(() => desde = v)),
          Selector(
              etiqueta: tr('Entra a'),
              valor: hacia,
              opciones: opcionesCuentas(l),
              alCambiar: (v) => setState(() => hacia = v)),
          Campo(tr('Monto'), monto, numero: true, alCambiar: (_) => setState(() {})),
          Campo(tr('Referencia'), referencia),
          Campo(tr('Descripción'), descripcion),
          CampoFecha(
              etiqueta: tr('Fecha en banco'),
              valor: fechaBanco,
              opcional: true,
              alCambiar: (v) => setState(() => fechaBanco = v)),
        ],
      ),
    ));
  }
}
