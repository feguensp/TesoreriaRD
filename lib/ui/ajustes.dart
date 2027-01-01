import 'package:flutter/material.dart';

import '../almacen.dart';
import '../agenda.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../modelos.dart';
import 'comunes.dart';
import 'configuracion.dart';
import 'agenda.dart';
import 'aportantes.dart';
import 'conciliacion.dart';
import 'conteo.dart';
import 'movimientos.dart';
import 'gestion_local.dart';
import 'respaldo.dart';
import 'iconos.dart';

class PantallaAjustes extends StatelessWidget {
  const PantallaAjustes({super.key});

  @override
  Widget build(BuildContext context) {
    Widget opcion(Dibujo i, String t, Widget Function() p, [String? nota]) => ListTile(
        leading: Icono(i), title: Text(t), subtitle: nota == null ? null : Text(nota), onTap: () => abrir(context, p()));
    Widget seccion(Seccion s) => opcion(s.icono, s.titulo, () => GestionLocal(s));
    Widget grupo(String titulo) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Semantics(
            header: true,
            child: Text(titulo,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(color: Theme.of(context).colorScheme.primary)),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Más'),actions:[if(almacen.conPerfiles)IconButton(tooltip:'Cerrar sesión',icon:const Icono(Iconos.salir),onPressed:almacen.salir)]),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          grupo('Operación'),
          opcion(Iconos.agenda, 'Agenda', () => const PantallaAgenda()),
          opcion(Iconos.conteo, 'Conteo del sábado', () => const PantallaConteos()),
          seccion(Seccion.lotes),
          seccion(Seccion.remesas),
          seccion(Seccion.solicitudes),
          opcion(Iconos.directorio, 'Directorio de aportantes', () => const PantallaAportantes()),
          seccion(Seccion.aportes),
          const Divider(),
          grupo('Control'),
          opcion(Iconos.banco, 'Conciliación bancaria', () => const PantallaConciliacion()),
          seccion(Seccion.cotejo),
          seccion(Seccion.presupuesto),
          seccion(Seccion.cierres),
          seccion(Seccion.historial),
          opcion(Iconos.respaldo, 'Respaldo y restauración', () => const PantallaRespaldo()),
          const Divider(),
          grupo('Configuración'),
          opcion(Iconos.ajustes, 'Ajustes', () => const PantallaConfiguracion(),
              'Apariencia, huella o PIN y notificaciones'),
          opcion(Iconos.iglesia, 'Datos de la iglesia e impuesto', () => const FormIglesia()),
          opcion(Iconos.cuentas, 'Cuentas y saldos iniciales', () => const ListaConfig(Tipo.cuentas)),
          opcion(Iconos.porcentajes, 'Departamentos y porcentajes',
              () => const ListaConfig(Tipo.departamentos)),
          opcion(Iconos.concepto, 'Conceptos de ingreso', () => const ListaConfig(Tipo.conceptos)),
          opcion(Iconos.categoria, 'Categorías de egreso', () => const ListaConfig(Tipo.categorias)),
          opcion(Iconos.fecha, 'Años', () => const PantallaAnios()),
          seccion(Seccion.perfiles),
        ],
      ),
    );
  }
}

class FormIglesia extends StatefulWidget {
  const FormIglesia({super.key});
  @override
  State<FormIglesia> createState() => _FormIglesiaState();
}

class _FormIglesiaState extends State<FormIglesia> with GuardarUnaVez, AvisaAlSalir {
  @override
  List<Object?> get valores =>
      [for (final c in [iglesia, distrito, asociacion, tesorero, tasa, pendiente]) c.text];

  final iglesia = TextEditingController(text: almacen.datos.iglesia);
  final distrito = TextEditingController(text: almacen.datos.distrito);
  final asociacion = TextEditingController(text: almacen.datos.asociacion);
  final tesorero = TextEditingController(text: almacen.datos.tesorero);
  final tasa = TextEditingController(text: (almacen.libro.tasaImpuesto * 100).toStringAsFixed(2));
  final pendiente = TextEditingController(text: montoEditable(almacen.libro.pendienteAnterior));

