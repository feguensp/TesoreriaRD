import 'package:flutter/material.dart';

import '../agenda.dart';
import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../permisos.dart';
import '../modelos.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'gestion_local.dart' show intentar, pedir;
import 'iconos.dart';
import 'marcas.dart';

/// Cómo se reparte y clasifica el dinero.
class PantallaReglas extends StatelessWidget {
  const PantallaReglas({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final l = almacen.libro;
      final bancos = l.cuentas.where((c) => c.esBanco).length;
      final cajas = l.cuentas.length - bancos;
      final textos = Theme.of(context).textTheme;
      Widget lista(Tipo t, Dibujo icono, String nota) => Renglon(trDato(_titulos[t]),
          icono: icono, nota: nota, alTocar: () => abrir(context, ListaConfig(t)));
      return Scaffold(
        appBar: AppBar(title: Text(tr('Reglas del libro'))),
        body: ListView(
          padding: margen(context, arriba: 0),
          children: [
            Titulo(tr('Dónde se guarda y de quién es')),
            Grupo([
              lista(Tipo.cuentas, Iconos.cuentas,
                  tr('{0} {1} y {2} {3}, con saldo inicial', [cajas, cajas == 1 ? tr('caja') : tr('cajas'), bancos, bancos == 1 ? tr('banco') : tr('bancos')])),
              lista(Tipo.departamentos, Iconos.porcentajes,
                  tr('{0}, por porcentaje o partida', [l.departamentos.length])),
            ]),
            Titulo(tr('Cómo se clasifica')),
            Grupo([
              lista(Tipo.conceptos, Iconos.concepto, tr('Qué parte va al campo y cuál se queda')),
              lista(Tipo.categorias, Iconos.categoria, tr('En qué se gasta')),
            ]),
            Titulo(tr('Cálculos')),
            Grupo([
              Renglon(tr('Impuesto bancario'),
                  nota: tr('Cheques y transferencias'),
                  cola: Text(pct(l.tasaImpuesto), style: textos.titleSmall),
                  alTocar: () => abrir(context, const FormCalculos())),
              Renglon(tr('Por remitir de {0}', [l.anio - 1]),
                  nota: tr('Lo que quedó sin enviar al campo'),
                  monto: l.pendienteAnterior,
                  alTocar: () => abrir(context, const FormCalculos())),
            ]),
            Titulo(tr('Año contable')),
            Grupo([
              Renglon(tr('Libro en uso'),
                  icono: Iconos.fecha,
                  nota: tr('Cambiar de año o abrir el siguiente'),
                  cola: Text('${l.anio}', style: textos.titleSmall),
                  alTocar: () => abrir(context, const PantallaAnios())),
            ]),
          ],
        ),
      );
    },
  );
}

class FormCalculos extends StatefulWidget {
  const FormCalculos({super.key});
  @override
  State<FormCalculos> createState() => _FormCalculosState();
}

class _FormCalculosState extends State<FormCalculos> with GuardarUnaVez, AvisaAlSalir {
  final tasa = TextEditingController(text: (almacen.libro.tasaImpuesto * 100).toStringAsFixed(2));
  final pendiente = TextEditingController(text: montoEditable(almacen.libro.pendienteAnterior));

  @override
  List<Object?> get valores => [tasa.text, pendiente.text];

  @override
  void dispose() {
    tasa.dispose();
    pendiente.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final t = double.tryParse(tasa.text.trim().replaceAll(',', '.'));
    if (t == null || !t.isFinite || t < 0 || t > 10) {
      aviso(context, tr('Revise el porcentaje del impuesto'));
      return;
    }
    if (!montoValido(pendiente.text)) {
      aviso(context, avisoMonto);
      return;
    }
    await guardarYCerrar(() {
      almacen.libro
        ..tasaImpuesto = t / 100
        ..pendienteAnterior = leerMonto(pendiente.text) ?? 0;
    });
  }

