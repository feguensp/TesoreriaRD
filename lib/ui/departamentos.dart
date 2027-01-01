import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../pdf.dart';
import 'comunes.dart';
import 'formularios.dart';
import 'movimientos.dart';
import 'iconos.dart';

class PantallaDepartamentos extends StatelessWidget {
  const PantallaDepartamentos({super.key});

  @override
  Widget build(BuildContext context) {
    final mes = almacen.mes;
    final lista = Calculo(almacen.libro).departamentos(mes);
    final total = lista.fold<int>(0, (a, s) => a + s.saldo);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Departamentos'),
        actions: [
          SelectorMes(),
          IconButton(
            tooltip: 'Informe en PDF',
            icon: const Icono(Iconos.pdf),
            onPressed: () => generarPdf(context, 'Departamentos_${almacen.datos.activo}_$mes.pdf',
                () => pdfDepartamentos(almacen.datos, mes)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          Dato('Total de fondos acumulados', rd(total)),
          for (final s in lista)
            Card(
              child: ListTile(
                title: Text(s.depto.nombre),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        '${s.depto.metodo == 'Partida' ? 'Partida ${rd(s.depto.partida)} al año' : pct(s.porcentajeEfectivo)}   ${s.estado}'),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: s.usado.clamp(0.0, 1.0).toDouble(),
                      color: s.saldo < 0 ? Theme.of(context).colorScheme.error : (s.usado >= 0.85 ? Theme.of(context).colorScheme.tertiary : null),
                    ),
                    Text('Gastado ${rd(s.gastos)} de ${rd(s.disponible)}'),
                  ],
                ),
                trailing: Text(rd(s.saldo),
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: s.saldo < 0 ? Theme.of(context).colorScheme.error : null)),
                onTap: () => abrir(context, DetalleDepto(s.depto.id)),
              ),
            ),
        ],
      ),
    );
  }
}

class DetalleDepto extends StatelessWidget {
  const DetalleDepto(this.deptoId, {super.key});
  final String deptoId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: almacen,
      builder: (context, _) {
        final l = almacen.libro;
        final mes = almacen.mes;
        final calc = Calculo(l);
        final s = calc.departamentos(mes).firstWhere((x) => x.depto.id == deptoId);
        final egresos = l.egresos
            .where((e) =>
                e.fecha.year == l.anio &&
                e.fecha.month <= mes &&
                !calc.esRemesa(e) &&
                calc.deptoDeEgreso(e) == deptoId)
            .toList()
          ..sort((a, b) => b.fecha.compareTo(a.fecha));
        return Scaffold(
          appBar: AppBar(title: Text(s.depto.nombre)),
          body: ListView(
            padding: const EdgeInsets.all(8),
            children: [
              if (s.depto.director.isNotEmpty)
                ListTile(title: Text('Director(a): ${s.depto.director}')),
              Rejilla([
                Dato('Saldo inicial', rd(s.depto.inicial)),
                Dato('Asignado', rd(s.asignado)),
                Dato('Designado', rd(s.designado)),
                Dato('Traslados netos', rd(s.trasladosNetos)),
                Dato('Gastos', rd(s.gastos)),
                Dato('Saldo', rd(s.saldo), nota: s.estado),
              ]),
              const ListTile(title: Text('Gastos registrados')),
              for (final e in egresos)
                ListTile(
                  title: Text('${l.nombreCategoria(e.categoriaId)} - ${e.beneficiario}'),
                  subtitle: Text('${fechaCorta(e.fecha)}  ${e.descripcion}'),
                  trailing: Text(rd(calc.total(e))),
                  onTap: () => abrir(context, FormEgreso(original: e)),
                ),
            ],
          ),
        );
      },
    );
  }
}
