// Formularios de registro.
import 'package:flutter/material.dart';

import '../almacen.dart';
import '../aportantes.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../modelos.dart';
import '../pdf.dart';
import 'aportantes.dart';
import 'comunes.dart';
import 'iconos.dart';

Widget _botonGuardar(VoidCallback alPulsar) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: FilledButton.icon(
          onPressed: alPulsar, icon: const Icono(Iconos.listo), label: const Text('Guardar')),
    );

List<Widget> _accionBorrar(BuildContext context, bool visible, Future<void> Function(String) borrar, {String titulo = 'Anular registro'}) => [
      if (visible)
        IconButton(
          tooltip: titulo,
          icon: const Icono(Iconos.eliminar),
          onPressed: () async {
            final si = await confirmar(
                context, titulo, 'Se conservará el original en la bitácora.',boton:'Continuar');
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
  _Linea(this.conceptoId, this.deptoId, String monto)
      : monto = TextEditingController(text: monto);
  String conceptoId;
  String deptoId;
  final TextEditingController monto;
  bool designar = false; // se pidió elegir el departamento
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
  late final String sobreId;
  bool _guardando = false;
  bool? _alDirectorio; // null: según el caso
  final lineas = <_Linea>[];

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
    if (o == null) lineas.add(_Linea(l.conceptos.first.id, '', ''));
    for (final original in originales) {
      lineas.add(_Linea(original.conceptoId, original.deptoId, montoEditable(original.monto)));
    }
  }

  bool get _puedeAgregar =>
      persona.text.trim().isEmpty &&
      !const {'', 'anonimo'}.contains(sinAcentos(aportante.text));
  Aportante? get _homonimo => almacen.datos.aportantes
      .where((a) => normal(a.nombre) == normal(aportante.text))
      .firstOrNull;
  // Al editar un sobre antiguo o con un homónimo, la decisión es del usuario.
  bool get _agregar =>
      _puedeAgregar && (_alDirectorio ?? (widget.original == null && _homonimo == null));

  static final _aLaIzquierda = TextButton.styleFrom(alignment: Alignment.centerLeft);

  Widget _botonAgregar(Libro l) => TextButton.icon(
        style: _aLaIzquierda,
        onPressed: () => setState(() {
          final segundo = l.conceptos.length > 1 ? l.conceptos[1].id : l.conceptos.first.id;
          lineas.add(_Linea(segundo, '', ''));
        }),
        icon: const Icono(Iconos.agregar),
        label: const Text('Agregar otro concepto'),
      );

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
    final montos = lineas.map((x) => leerMonto(x.monto.text) ?? 0).toList();
    if (montos.any((m) => m <= 0)) {
      aviso(context, 'Escriba un monto mayor que cero en cada línea');
      return;
    }
    final o = widget.original;
    final nombre = aportante.text.trim();
    final dueno = almacen.datos.aportante(persona.text);
    final mismaPersona = o != null && o.personaId == persona.text.trim() && o.aportante == nombre;
    if (dueno != null && nombre.isNotEmpty && !mismaPersona && normal(dueno.nombre) != normal(nombre)) {
      aviso(context, 'El código ${dueno.codigo} pertenece a ${dueno.nombre}');
      return;
    }
    if (_guardando) return;
    _guardando = true;
    final numero = recibo.text.trim();
    final seguir = await revisarIngreso(
      context,
      recibo: o != null && o.recibo == numero ? null : numero,
      excepto: originales.map((i) => i.id).toSet(),
      lineas: lineas.map((x) => (x.conceptoId, x.deptoId)),
    );
    if (!seguir || !mounted) {
      _guardando = false;
      return;
    }
    final nuevo = _agregar ? Aportante(almacen.datos.siguienteCodigo(), nombre) : null;
    final codigo = nuevo?.codigo ?? dueno?.codigo ?? persona.text.trim();
    final nuevos = <Ingreso>[
      for (var i = 0; i < lineas.length; i++)
        Ingreso(
          id: i < originales.length ? originales[i].id : nuevoId(),
          regla: i < originales.length && originales[i].conceptoId == lineas[i].conceptoId ? originales[i].regla : null,
          sobreId: sobreId,
          fecha: fecha,
          recibo: recibo.text.trim(),
          personaId: nombre.isEmpty ? '' : codigo,
          aportante: nombre,
          conceptoId: lineas[i].conceptoId,
          deptoId: lineas[i].deptoId,
          cuentaId: cuentaId,
          metodo: metodo,
          monto: montos[i],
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
      if (mounted) aviso(context, 'No se guardó el sobre. Reintente. ${mensajeError(e)}');
      return;
    }
    if (!mounted) return;
    final compartir = await confirmar(
        context, 'Guardado', '¿Desea compartir el recibo?', boton: 'Compartir recibo');
    if (compartir && mounted) await compartirRecibo(context, nuevos.first);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = almacen.libro;
    final o = widget.original;
    final total = lineas.fold<int>(0, (a, x) => a + (leerMonto(x.monto.text) ?? 0));
    return protegido(Scaffold(
      appBar: AppBar(
        title: Text(o == null ? 'Nuevo ingreso' : 'Editar sobre'),
        actions: [
          if (o != null)
            IconButton(
                tooltip: 'Compartir recibo',
                icon: const Icono(Iconos.recibo), onPressed: () => compartirRecibo(context, o)),
          ..._accionBorrar(context, o != null,
              (m) => almacen.operar((d,u) => d.libro.ingresos.removeWhere((x) => originales.any((i) => i.id == x.id)), motivo:m), titulo: 'Anular sobre completo (${originales.length} líneas)'),
        ],
      ),
      // El total va en el cuerpo y no en bottomNavigationBar, que el teclado taparía.
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (o != null && l.ambiguo(o))
                  const Text('Recibo antiguo con líneas coincidentes. Revise el original. Solo se editará o imprimirá esta línea.'),
                CampoFecha(
                    etiqueta: 'Fecha',
                    valor: fecha,
                    alCambiar: (v) => setState(() => fecha = v ?? fecha)),
                Campo('Recibo / Sobre No.', recibo),
                CampoAportante(nombre: aportante, codigo: persona, alCambiar: () => setState(() {})),
                Campo('Código del aportante (para su estado)', persona, alCambiar: (_) => setState(() {})),
                if (_puedeAgregar)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.only(bottom: 12),
                    title: const Text('Agregar al directorio'),
                    subtitle: Text(_homonimo == null
                        ? 'Se le asignará el código ${almacen.datos.siguienteCodigo()}'
                        : 'Ya existe ${_homonimo!.nombre} (${_homonimo!.codigo}). Elíjalo en la lista o active esto si es otra persona.'),
                    value: _agregar,
                    onChanged: (v) => setState(() => _alDirectorio = v),
                  ),
                for (var i = 0; i < lineas.length; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Selector(
                          etiqueta: 'Concepto',
                          valor: lineas[i].conceptoId,
                          opciones: opcionesConceptos(l),
                          alCambiar: (v) => setState(() => lineas[i].conceptoId = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Campo('Monto', lineas[i].monto,
                            numero: true, alCambiar: (_) => setState(() {})),
                      ),
                    ],
                  ),
                  if (lineas[i].designar ||
                      lineas[i].deptoId.isNotEmpty ||
                      l.designadaSinDestino(lineas[i].conceptoId, '')) ...[
                    Selector(
                      etiqueta: l.designadaSinDestino(lineas[i].conceptoId, '')
                          ? 'Departamento designado'
                          : 'Departamento designado (opcional)',
                      valor: lineas[i].deptoId,
                      opciones: {'': 'Según el concepto', ...opcionesDeptos(l)},
                      alCambiar: (v) => setState(() => lineas[i].deptoId = v),
                    ),
                    if (o == null && i == lineas.length - 1) _botonAgregar(l),
                  ] else ...[
                    if (o == null && i == lineas.length - 1) _botonAgregar(l),
                    TextButton.icon(
                      style: _aLaIzquierda,
                      onPressed: () => setState(() => lineas[i].designar = true),
                      icon: const Icono(Iconos.departamentos),
                      label: const Text('Designar a un departamento'),
                    ),
                  ],
                  const Divider(),
                ],
                if (lineas.length > 1)
                  TextButton(
                    onPressed: () => setState(() => lineas.removeLast().monto.dispose()),
                    child: const Text('Quitar la última línea'),
                  ),
                Selector(
                    etiqueta: 'Cuenta donde entra',
                    valor: cuentaId,
                    opciones: opcionesCuentas(l),
                    alCambiar: (v) => setState(() => cuentaId = v)),
                Selector(
                    etiqueta: 'Método',
                    valor: metodo,
                    opciones: opcionesMetodos,
                    alCambiar: (v) => setState(() => metodo = v)),
                if (l.cuentas.any((c) => c.id == cuentaId && c.esBanco))
                  CampoFecha(
                      etiqueta: 'Fecha en banco',
                      valor: fechaBanco,
                      opcional: true,
                      alCambiar: (v) => setState(() => fechaBanco = v)),
                Campo('Observación', nota),
              ],
            ),
          ),
          Material(
            elevation: 3,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Total del sobre', style: Theme.of(context).textTheme.bodySmall),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(rd(total), style: Theme.of(context).textTheme.titleLarge),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(onPressed: _guardar, child: const Text('Guardar sobre')),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ));
  }
}