  @override
  Widget build(BuildContext context) => protegido(Scaffold(
    appBar: AppBar(title: Text(tr('Cálculos'))),
    body: CuerpoFormulario(
      permiso: Permiso.reglas,
      campos: [
        Campo(tr('Impuesto a cheques y transferencias (%)'), tasa, numero: true),
        Campo(tr('Por remitir al campo de {0}', [almacen.libro.anio - 1]), pendiente, numero: true, negativo: true,
            nota: tr('Diezmos y ofrendas que quedaron sin enviar al empezar el año')),
      ],
      pie: SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: _guardar, child: Text(tr('Guardar'))),
      ),
    ),
  ));
}

enum Tipo { cuentas, departamentos, conceptos, categorias }

const _titulos = {
  Tipo.cuentas: 'Cuentas',
  Tipo.departamentos: 'Departamentos',
  Tipo.conceptos: 'Conceptos de ingreso',
  Tipo.categorias: 'Categorías de gasto',
};

class ListaConfig extends StatelessWidget {
  const ListaConfig(this.tipo, {super.key});
  final Tipo tipo;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: almacen,
      builder: (context, _) {
        final l = almacen.libro;
        final List<List<String>> filas = switch (tipo) {
          Tipo.cuentas => [
              for (final c in l.cuentas) [c.id, c.rotulo, tr('{0}, inicial {1}', [c.sinTipo ? tr('Falta elegir el tipo') : trDato(c.tipo), cifra(c.inicial)])]
            ],
          Tipo.departamentos => [
              for (final s in Calculo(l).departamentos(12))
                [
                  s.depto.id,
                  s.depto.rotulo,
                  tr('{0}, inicial {1}', [s.depto.metodo == 'Partida' ? tr('Partida {0}', [rd(s.depto.partida)]) : pct(s.porcentajeEfectivo), cifra(s.depto.inicial)]),
                ]
            ],
          Tipo.conceptos => [
              for (final c in l.conceptos)
                [
                  c.id,
                  c.rotulo,
                  [
                    for (final (n, v) in [(tr('Campo'), c.campo), (tr('Mundial'), c.mundial), (tr('Radio'), c.radio), for (final e in c.otros.entries) (e.key, e.value), (tr('Iglesia'), c.local)])
                      if (v > 0.0000001) '$n ${pct(v)}',
                  ].join(', '),
                ]
            ],
          Tipo.categorias => [
              for (final c in l.categorias) [c.id, c.rotulo, '']
            ],
        };
        return Scaffold(
          appBar: AppBar(title: Text(trDato(_titulos[tipo]))),
          body: tipo == Tipo.conceptos
              ? _ListaConceptos(filas)
              : ListView(
                  padding: margen(context, abajo: 96),
                  children: [Grupo([for (final f in filas) _renglon(context, tipo, f)])],
                ),
          floatingActionButton: !almacen.puede(Permiso.reglas) ? null : FloatingActionButton(
            tooltip: tr('Agregar'),
            onPressed: () => abrir(context, FormConfig(tipo)),
            child: const Icono(Iconos.agregar),
          ),
        );
      },
    );
  }
}

Renglon _renglon(BuildContext context, Tipo tipo, List<String> f, {Widget? cola}) {
  final l = almacen.libro;
  final categoria = tipo == Tipo.categorias ? l.categorias.firstWhere((c) => c.id == f[0]) : null;
  return Renglon(
    f[1],
    icono: categoria == null ? null : dibujoDe(categoria),
    color: trazoDe(context, categoria),
    inicial: tipo == Tipo.conceptos
        ? Muestra(
            tono(context, claveColorConcepto(l.conceptos.firstWhere((c) => c.id == f[0]))),
            lado: 16,
          )
        : null,
    nota: f[2].isEmpty ? null : f[2],
    cola: cola,
    alTocar: () => abrir(context, FormConfig(tipo, id: f[0])),
  );
}

/// Los conceptos fijos del sobre y, debajo, los demás en el orden que elija la tesorería.
class _ListaConceptos extends StatefulWidget {
  const _ListaConceptos(this.filas);
  final List<List<String>> filas;
  @override
  State<_ListaConceptos> createState() => _ListaConceptosState();
}

class _ListaConceptosState extends State<_ListaConceptos> {
  List<String>? _orden; // solo mientras se guarda, para que la fila no vuelva atrás
  int _cambios = 0;