  @override
  void dispose() {
    for (final c in [iglesia, distrito, asociacion, tesorero, tasa, pendiente]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return protegido(Scaffold(
      appBar: AppBar(title: const Text('Datos de la iglesia')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Campo('Iglesia', iglesia),
          Campo('Distrito', distrito),
          Campo('Asociación / Misión', asociacion),
          Campo('Tesorero(a)', tesorero),
          Campo('Impuesto a cheques y transferencias (%)', tasa, numero: true),
          Campo('Diezmos y ofrendas por remitir del año anterior', pendiente, numero: true),
          FilledButton(
            onPressed: () async {
              final t = double.tryParse(tasa.text.trim().replaceAll(',', '.'));
              if (t == null || !t.isFinite || t < 0 || t > 10) {
                aviso(context, 'Revise el porcentaje del impuesto');
                return;
              }
              if (!montoValido(pendiente.text)) {
                aviso(context, avisoMonto);
                return;
              }
              await guardarYCerrar(() {
                final d = almacen.datos;
                d.iglesia = iglesia.text.trim();
                d.distrito = distrito.text.trim();
                d.asociacion = asociacion.text.trim();
                d.tesorero = tesorero.text.trim();
                d.libro.tasaImpuesto = t / 100;
                d.libro.pendienteAnterior = leerMonto(pendiente.text) ?? 0;
              });
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    ));
  }
}

enum Tipo { cuentas, departamentos, conceptos, categorias }

const _titulos = {
  Tipo.cuentas: 'Cuentas',
  Tipo.departamentos: 'Departamentos',
  Tipo.conceptos: 'Conceptos de ingreso',
  Tipo.categorias: 'Categorías de egreso',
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
              for (final c in l.cuentas) [c.id, c.nombre, '${c.tipo}  Inicial ${rd(c.inicial)}']
            ],
          Tipo.departamentos => [
              for (final s in Calculo(l).departamentos(12))
                [
                  s.depto.id,
                  s.depto.nombre,
                  '${s.depto.metodo == 'Partida' ? 'Partida ${rd(s.depto.partida)}' : pct(s.porcentajeEfectivo)}  Inicial ${rd(s.depto.inicial)}',
                ]
            ],
          Tipo.conceptos => [
              for (final c in l.conceptos)
                [
                  c.id,
                  c.nombre,
                  'Asoc. ${pct(c.campo)}  Mundial ${pct(c.mundial)}  Radio ${pct(c.radio)}  Local ${pct(c.local)}',
                ]
            ],
          Tipo.categorias => [
              for (final c in l.categorias) [c.id, c.nombre, '']
            ],
        };
        return Scaffold(
          appBar: AppBar(title: Text(_titulos[tipo]!)),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 80),
            children: [
              for (final f in filas)
                ListTile(
                  title: Text(f[1]),
                  subtitle: f[2].isEmpty ? null : Text(f[2]),
                  onTap: () => abrir(context, FormConfig(tipo, id: f[0])),
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => abrir(context, FormConfig(tipo)),
            child: const Icono(Iconos.agregar),
          ),
        );
      },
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
        tipoCuenta, metodo, deptoId,
        for (final c in [nombre, inicial, director, porcentaje, partida, campo, mundial, radio])
          c.text,
      ];

  final nombre = TextEditingController();
  final inicial = TextEditingController(text: '0.00');
  final director = TextEditingController();
  final porcentaje = TextEditingController(text: '0');
  final partida = TextEditingController(text: '0.00');
  final campo = TextEditingController(text: '0');
  final mundial = TextEditingController(text: '0');
  final radio = TextEditingController(text: '0');
  String tipoCuenta = 'Efectivo';
  String metodo = 'Porcentaje';
  String deptoId = '';

