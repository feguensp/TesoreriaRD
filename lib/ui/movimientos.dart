import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../idioma.dart';
import '../modelos.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'formularios.dart';
import 'iconos.dart';
import 'marcas.dart';

enum _Clase { entro, salio, traslado }

class _Fila {
  _Fila(
    this.clase,
    this.fecha,
    this.titulo,
    this.nota,
    this.monto,
    this.editar, {
    this.buscar = '',
    this.deptos = const {},
    this.tipo = '',
    this.categoria,
  });
  final _Clase clase;
  final DateTime fecha;
  final String titulo;
  final String nota;
  final int monto;
  final Widget Function() editar;
  final String buscar; // otros datos por los que se puede encontrar
  final Set<String> deptos;
  final String tipo; // categoría del gasto
  final Categoria? categoria;
}

class VistaMovimientos extends StatefulWidget {
  const VistaMovimientos({super.key});
  @override
  State<VistaMovimientos> createState() => _VistaMovimientosState();
}

class _VistaMovimientosState extends State<VistaMovimientos> {
  _Clase? clase;
  bool todoElAnio = false;
  String texto = '';
  String depto = '';
  String concepto = '';
  String categoria = '';

  // Solo se ofrecen los filtros con efecto en lo que se está viendo.
  bool get _porDepto => clase != _Clase.traslado;
  bool get _porConcepto => clase == _Clase.entro;
  bool get _porCategoria => clase == _Clase.salio;