  Future<void> _mover(List<String> ids, int de, int a) async {
    if (de == a) return;
    final orden = [...ids];
    orden.insert(a, orden.removeAt(de));
    final cambio = ++_cambios;
    setState(() => _orden = orden);
    await guardarCambio(context, () {
      final l = almacen.libro;
      final porId = {for (final c in l.conceptos) c.id: c};
      final movidos = [for (final id in orden) ?porId.remove(id)];
      l.conceptos = [...porId.values, ...movidos];
    });
    if (mounted && cambio == _cambios) setState(() => _orden = null);
  }

  @override
  Widget build(BuildContext context) {
    final porId = {for (final f in widget.filas) f[0]: f};
    final ids = (_orden ?? porId.keys)
        .where((id) => porId.containsKey(id) && !conceptosFijos.contains(id))
        .toList();
    const esquina = Radius.circular(14);
    return ReorderableListView.builder(
      padding: margen(context, abajo: 96),
      buildDefaultDragHandles: false,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Titulo(tr('Siempre en el sobre')),
          Grupo([
            for (final id in conceptosFijos)
              if (porId[id] case final f?) _renglon(context, Tipo.conceptos, f),
          ]),
          Titulo(tr('Los demás conceptos')),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              tr('Salen en este orden al agregar otro concepto al sobre. Arrastre las rayas para cambiarlo.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
      itemCount: ids.length,
      onReorderItem: (de, a) => _mover(ids, de, a),
      itemBuilder: (context, i) => Material(
        key: ValueKey(ids[i]),
        color: Theme.of(context).cardTheme.color,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.vertical(
          top: i == 0 ? esquina : Radius.zero,
          bottom: i == ids.length - 1 ? esquina : Radius.zero,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (i > 0) const Divider(height: 1),
            _renglon(
              context,
              Tipo.conceptos,
              porId[ids[i]]!,
              cola: ReorderableDragStartListener(
                index: i,
                child: SizedBox.square(
                  dimension: 44,
                  child: Icono(
                    Iconos.ordenar,
                    tamano: 22,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FormConfig extends StatefulWidget {
  const FormConfig(this.tipo, {super.key, this.id});
  final Tipo tipo;
  final String? id;
  @override
  State<FormConfig> createState() => _FormConfigState();
}

class _FormConfigState extends State<FormConfig> with GuardarUnaVez, AvisaAlSalir {
  @override
  List<Object?> get valores => [
        tipoCuenta, metodo, deptoId, icono, color,
        for (final c in [nombre, inicial, director, porcentaje, partida, campo, mundial, radio, ...otros.values])
          c.text,
        ...otros.keys,
      ];

  final nombre = TextEditingController();
  String _nombreGuardado = '';
  final inicial = TextEditingController(text: '0.00');
  final director = TextEditingController();
  final porcentaje = TextEditingController(text: '0');
  final partida = TextEditingController(text: '0.00');
  final campo = TextEditingController(text: '0');
  final mundial = TextEditingController(text: '0');
  final radio = TextEditingController(text: '0');
  final otros = <String, TextEditingController>{};
  String? _idSugerido; // fondo de Construcción al crearlo
  String tipoCuenta = 'Efectivo';
  String metodo = 'Porcentaje';
  String deptoId = '';
  // Solo se guardan si la persona elige otros que los propuestos.
  late String icono = iconoSugerido(widget.id ?? '');
  late String color = _colorPropuesto;
  String get _colorPropuesto => switch (widget.tipo) {
    Tipo.categorias => colorDeCategoria(widget.id ?? _idNuevo),
    Tipo.conceptos => colorDeConcepto(widget.id ?? _idNuevo),
    _ => '',
  };
  final _idNuevo = nuevoId();

  @override
  void initState() {
    super.initState();
    final l = almacen.libro;
    String p(double v) => (v * 100).toStringAsFixed(2);
    for (final c in l.cuentas) {
      if (widget.tipo == Tipo.cuentas && c.id == widget.id) {
        _nombreGuardado = c.nombre;
        tipoCuenta = c.tipo;
        inicial.text = montoEditable(c.inicial);
      }
    }
    for (final d in l.departamentos) {
      if (widget.tipo == Tipo.departamentos && d.id == widget.id) {
        _nombreGuardado = d.nombre;
        director.text = d.director;
        metodo = d.metodo;
        porcentaje.text = p(d.porcentaje);
        partida.text = montoEditable(d.partida);
        inicial.text = montoEditable(d.inicial);
      }
    }
    for (final c in l.conceptos) {
      if (widget.tipo == Tipo.conceptos && c.id == widget.id) {
        _nombreGuardado = c.nombre;
        campo.text = p(c.campo);
        mundial.text = p(c.mundial);
        radio.text = p(c.radio);
        c.otros.forEach((n, v) => otros[n] = TextEditingController(text: p(v)));
        deptoId = c.deptoId;
        color = claveColorConcepto(c);
      }
    }
    for (final c in l.categorias) {
      if (widget.tipo == Tipo.categorias && c.id == widget.id) {
        _nombreGuardado = c.nombre;
        icono = claveIcono(c);
        color = claveColor(c);
      }
    }
    nombre.text = rotuloDe(widget.id ?? '', _nombreGuardado);
  }

  @override
  void dispose() {
    for (final c in [nombre, inicial, director, porcentaje, partida, campo, mundial, radio, ...otros.values]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Un texto que no es un número se rechaza: leerlo como 0 cambiaría el reparto sin avisar.
  double _fraccion(TextEditingController c) {
    return leerPorcentaje(c.text) ??
        (throw StateError(tr('Porcentaje no válido: {0}', [c.text])));
  }

  /// Lanza StateError con el motivo si los datos no son válidos.
  void _aplicar() {
    final l = almacen.libro;
    final id = widget.id ?? _idSugerido ?? _idNuevo;
    final escrito = nombre.text.trim();
    // Un nombre de fábrica se muestra traducido; si no se cambió, se guarda el original.
    final n = escrito == rotuloDe(widget.id ?? _idSugerido ?? '', _nombreGuardado) ? _nombreGuardado : escrito;
    exigir(n.isNotEmpty, tr('Escriba el nombre'));
    exigir(montoValido(inicial.text) && montoValido(partida.text), avisoMonto);
    exigir((leerMonto(partida.text) ?? 0) >= 0, tr('La partida no puede ser negativa'));
    switch (widget.tipo) {
      case Tipo.cuentas:
        final x = Cuenta(
            id: id, nombre: n, tipo: tipoCuenta, inicial: leerMonto(inicial.text) ?? 0);
        _poner(l.cuentas, x, (c) => c.id == id);
      case Tipo.departamentos:
        final pc = _fraccion(porcentaje);
        var suma = metodo == 'Porcentaje' && id != idGastosGenerales ? pc : 0.0;
        for (final d in l.departamentos) {
          if (d.id != id && d.id != idGastosGenerales && d.metodo == 'Porcentaje') {
            suma += d.porcentaje;
          }
        }
        exigir(pc >= 0 && suma <= 1.000001,
            tr('Los porcentajes sumarían {0}; no pueden pasar de 100%', [pct(suma)]));
        final x = Departamento(
            id: id,
            nombre: n,
            director: director.text.trim(),
            metodo: id == idGastosGenerales ? 'Porcentaje' : metodo,
            porcentaje: id == idGastosGenerales ? 0 : pc,
            partida: leerMonto(partida.text) ?? 0,
            inicial: leerMonto(inicial.text) ?? 0);
        _poner(l.departamentos, x, (d) => d.id == id);
        if (_idSugerido != null) l.enlazarConstruccion();
      case Tipo.conceptos:
        final a = _fraccion(campo), b = _fraccion(mundial), c = _fraccion(radio);
        final x = Concepto(
            id: id, nombre: n, campo: a, mundial: b, radio: c, deptoId: deptoId,
            color: color == _colorPropuesto ? '' : color,
            otros: {for (final e in otros.entries) e.key: _fraccion(e.value)});
        exigir(x.partesValidas && x.externo <= 1.000000001,
            tr('La suma de los porcentajes no puede pasar de 100%'));
        _poner(l.conceptos, x, (k) => k.id == id);
      case Tipo.categorias:
        final x = Categoria(
            id: id,
            nombre: n,
            icono: icono == iconoSugerido(id) ? '' : icono,
            color: color == _colorPropuesto ? '' : color);
        _poner(l.categorias, x, (k) => k.id == id);
    }
  }

  void _poner<T>(List<T> lista, T nuevo, bool Function(T) es) {
    final i = lista.indexWhere(es);
    if (i < 0) {
      lista.add(nuevo);
    } else {
      lista[i] = nuevo;
    }
  }

  bool _enUso(String id) {
    final l = almacen.libro;
    final planes=almacen.datos.programas.where((p)=>!almacen.datos.pausado(p['id']));
    if(planes.any((p)=>switch(widget.tipo){
      Tipo.cuentas=>p['cuenta']==id,
      Tipo.departamentos=>p['depto']==id,
      Tipo.conceptos=>p['clase']=='Ingreso'&&p['concepto']==id,
      Tipo.categorias=>p['clase']=='Egreso'&&p['concepto']==id,
    }))return true;
    return switch (widget.tipo) {
      Tipo.cuentas => l.cuentaEnUso(id),
      Tipo.departamentos => id == idGastosGenerales ||
          l.departamentos.length <= 2 ||
          almacen.datos.registros.any((r)=>r['anio']==l.anio && r['depto']==id) ||
          l.ingresos.any((x) => x.deptoId == id || x.regla?.deptoId == id) ||
          l.egresos.any((x) => x.deptoId == id) ||
          // Al cerrar el fondo de Construcción, pro-templo vuelve a gastos generales.
          l.conceptos.any((x) => x.deptoId == id && !(id == idConstruccion && x.id == idProTemplo)) ||
          l.trasladosDepto.any((x) => x.desdeId == id || x.haciaId == id) ||
          l.departamentos.any((d) => d.id == id && d.inicial != 0),
      Tipo.conceptos =>
        id == idDiezmo || l.conceptos.length <= 1 || l.ingresos.any((x) => x.conceptoId == id),
      Tipo.categorias =>
        id == idRemesa || l.categorias.length <= 2 || l.egresos.any((x) => x.categoriaId == id),
    };
  }

  Future<void> _borrar(String id) async {
    if (_enUso(id)) {
      aviso(context, tr('No se puede eliminar: es obligatorio o tiene registros'));
      return;
    }
    final si = await confirmar(context, tr('Eliminar'), tr('¿Eliminar "{0}"?', [nombre.text]));
    if (!si || !mounted) return;
    final l = almacen.libro;
    await guardarYCerrar(() {
      switch (widget.tipo) {
        case Tipo.cuentas:
          l.cuentas.removeWhere((x) => x.id == id);
        case Tipo.departamentos:
          l.departamentos.removeWhere((x) => x.id == id);
          l.enlazarConstruccion();
        case Tipo.conceptos:
          l.conceptos.removeWhere((x) => x.id == id);
        case Tipo.categorias:
          l.categorias.removeWhere((x) => x.id == id);
      }
    });
  }

  Future<void> _agregarDestino() => intentar(context, () async {
    final v = await pedir(context, tr('Otro destino'), {'Nombre': null}, boton: tr('Agregar'));
    if (v == null || !mounted) return;
    final n = v['Nombre']!.trim();
    final usados = [trDato('Asociación / Misión'), trDato('Misión Mundial'), trDato('Radio Amanecer'), ...otros.keys];
    exigir(!usados.any((x) => normal(x) == normal(n)), tr('Nombre ya registrado'));
    setState(() => otros[n] = TextEditingController(text: '0'));
  });

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    final t = widget.tipo;
    return protegido(Scaffold(
      appBar: AppBar(
        title: Text(trDato(_titulos[t])),
        actions: [
          if (id != null && almacen.puede(Permiso.reglas)) IconButton(tooltip: tr('Eliminar'), icon: const Icono(Iconos.eliminar), onPressed: () => _borrar(id)),
        ],
      ),
      body: CuerpoFormulario(
        permiso: Permiso.reglas,
        pie: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => guardarYCerrar(_aplicar),
            child: Text(tr('Guardar')),
          ),
        ),
        campos: [
          Campo(tr('Nombre'), nombre),
          if (t == Tipo.cuentas) ...[
            if (id == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (_, n) in cuentasSugeridas)
                      if (!almacen.libro.cuentas.any((c) => normal(c.nombre) == normal(n)))
                        OutlinedButton(
                          onPressed: () => setState(() {
                            nombre.text = n;
                            tipoCuenta = 'Cuenta corriente';
                          }),
                          child: Text(n),
                        ),
                  ],
                ),
              ),
            Selector(
                etiqueta: tr('Tipo'),
                valor: tipoCuenta,
                opciones: {
                  if (tipoCuenta == 'Banco') 'Banco': tr('Falta elegir el tipo'),
                  for (final x in tiposCuenta) x: trDato(x),
                },
                alCambiar: (v) => setState(() => tipoCuenta = v)),
            if (tipoCuenta == 'Banco')
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  tr('Sigue funcionando como banco. Elija si es de ahorro, corriente o de inversión.'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            Campo(tr('Saldo inicial al 1 de enero'), inicial, numero: true, negativo: true),
          ],
          if (t == Tipo.departamentos) ...[
            if (id == null && !almacen.libro.departamentos.any((d) => d.id == idConstruccion)) ...[
              OutlinedButton(
                onPressed: () => setState(() {
                  _idSugerido = idConstruccion;
                  _nombreGuardado = 'Construcción';
                  nombre.text = rotuloDe(idConstruccion, _nombreGuardado);
                }),
                child: Text(tr('Abrir un fondo de Construcción')),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 14),
                child: Text(
                  tr('Solo mientras la iglesia construye. Recibe lo de pro-templo'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
            Campo(tr('Director(a)'), director),
            if (id != idGastosGenerales) ...[
              Selector(
                  etiqueta: tr('Método'),
                  valor: metodo,
                  opciones: {'Porcentaje': tr('Porcentaje'), 'Partida': tr('Partida fija anual')},
                  alCambiar: (v) => setState(() => metodo = v)),
              if (metodo == 'Porcentaje')
                Campo(tr('Porcentaje (%)'), porcentaje, numero: true)
              else
                Campo(tr('Partida anual'), partida, numero: true),
            ] else
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(tr('Gastos generales recibe el porcentaje que sobra.')),
              ),
            Campo(tr('Saldo inicial'), inicial, numero: true, negativo: true),
          ],
          if (t == Tipo.conceptos) ...[
            Campo(tr('% Asociación / Misión'), campo, numero: true),
            Campo(tr('% Misión Mundial'), mundial, numero: true),
            Campo(tr('% Radio Amanecer'), radio, numero: true),
            for (final e in otros.entries)
              Row(
                key: ValueKey(e.key),
                children: [
                  Expanded(child: Campo('% ${e.key}', e.value, numero: true)),
                  IconButton(
                    tooltip: tr('Quitar'),
                    icon: const Icono(Iconos.quitar),
                    onPressed: () => setState(() => otros.remove(e.key)),
                  ),
                ],
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _agregarDestino,
                icon: const Icono(Iconos.agregar, tamano: 20),
                label: Text(tr('Agregar otro destino')),
              ),
            ),
            const SizedBox(height: 14),
            Selector(
                etiqueta: tr('Departamento por defecto'),
                valor: deptoId,
                opciones: {'': tr('Distribuir por porcentaje'), ...opcionesDeptos(almacen.libro)},
                alCambiar: (v) => setState(() => deptoId = v)),
          ],
          if (t == Tipo.categorias)
            SelectorIcono(icono, color, (v) => setState(() => icono = v)),
          if (t == Tipo.categorias || t == Tipo.conceptos)
            SelectorColor(color, (v) => setState(() => color = v)),
          if (t == Tipo.departamentos)
            Text(tr('Los cambios de porcentaje recalculan todo el año activo.')),
          if (t == Tipo.conceptos)
            Text(
                tr('Se aplican a los ingresos nuevos. Los ya registrados conservan su distribución.')),
        ],
      ),
    ));
  }
}

class PantallaAnios extends StatelessWidget {
  const PantallaAnios({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: almacen,
      builder: (context, _) {
        final d = almacen.datos;
        final anios = d.libros.keys.toList()..sort();
        final ultimo = anios.last;
        final anterior = d.libros[d.activo - 1];
        return Scaffold(
          appBar: AppBar(title: Text(tr('Años'))),
          body: ListView(
            padding: margen(context),
            children: [
              Grupo([
                for (final a in anios)
                  Renglon(tr('Año {0}', [a]),
                      nota: a == d.activo ? tr('En uso') : null,
                      cola: a == d.activo ? const Icono(Iconos.listo) : const SizedBox.shrink(),
                      alTocar: () => guardarCambio(context, () => d.activo = a)),
              ]),
              if (almacen.puede(Permiso.reglas)) const SizedBox(height: 12),
              if (almacen.puede(Permiso.reglas)) FilledButton(
                onPressed: () async {
                  final si = await confirmar(context, tr('Abrir {0}', [ultimo + 1]),
                      tr('Se crea el año {0} con los saldos de cierre de {1}.', [ultimo + 1, ultimo]),
                      boton: tr('Crear'));
                  if (!si || !context.mounted) return;
                  await guardarCambio(context, () {
                    final nuevo = Calculo(d.libros[ultimo]!).libroSiguiente();
                    d.libros[nuevo.anio] = nuevo;
                    d.activo = nuevo.anio;
                    almacen.mes = 1;
                  });
                },
                child: Text(tr('Abrir el año {0}', [ultimo + 1])),
              ),
              if (anterior != null && almacen.puede(Permiso.reglas)) const SizedBox(height: 8),
              if (anterior != null && almacen.puede(Permiso.reglas))
                OutlinedButton(
                  onPressed: () async {
                    final actual = d.libro;
                    final propuesta = Libro.fromJson(actual.toJson());
                    Calculo(anterior).trasladarSaldos(propuesta);
                    try {
                      propuesta.validarReferencias();
                    } on FormatException catch (e) {
                      aviso(context, e.message);
                      return;
                    }
                    final cambios = <String>[];
                    void comparar(String nombre, int antes, int despues) {
                      if (antes != despues) cambios.add('$nombre: ${rd(antes)} → ${rd(despues)}');
                    }
                    comparar(tr('Remesa pendiente'),actual.pendienteAnterior,propuesta.pendienteAnterior);
                    for (final (i,c) in actual.cuentas.indexed) {
                      comparar(tr('Cuenta {0}', [c.rotulo]), c.inicial, propuesta.cuentas[i].inicial);
                    }
                    for (final (i,f) in actual.departamentos.indexed) {
                      comparar(tr('Departamento {0}', [f.rotulo]), f.inicial, propuesta.departamentos[i].inicial);
                    }
                    String detalle(Transito t) => '${t.cuentaId}, ${t.descripcion}, ${rd(t.monto)}, ${fechaCorta(t.fecha)}, ${t.fechaBanco == null ? tr('pendiente') : fechaCorta(t.fechaBanco!)}';
                    final antes = {for(final t in actual.transito)t.id:detalle(t)};
                    final despues = {for(final t in propuesta.transito)t.id:detalle(t)};
                    for (final id in {...antes.keys,...despues.keys}) {
                      if(antes[id]!=despues[id]) cambios.add(tr('Tránsito {0}: {1} → {2}', [id, antes[id] ?? "—", despues[id] ?? "—"]));
                    }
                    if (cambios.isEmpty) {
                      aviso(context,tr('Los saldos ya están actualizados'));
                      return;
                    }
                    final si = await confirmar(context,tr('Actualizar saldos de {0}', [actual.anio]),cambios.join('\n\n'),boton:tr('Actualizar'));
                    if (si && context.mounted) await guardarCambio(context, () => d.libros[actual.anio] = propuesta);
                  },
                  child: Text(tr('Actualizar saldos iniciales desde {0}', [anterior.anio])),
                ),
            ],
          ),
        );
      },
    );
  }
}
