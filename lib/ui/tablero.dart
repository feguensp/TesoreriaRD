import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../modelos.dart';
import 'comunes.dart';
import 'agenda.dart';
import 'respaldo.dart';

class PantallaTablero extends StatelessWidget {
  const PantallaTablero({super.key});

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final l = almacen.libro;
    final mes = almacen.mes;
    final calc = Calculo(l);
    final r = calc.resumen(mes);

    final ingMes = calc.ingresosDelMes(mes);
    final egrMes = calc.egresosDelMes(mes);
    String? variacion(int actual, int anterior) {
      if (mes == 1 || anterior == 0) return null;
      final v = (actual - anterior) / anterior * 100;
      return '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)}% vs. mes anterior';
    }

    final egresosPeriodo =
        l.egresos.where((e) => e.fecha.year == l.anio && e.fecha.month <= mes).toList();
    var mayor = 0;
    for (final e in egresosPeriodo) {
      if (!calc.esRemesa(e) && calc.total(e) > mayor) mayor = calc.total(e);
    }
    final gastosDepto = calc.gastosPorDepto(1, mes).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final deptos = calc.departamentos(mes);

    final alertas = <String>[
      for (final s in deptos)
        if (s.saldo < 0) '${s.depto.nombre} está sobregirado (${rd(s.saldo)})',
      for (final c in l.cuentas)
        if (calc.saldoCuenta(c.id, mes) < 0) '${c.nombre} tiene saldo negativo',
      for (final c in l.cuentas.where((c) => c.esBanco))
        if (calc.conciliacion(c.id, mes).estado == 'REVISAR')
          'Revisar la conciliación de ${c.nombre}',
    ];

    final respaldo = almacen.datos.ultimoRespaldo;
    final hayDatos = l.ingresos.isNotEmpty || l.egresos.isNotEmpty;
    final respaldoViejo =
        hayDatos && (respaldo == null || DateTime.now().difference(respaldo).inDays >= 7);

    return Scaffold(
      appBar: AppBar(title: Text(almacen.datos.iglesia), actions: [SelectorMes()]),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          const ResumenAgenda(),
          if (respaldoViejo)
            Card(
              color: colores.tertiaryContainer,
              child: ListTile(
                leading: Icon(Icons.backup, color: colores.onTertiaryContainer),
                title: Text(
                  respaldo == null
                      ? 'Todavía no ha hecho un respaldo'
                      : 'Último respaldo: ${fechaCorta(respaldo)}',
                  style: TextStyle(color: colores.onTertiaryContainer),
                ),
                onTap: () => Navigator.push(
                    context, MaterialPageRoute<void>(builder: (_) => const PantallaRespaldo())),
              ),
            ),
          Card(
            color: r.cuadrado ? colores.secondaryContainer : colores.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                r.cuadrado
                    ? 'Balance CUADRADO'
                    : 'DESCUADRADO por ${rd(r.dinero - r.pendiente - r.fondos)}: revise los saldos iniciales',
                style: TextStyle(color: r.cuadrado ? colores.onSecondaryContainer : colores.onErrorContainer, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          Rejilla([
            Dato('Dinero en caja y bancos', rd(r.dinero)),
            Dato('Fondos de la iglesia', rd(r.fondos)),
            Dato('Por remitir al campo', rd(r.pendiente), color: colores.tertiary),
            Dato('Remesado', rd(r.remesado)),
            Dato('Ingresos ene. a la fecha', rd(r.ingresos), color: colores.secondary),
            Dato('Gastos de la iglesia', rd(r.gastosIglesia), color: colores.error),
            Dato('Diezmos', rd(r.diezmos)),
            Dato('Ofrendas y otros', rd(r.ofrendasYOtros)),
            Dato('Ingresos del mes', rd(ingMes),
                nota: variacion(ingMes, mes == 1 ? 0 : calc.ingresosDelMes(mes - 1))),
            Dato('Egresos del mes', rd(egrMes),
                nota: variacion(egrMes, mes == 1 ? 0 : calc.egresosDelMes(mes - 1))),
            Dato('Promedio mensual de ingresos', rd((r.ingresos / mes).round())),
            Dato('Promedio mensual de gastos', rd((r.gastosIglesia / mes).round())),
            Dato('Mayor gasto', rd(mayor)),
            Dato('Departamento que más gasta',
                gastosDepto.isEmpty ? '-' : l.nombreDepto(gastosDepto.first.key)),
          ]),
          if (alertas.isNotEmpty)
            Card(
              child: Column(
                children: [
                  for (final a in alertas)
                    ListTile(
                        leading: Icon(Icons.warning, color: colores.tertiary), title: Text(a)),
                ],
              ),
            ),
          Barras('Ingresos por mes',
              [for (var m = 1; m <= mes; m++) MapEntry(meses[m - 1], calc.ingresosDelMes(m))]),
          Barras('Egresos por mes',
              [for (var m = 1; m <= mes; m++) MapEntry(meses[m - 1], calc.egresosDelMes(m))]),
          Barras('Dinero al cierre de cada mes',
              [for (var m = 1; m <= mes; m++) MapEntry(meses[m - 1], calc.totalDinero(m))]),
          Barras('Ingresos por concepto', [
            for (final e in calc.ingresosPorConcepto(1, mes).entries)
              MapEntry(l.nombreConcepto(e.key), e.value),
          ]),
          Barras('Gasto por departamento (10 mayores)', [
            for (final e in gastosDepto.take(10)) MapEntry(l.nombreDepto(e.key), e.value),
          ]),
          Barras('Saldo por departamento',
              [for (final s in deptos) MapEntry(s.depto.nombre, s.saldo)]),
        ],
      ),
    );
  }
}