  Widget _panel(VoidCallback refrescar) {
    final l = almacen.libro;
    Widget filtro(
      String etiqueta,
      String valor,
      Map<String, String> opciones,
      ValueChanged<String> cambiar,
    ) => Selector(
      etiqueta: etiqueta,
      valor: valor,
      opciones: {'': tr('Todos'), ...opciones},
      alCambiar: (v) {
        setState(() => cambiar(v));
        refrescar();
      },
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('Filtrar'), style: Theme.of(context).textTheme.headlineSmall),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Todo el año {0}', [l.anio])),
              value: todoElAnio,
              onChanged: (v) {
                setState(() => todoElAnio = v);
                refrescar();
              },
            ),
            const SizedBox(height: 8),
            if (_porDepto) filtro(tr('Departamento'), depto, opcionesDeptos(l), (v) => depto = v),
            if (_porConcepto)
              filtro(tr('Concepto'), concepto, opcionesConceptos(l), (v) => concepto = v),
            if (_porCategoria)
              filtro(tr('Categoría'), categoria, opcionesCategorias(l), (v) => categoria = v),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr('Ver movimientos')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _filtrar() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) =>
        StatefulBuilder(builder: (_, refrescar) => _panel(() => refrescar(() {}))),
  );

  /// Filtros activos, cada uno con la acción que lo quita.
  List<(String, VoidCallback)> get _activos {
    final l = almacen.libro;
    return [
      if (todoElAnio) (tr('Todo el año'), () => todoElAnio = false),
      if (_porDepto && depto.isNotEmpty) (l.nombreDepto(depto), () => depto = ''),
      if (_porConcepto && concepto.isNotEmpty) (l.nombreConcepto(concepto), () => concepto = ''),
      if (_porCategoria && categoria.isNotEmpty)
        (l.nombreCategoria(categoria), () => categoria = ''),
    ];
  }

  List<_Fila> _filas(Libro l, Calculo calc) {
    bool visible(DateTime f) => f.year == l.anio && (todoElAnio || f.month == almacen.mes);
    // Los conceptos de un mismo sobre van en una sola fila.
    final sobres = <String, List<Ingreso>>{};
    for (final i in l.ingresos) {
      if (!visible(i.fecha)) continue;
      if (_porConcepto && concepto.isNotEmpty && i.conceptoId != concepto) continue;
      if (_porDepto && depto.isNotEmpty && calc.deptoDeIngreso(i) != depto) continue;
      (sobres[i.sobreId.isEmpty ? i.id : i.sobreId] ??= []).add(i);
    }
    final categorias = {for (final c in l.categorias) c.id: c};
    String unidos(Iterable<String> partes) =>
        partes.where((p) => p.trim().isNotEmpty).join(', ');
    return [
      for (final s in sobres.values)
        _Fila(
          _Clase.entro,
          s.first.fecha,
          s.first.aportante.isEmpty ? tr('Anónimo') : s.first.aportante,
          '${s.first.recibo.isEmpty ? tr('Sin recibo') : tr('Sobre {0}', [numeroSobre(s.first.recibo)])}: '
              '${enumerar(s.map((i) => l.nombreConcepto(i.conceptoId).toLowerCase()).toSet())}',
          s.fold(0, (a, i) => a + i.monto),
          () => FormIngreso(original: s.first),
          buscar: '${s.first.recibo} ${s.first.personaId} ${l.nombreCuenta(s.first.cuentaId)} ${trDato(s.first.metodo)} ${s.first.nota}',
        ),
      for (final e in l.egresos)
        if (visible(e.fecha))
          _Fila(
            _Clase.salio,
            e.fecha,
            e.beneficiario.isEmpty ? l.nombreCategoria(e.categoriaId) : e.beneficiario,
            unidos([
              calc.esRemesa(e) ? tr('Remesa al campo') : l.nombreDepto(calc.deptoDeEgreso(e)),
              if (e.descripcion.isNotEmpty) e.descripcion,
              if (calc.impuesto(e) > 0) tr('con impuesto'),
            ]),
            -calc.total(e),
            () => FormEgreso(original: e),
            buscar:
                '${l.nombreCategoria(e.categoriaId)} ${l.nombreCuenta(e.cuentaId)} ${e.comprobante} ${e.ncf}',
            deptos: {if (!calc.esRemesa(e)) calc.deptoDeEgreso(e)},
            tipo: e.categoriaId,
            categoria: categorias[e.categoriaId],
          ),
      for (final t in l.trasladosDepto)
        if (visible(t.fecha))
          _Fila(
            _Clase.traslado,
            t.fecha,
            tr('De {0} a {1}', [l.nombreDepto(t.desdeId), l.nombreDepto(t.haciaId)]),
            unidos([t.motivo, if (t.voto.isNotEmpty) tr('voto {0}', [t.voto])]),
            t.monto,
            () => FormTrasladoDepto(original: t),
            deptos: {t.desdeId, t.haciaId},
          ),
      for (final t in l.trasladosCuenta)
        if (visible(t.fecha))
          _Fila(
            _Clase.traslado,
            t.fecha,
            tr('De {0} a {1}', [l.nombreCuenta(t.desdeId), l.nombreCuenta(t.haciaId)]),
            unidos([t.referencia, t.descripcion]),
            t.monto,
            () => FormTrasladoCuenta(original: t),
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = almacen.libro;
    final textos = Theme.of(context).textTheme;
    final busqueda = texto.trim().toLowerCase();
    final visibles = [
      for (final f in _filas(l, Calculo(l)))
        if ((clase == null || f.clase == clase) &&
            (!_porDepto || depto.isEmpty || f.clase == _Clase.entro || f.deptos.contains(depto)) &&
            (!_porCategoria || categoria.isEmpty || f.tipo == categoria) &&
            (busqueda.isEmpty ||
                '${f.titulo} ${f.nota} ${f.buscar}'.toLowerCase().contains(busqueda)))
          f,
    ]..sort((a, b) => b.fecha.compareTo(a.fecha));
    final dias = <List<_Fila>>[];
    for (final f in visibles) {
      if (dias.isEmpty || dias.last.first.fecha != f.fecha) dias.add([]);
      dias.last.add(f);
    }
    int suma(List<_Fila> filas) =>
        filas.fold(0, (a, f) => a + (f.clase == _Clase.traslado && clase == null ? 0 : f.monto));

    final activos = _activos;
    final filtrado = busqueda.isNotEmpty || activos.isNotEmpty;
    final conNombre = {
      null: tr('Todos'),
      _Clase.entro: tr('Entró'),
      _Clase.salio: tr('Salió'),
      _Clase.traslado: tr('Traslados'),
    };

    return ListView.builder(
      padding: margen(context, arriba: 0),
      itemCount: dias.length + 1,
      itemBuilder: (context, n) {
        if (n > 0) {
          final filas = dias[n - 1];
          final total = suma(filas);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                child: Row(
                  children: [
                    Expanded(child: Text(fechaLarga(filas.first.fecha), style: textos.titleSmall)),
                    if (total != 0)
                      Cifra(total, tamano: 14.5, color: Marca.de(context).suave),
                  ],
                ),
              ),
              Grupo([
                for (final f in filas)
                  Renglon(
                    f.titulo,
                    icono: switch (f.clase) {
                      _Clase.entro => Iconos.ingreso,
                      _Clase.salio => dibujoDe(f.categoria),
                      _Clase.traslado => Iconos.movimientos,
                    },
                    color: trazoDe(context, f.categoria),
                    nota: f.nota,
                    monto: f.monto,
                    alTocar: () => abrir(context, f.editar()),
                  ),
              ]),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(contextMenuBuilder: menuDeTexto, magnifierConfiguration: lupa(context), 
                    decoration: InputDecoration(
                      prefixIcon: const Icono(Iconos.buscar, tamano: 20),
                      hintText: tr('Nombre, recibo o concepto'),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (v) => setState(() => texto = v),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: tr('Filtrar'),
                  style: IconButton.styleFrom(
                    backgroundColor: Theme.of(context).cardTheme.color,
                    fixedSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _filtrar,
                  icon: const Icono(Iconos.filtrar, tamano: 20),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final e in conNombre.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(e.value),
                        selected: clase == e.key,
                        onSelected: (_) => setState(() => clase = e.key),
                      ),
                    ),
                ],
              ),
            ),
            if (activos.isNotEmpty)
              Wrap(
                spacing: 8,
                children: [
                  for (final (nombre, quitar) in activos)
                    InputChip(
                      deleteIcon: const Icono(Iconos.quitar, tamano: 18),
                      label: Text(nombre),
                      deleteButtonTooltipMessage: tr('Quitar filtro'),
                      onDeleted: () => setState(quitar),
                    ),
                ],
              ),
            if (filtrado)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: Text(
                  '${visibles.length} ${visibles.length == 1 ? tr('movimiento') : tr('movimientos')}, '
                  '${rd(suma(visibles))}',
                  style: textos.titleSmall,
                ),
              ),
            if (visibles.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 24, 4, 0),
                child: Text(
                  busqueda.isNotEmpty || activos.any((f) => f.$1 != tr('Todo el año'))
                      ? tr('Nada coincide con la búsqueda o los filtros.')
                      : tr('Sin movimientos en {0}. '
                            'Toque + para anotar uno.', [todoElAnio ? l.anio : periodo(almacen.mes, l.anio)]),
                ),
              ),
          ],
        );
      },
    );
  }
}
