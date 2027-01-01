import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import 'comunes.dart';
import 'formularios.dart';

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

    Widget lista(List<_Fila> filas, {String tipo = '', bool porDepto = false}) {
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
            child: ListView.builder(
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

    Widget filtro(String etiqueta, String valor, Map<String, String> opciones,
            ValueChanged<String> cambiar) =>
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Selector(
              etiqueta: etiqueta,
              valor: valor,
              opciones: {'': 'Todos', ...opciones},
              alCambiar: cambiar,
            ),
          ),
        );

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
                IconButton(
                  tooltip: 'Todo el año / un mes',
                  icon: Icon(todoElAnio ? Icons.calendar_month : Icons.calendar_today),
                  onPressed: () => setState(() => todoElAnio = !todoElAnio),
                ),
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
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search), hintText: 'Buscar', isDense: true),
                    onChanged: (v) => setState(() => texto = v),
                  ),
                ),
                Row(
                  children: [
                    filtro('Departamento', depto, opcionesDeptos(l),
                        (v) => setState(() => depto = v)),
                    filtro('Concepto', concepto, opcionesConceptos(l),
                        (v) => setState(() => concepto = v)),
                    filtro('Categoría', categoria, opcionesCategorias(l),
                        (v) => setState(() => categoria = v)),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      lista(ingresos, tipo: concepto, porDepto: true),
                      lista(egresos, tipo: categoria, porDepto: true),
                      lista(deptos),
                      lista(cuentas),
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
              child: const Icon(Icons.add),
            ),
          );
        },
      ),
    );
  }
}