  @override
  void initState() {
    super.initState();
    final l = almacen.libro;
    String p(double v) => (v * 100).toStringAsFixed(2);
    for (final c in l.cuentas) {
      if (widget.tipo == Tipo.cuentas && c.id == widget.id) {
        nombre.text = c.nombre;
        tipoCuenta = c.tipo;
        inicial.text = montoEditable(c.inicial);
      }
    }
    for (final d in l.departamentos) {
      if (widget.tipo == Tipo.departamentos && d.id == widget.id) {
        nombre.text = d.nombre;
        director.text = d.director;
        metodo = d.metodo;
        porcentaje.text = p(d.porcentaje);
        partida.text = montoEditable(d.partida);
        inicial.text = montoEditable(d.inicial);
      }
    }
    for (final c in l.conceptos) {
      if (widget.tipo == Tipo.conceptos && c.id == widget.id) {
        nombre.text = c.nombre;
        campo.text = p(c.campo);
        mundial.text = p(c.mundial);
        radio.text = p(c.radio);
        deptoId = c.deptoId;
      }
    }
    for (final c in l.categorias) {
      if (widget.tipo == Tipo.categorias && c.id == widget.id) nombre.text = c.nombre;
    }
  }

  @override
  void dispose() {
    for (final c in [nombre, inicial, director, porcentaje, partida, campo, mundial, radio]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Un texto que no es un número se rechaza: leerlo como 0 cambiaría el reparto sin avisar.
  double _fraccion(TextEditingController c) {
    final texto = c.text.trim().replaceAll(',', '.').replaceAll('%', '').trim();
    final valor = texto.isEmpty ? 0.0 : double.tryParse(texto);
    if (valor == null || !valor.isFinite) throw StateError('Porcentaje no válido: ${c.text}');
    return valor / 100;
  }

  /// Lanza StateError con el motivo si los datos no son válidos.
  void _aplicar() {
    final l = almacen.libro;
    final id = widget.id ?? nuevoId();
    final n = nombre.text.trim();
    exigir(n.isNotEmpty, 'Escriba el nombre');
    exigir(montoValido(inicial.text) && montoValido(partida.text), avisoMonto);
    exigir((leerMonto(partida.text) ?? 0) >= 0, 'La partida no puede ser negativa');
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
            'Los porcentajes sumarían ${pct(suma)}; no pueden pasar de 100%');
        final x = Departamento(
            id: id,
            nombre: n,
            director: director.text.trim(),
            metodo: id == idGastosGenerales ? 'Porcentaje' : metodo,
            porcentaje: id == idGastosGenerales ? 0 : pc,
            partida: leerMonto(partida.text) ?? 0,
            inicial: leerMonto(inicial.text) ?? 0);
        _poner(l.departamentos, x, (d) => d.id == id);
      case Tipo.conceptos:
        final a = _fraccion(campo), b = _fraccion(mundial), c = _fraccion(radio);
        exigir(a >= 0 && b >= 0 && c >= 0 && a + b + c <= 1.000000001,
            'La suma de los porcentajes no puede pasar de 100%');
        final x = Concepto(
            id: id, nombre: n, campo: a, mundial: b, radio: c, deptoId: deptoId);
        _poner(l.conceptos, x, (k) => k.id == id);
      case Tipo.categorias:
        _poner(l.categorias, Categoria(id: id, nombre: n), (k) => k.id == id);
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
          l.conceptos.any((x) => x.deptoId == id) ||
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
      aviso(context, 'No se puede eliminar: es obligatorio o tiene registros');
      return;
    }
    final si = await confirmar(context, 'Eliminar', '¿Eliminar "${nombre.text}"?');
    if (!si || !mounted) return;
    final l = almacen.libro;
    await guardarYCerrar(() {
      switch (widget.tipo) {
        case Tipo.cuentas:
          l.cuentas.removeWhere((x) => x.id == id);
        case Tipo.departamentos:
          l.departamentos.removeWhere((x) => x.id == id);
        case Tipo.conceptos:
          l.conceptos.removeWhere((x) => x.id == id);
        case Tipo.categorias:
          l.categorias.removeWhere((x) => x.id == id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    final t = widget.tipo;
    return protegido(Scaffold(
      appBar: AppBar(
        title: Text(_titulos[t]!),
        actions: [
          if (id != null) IconButton(tooltip: 'Eliminar', icon: const Icono(Iconos.eliminar), onPressed: () => _borrar(id)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Campo('Nombre', nombre),
          if (t == Tipo.cuentas) ...[
            Selector(
                etiqueta: 'Tipo',
                valor: tipoCuenta,
                opciones: const {'Efectivo': 'Efectivo', 'Banco': 'Banco'},
                alCambiar: (v) => setState(() => tipoCuenta = v)),
            Campo('Saldo inicial al 1 de enero', inicial, numero: true),
          ],
          if (t == Tipo.departamentos) ...[
            Campo('Director(a)', director),
            if (id != idGastosGenerales) ...[
              Selector(
                  etiqueta: 'Método',
                  valor: metodo,
                  opciones: const {'Porcentaje': 'Porcentaje', 'Partida': 'Partida fija anual'},
                  alCambiar: (v) => setState(() => metodo = v)),
              if (metodo == 'Porcentaje')
                Campo('Porcentaje (%)', porcentaje, numero: true)
              else
                Campo('Partida anual', partida, numero: true),
            ] else
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('Gastos generales recibe el porcentaje que sobra.'),
              ),
            Campo('Saldo inicial', inicial, numero: true),
          ],
          if (t == Tipo.conceptos) ...[
            Campo('% Asociación / Misión', campo, numero: true),
            Campo('% Misión Mundial', mundial, numero: true),
            Campo('% Radio Amanecer', radio, numero: true),
            Selector(
                etiqueta: 'Departamento por defecto',
                valor: deptoId,
                opciones: {'': 'Distribuir por porcentaje', ...opcionesDeptos(almacen.libro)},
                alCambiar: (v) => setState(() => deptoId = v)),
          ],
          if (t == Tipo.departamentos)
            const Text('Los cambios de porcentaje recalculan todo el año activo.'),
          if (t == Tipo.conceptos)
            const Text(
                'Se aplican a los ingresos nuevos. Los ya registrados conservan su distribución.'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => guardarYCerrar(_aplicar),
            child: const Text('Guardar'),
          ),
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
          appBar: AppBar(title: const Text('Años')),
          body: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final a in anios)
                ListTile(
                  title: Text('Año $a'),
                  trailing: a == d.activo ? const Icono(Iconos.listo) : null,
                  onTap: () => guardarCambio(context, () => d.activo = a),
                ),
              FilledButton(
                onPressed: () async {
                  final si = await confirmar(context, 'Abrir ${ultimo + 1}',
                      'Se crea el año ${ultimo + 1} con los saldos de cierre de $ultimo.',
                      boton: 'Crear');
                  if (!si || !context.mounted) return;
                  await guardarCambio(context, () {
                    final nuevo = Calculo(d.libros[ultimo]!).libroSiguiente();
                    d.libros[nuevo.anio] = nuevo;
                    d.activo = nuevo.anio;
                    almacen.mes = 1;
                  });
                },
                child: Text('Abrir el año ${ultimo + 1}'),
              ),
              if (anterior != null)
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
                    comparar('Remesa pendiente',actual.pendienteAnterior,propuesta.pendienteAnterior);
                    for (final (i,c) in actual.cuentas.indexed) {
                      comparar('Cuenta · ${c.nombre}', c.inicial, propuesta.cuentas[i].inicial);
                    }
                    for (final (i,f) in actual.departamentos.indexed) {
                      comparar('Departamento · ${f.nombre}', f.inicial, propuesta.departamentos[i].inicial);
                    }
                    String detalle(Transito t) => '${t.cuentaId} · ${t.descripcion} · ${rd(t.monto)} · ${fechaCorta(t.fecha)} · ${t.fechaBanco == null ? "pendiente" : fechaCorta(t.fechaBanco!)}';
                    final antes = {for(final t in actual.transito)t.id:detalle(t)};
                    final despues = {for(final t in propuesta.transito)t.id:detalle(t)};
                    for (final id in {...antes.keys,...despues.keys}) {
                      if(antes[id]!=despues[id]) cambios.add('Tránsito $id: ${antes[id] ?? "—"} → ${despues[id] ?? "—"}');
                    }
                    if (cambios.isEmpty) {
                      aviso(context,'Los saldos ya están actualizados');
                      return;
                    }
                    final si = await confirmar(context,'Actualizar saldos de ${actual.anio}',cambios.join('\n\n'),boton:'Actualizar');
                    if (si && context.mounted) await guardarCambio(context, () => d.libros[actual.anio] = propuesta);
                  },
                  child: Text('Actualizar saldos iniciales desde ${anterior.anio}'),
                ),
            ],
          ),
        );
      },
    );
  }
}
