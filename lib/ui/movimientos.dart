import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import 'comunes.dart';
import 'formularios.dart';
import 'iconos.dart';

void abrir(BuildContext context, Widget pantalla) {
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => pantalla));
}

class _Fila {
  _Fila(this.fecha, this.titulo, this.detalle, this.monto, this.deptoId, this.tipoId, this.editar);
  final DateTime fecha;
  final String titulo;
  final String detalle;
  final int monto;
  final String deptoId;
  final String tipoId; // concepto o categoría
  final Widget Function() editar;
}

class PantallaMovimientos extends StatefulWidget {
  const PantallaMovimientos({super.key});
  @override
  State<PantallaMovimientos> createState() => _PantallaMovimientosState();
}

class _PantallaMovimientosState extends State<PantallaMovimientos> {
  bool todoElAnio = false;
  String texto = '';
  String depto = '';
  String concepto = '';
  String categoria = '';

  /// Filtros con efecto en la pestaña. Así no se ofrece uno que no hace nada.
  Widget _panel(int pestana, VoidCallback refrescar) {
    final l = almacen.libro;
    Widget filtro(String etiqueta, String valor, Map<String, String> opciones,
            ValueChanged<String> cambiar) =>
        Selector(
          etiqueta: etiqueta,
          valor: valor,
          opciones: {'': 'Todos', ...opciones},
          alCambiar: (v) {
            setState(() => cambiar(v));
            refrescar();
          },
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Filtrar registros', style: Theme.of(context).textTheme.titleMedium),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Todo el año ${l.anio}'),
              value: todoElAnio,
              onChanged: (v) {
                setState(() => todoElAnio = v);
                refrescar();
              },
            ),
            const SizedBox(height: 8),
            if (pestana < 2)
              filtro('Departamento', depto, opcionesDeptos(l), (v) => depto = v),
            if (pestana == 0)
              filtro('Concepto', concepto, opcionesConceptos(l), (v) => concepto = v),
            if (pestana == 1)
              filtro('Categoría', categoria, opcionesCategorias(l), (v) => categoria = v),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Ver registros')),
          ],
        ),
      ),
    );
  }

  Future<void> _filtrar(int pestana) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => StatefulBuilder(
          builder: (_, refrescar) => _panel(pestana, () => refrescar(() {})),
        ),
      );

  /// Filtros activos de la pestaña, cada uno con la acción que lo quita.
  List<(String, VoidCallback)> _activos(int pestana) {
    final l = almacen.libro;
    return [
      if (todoElAnio) ('Todo el año', () => todoElAnio = false),
      if (pestana < 2 && depto.isNotEmpty) (l.nombreDepto(depto), () => depto = ''),
      if (pestana == 0 && concepto.isNotEmpty) (l.nombreConcepto(concepto), () => concepto = ''),
      if (pestana == 1 && categoria.isNotEmpty)
        (l.nombreCategoria(categoria), () => categoria = ''),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = almacen.libro;
    final calc = Calculo(l);

    final ingresos = [
      for (final i in l.ingresos)
        _Fila(
          i.fecha,
          '${l.nombreConcepto(i.conceptoId)}${i.aportante.isEmpty ? '' : ' - ${i.aportante}'}',
          'Recibo ${i.recibo}  ${l.nombreCuenta(i.cuentaId)}',
          i.monto,
          calc.deptoDeIngreso(i),
          i.conceptoId,
          () => FormIngreso(original: i),
        ),
    ];
    final egresos = [
      for (final e in l.egresos)
        _Fila(
          e.fecha,
          '${l.nombreCategoria(e.categoriaId)}${e.beneficiario.isEmpty ? '' : ' - ${e.beneficiario}'}',
          '${calc.esRemesa(e) ? 'Remesa' : l.nombreDepto(calc.deptoDeEgreso(e))}  ${l.nombreCuenta(e.cuentaId)}  ${e.descripcion}',
          calc.total(e),
          calc.esRemesa(e) ? '' : calc.deptoDeEgreso(e),
          e.categoriaId,
          () => FormEgreso(original: e),
        ),
    ];
    final deptos = [
      for (final t in l.trasladosDepto)
        _Fila(
          t.fecha,
          '${l.nombreDepto(t.desdeId)} > ${l.nombreDepto(t.haciaId)}',
          '${t.motivo}  ${t.voto}',
          t.monto,
          '',
          '',
          () => FormTrasladoDepto(original: t),
        ),
    ];
    final cuentas = [
      for (final t in l.trasladosCuenta)
        _Fila(
          t.fecha,
          '${l.nombreCuenta(t.desdeId)} > ${l.nombreCuenta(t.haciaId)}',
          '${t.referencia}  ${t.descripcion}',
          t.monto,
          '',
          '',
          () => FormTrasladoCuenta(original: t),
        ),
    ];

    Widget lista(int pestana, List<_Fila> filas, {String tipo = '', bool porDepto = false}) {
      final busqueda = texto.toLowerCase();
      final visibles = filas.where((f) {
        if (f.fecha.year != l.anio) return false;
        if (!todoElAnio && f.fecha.month != almacen.mes) return false;
        if (porDepto && depto.isNotEmpty && f.deptoId != depto) return false;
        if (tipo.isNotEmpty && f.tipoId != tipo) return false;
        return busqueda.isEmpty || '${f.titulo} ${f.detalle}'.toLowerCase().contains(busqueda);
      }).toList()
        ..sort((a, b) => b.fecha.compareTo(a.fecha));
      final total = visibles.fold<int>(0, (a, f) => a + f.monto);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text('${visibles.length} registros   Total: ${rd(total)}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: visibles.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      busqueda.isNotEmpty || _activos(pestana).any((f) => f.$1 != 'Todo el año')
                          ? 'Nada coincide con la búsqueda o los filtros.'
                          : 'Sin registros en ${todoElAnio ? l.anio : periodo(almacen.mes, l.anio)}. '
                              'Toque + para anotar uno.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: visibles.length,
              itemBuilder: (context, i) {
                final f = visibles[i];
                return ListTile(
                  title: Text(f.titulo),
                  subtitle: Text('${fechaCorta(f.fecha)}  ${f.detalle}'),
                  trailing: Text(rd(f.monto)),
                  onTap: () => abrir(context, f.editar()),
                );
              },
            ),
          ),
        ],
      );
    }

    return DefaultTabController(
      length: 4,
      child: Builder(
        builder: (context) {
          final control = DefaultTabController.of(context);
          return Scaffold(
            appBar: AppBar(
              title: const Text('Registros'),
              actions: [
                if (!todoElAnio) SelectorMes(),
              ],
              bottom: const TabBar(
                isScrollable: true,
                tabs: [
                  Tab(text: 'Ingresos'),
                  Tab(text: 'Egresos'),
                  Tab(text: 'Entre deptos.'),
                  Tab(text: 'Entre cuentas'),
                ],
              ),
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: const InputDecoration(
                              prefixIcon: Icono(Iconos.buscar), hintText: 'Buscar', isDense: true),
                          onChanged: (v) => setState(() => texto = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () => _filtrar(control.index),
                        icon: const Icono(Iconos.filtrar),
                        label: const Text('Filtrar'),
                      ),
                    ],
                  ),
                ),
                ListenableBuilder(
                  listenable: control,
                  builder: (context, _) {
                    final activos = _activos(control.index);
                    if (activos.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 8,
                          children: [
                            for (final (nombre, quitar) in activos)
                              InputChip(
                                deleteIcon: const Icono(Iconos.quitar, tamano: 18),
                                label: Text(nombre),
                                deleteButtonTooltipMessage: 'Quitar filtro',
                                onDeleted: () => setState(quitar),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      lista(0, ingresos, tipo: concepto, porDepto: true),
                      lista(1, egresos, tipo: categoria, porDepto: true),
                      lista(2, deptos),
                      lista(3, cuentas),
                    ],
                  ),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton(
              onPressed: () {
                const formularios = <Widget>[
                  FormIngreso(),
                  FormEgreso(),
                  FormTrasladoDepto(),
                  FormTrasladoCuenta(),
                ];
                abrir(context, formularios[control.index]);
              },
              child: const Icono(Iconos.agregar),
            ),
          );
        },
      ),
    );
  }
}