Future<void> compartirRecibo(BuildContext context, Ingreso i) async {
  final l = almacen.libro;
  if (l.ambiguo(i)) {
    final seguir = await confirmar(context, 'Recibo antiguo',
        'Existen líneas coincidentes sin identificador de sobre. El PDF incluirá únicamente esta línea.',
        boton: 'Continuar');
    if (!seguir || !context.mounted) return;
  }
  final lineas = l.lineasSobre(i);
  final numero = i.recibo.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  return generarPdf(context, 'Recibo_${numero}_${fechaIso(i.fecha)}.pdf',
      () => pdfRecibo(almacen.datos, lineas));
}

class FormEgreso extends StatefulWidget {
  const FormEgreso({super.key, this.original});
  final Egreso? original;
  @override
  State<FormEgreso> createState() => _FormEgresoState();
}

class _FormEgresoState extends State<FormEgreso> with GuardarUnaVez, AvisaAlSalir {
  @override
  List<Object?> get valores => [
        fecha, fechaBanco, categoriaId, deptoId, cuentaId, metodo, exento,
        comprobante.text, beneficiario.text, descripcion.text, monto.text, voto.text, ncf.text,
      ];

  late DateTime fecha;
  DateTime? fechaBanco;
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
    categoriaId = o?.categoriaId ?? l.categorias.firstWhere((c) => c.id != idRemesa).id;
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
      aviso(context, 'Escriba un monto mayor que cero');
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
      fechaBanco: fechaBanco,
    );
    await guardarYCerrar(() {
      if (o != null) l.egresos.removeWhere((x) => x.id == o.id);
      l.egresos.add(nuevo);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = almacen.libro;
    final o = widget.original;
    final m = leerMonto(monto.text) ?? 0;
    final imp = Calculo(l).impuestoDe(cuentaId, metodo, m, exento, tasa: o?.cuentaId == cuentaId ? o?.tasaAplicada : null);
    return protegido(Scaffold(
      appBar: AppBar(
        title: Text(o == null ? 'Nuevo egreso' : 'Editar egreso'),
        actions: _accionBorrar(context, o != null,
            (m) => almacen.operar((d,u) => d.libro.egresos.removeWhere((x) => x.id == o?.id),motivo:m)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CampoFecha(
              etiqueta: 'Fecha',
              valor: fecha,
              alCambiar: (v) => setState(() => fecha = v ?? fecha)),
          Campo('Comprobante / Cheque No.', comprobante),
          CampoBeneficiario(beneficiario),
          Campo('Descripción', descripcion),
          Selector(
              etiqueta: 'Categoría',
              valor: categoriaId,
              opciones: opcionesCategorias(l),
              alCambiar: (v) => setState(() => categoriaId = v)),
          if (categoriaId != idRemesa)
            Selector(
                etiqueta: 'Departamento',
                valor: deptoId,
                opciones: opcionesDeptos(l),
                alCambiar: (v) => setState(() => deptoId = v)),
          Selector(
              etiqueta: 'Cuenta que paga',
              valor: cuentaId,
              opciones: opcionesCuentas(l),
              alCambiar: (v) => setState(() => cuentaId = v)),
          Selector(
              etiqueta: 'Método',
              valor: metodo,
              opciones: opcionesMetodos,
              alCambiar: (v) => setState(() => metodo = v)),
          Campo('Monto', monto, numero: true, alCambiar: (_) => setState(() {})),
          SwitchListTile(
              title: const Text('Exento de impuesto'),
              value: exento,
              onChanged: (v) => setState(() => exento = v)),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('Impuesto: ${rd(imp)}   Total debitado: ${rd(m + imp)}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          Campo('Voto / Acta No.', voto),
          Campo('NCF / Factura', ncf),
          if (l.cuentas.any((c) => c.id == cuentaId && c.esBanco))
            CampoFecha(
                etiqueta: 'Fecha en banco',
                valor: fechaBanco,
                opcional: true,
                alCambiar: (v) => setState(() => fechaBanco = v)),
          _botonGuardar(_guardar),
        ],
      ),
    ));
  }
}

class FormTrasladoDepto extends StatefulWidget {
  const FormTrasladoDepto({super.key, this.original});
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
    desde = o?.desdeId ?? idGastosGenerales;
    hacia = o?.haciaId ?? l.departamentos.firstWhere((d) => d.id != idGastosGenerales).id;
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
      aviso(context, 'Revise el monto y que los departamentos sean distintos');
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
        title: const Text('Traslado entre departamentos'),
        actions: _accionBorrar(context, o != null,
            (m) => almacen.operar((d,u) => d.libro.trasladosDepto.removeWhere((x) => x.id == o?.id),motivo:m)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CampoFecha(
              etiqueta: 'Fecha',
              valor: fecha,
              alCambiar: (v) => setState(() => fecha = v ?? fecha)),
          Selector(
              etiqueta: 'Desde',
              valor: desde,
              opciones: opcionesDeptos(l),
              alCambiar: (v) => setState(() => desde = v)),
          Selector(
              etiqueta: 'Hacia',
              valor: hacia,
              opciones: opcionesDeptos(l),
              alCambiar: (v) => setState(() => hacia = v)),
          Campo('Monto', monto, numero: true),
          Campo('Motivo', motivo),
          Campo('Voto / Acta No.', voto),
          _botonGuardar(_guardar),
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
      aviso(context, 'Revise el monto y que las cuentas sean distintas');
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
        title: const Text('Traslado entre cuentas'),
        actions: _accionBorrar(context, o != null,
            (m) => almacen.operar((d,u) => d.libro.trasladosCuenta.removeWhere((x) => x.id == o?.id),motivo:m)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CampoFecha(
              etiqueta: 'Fecha',
              valor: fecha,
              alCambiar: (v) => setState(() => fecha = v ?? fecha)),
          Selector(
              etiqueta: 'Sale de',
              valor: desde,
              opciones: opcionesCuentas(l),
              alCambiar: (v) => setState(() => desde = v)),
          Selector(
              etiqueta: 'Entra a',
              valor: hacia,
              opciones: opcionesCuentas(l),
              alCambiar: (v) => setState(() => hacia = v)),
          Campo('Monto', monto, numero: true),
          Campo('Referencia', referencia),
          Campo('Descripción', descripcion),
          CampoFecha(
              etiqueta: 'Fecha en banco',
              valor: fechaBanco,
              opcional: true,
              alCambiar: (v) => setState(() => fechaBanco = v)),
          _botonGuardar(_guardar),
        ],
      ),
    ));
  }
}
