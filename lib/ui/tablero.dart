import 'package:flutter/material.dart';

import '../agenda.dart';
import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../modelos.dart';
import 'agenda.dart';
import 'ajustes.dart';
import 'comunes.dart';
import 'conciliacion.dart';
import 'formularios.dart';
import 'movimientos.dart';
import 'respaldo.dart';
import 'iconos.dart';

String? _variacion(int mes, int actual, int Function(int mes) deMes) {
  final anterior = mes == 1 ? 0 : deMes(mes - 1);
  if (anterior == 0) return null;
  final v = (actual - anterior) / anterior * 100;
  return '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)}% vs. mes anterior';
}

class PantallaTablero extends StatelessWidget {
  const PantallaTablero({super.key});

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final textos = Theme.of(context).textTheme;
    final l = almacen.libro;
    final mes = almacen.mes;
    final calc = Calculo(l);
    final ingresos = calc.ingresosDelMes(mes);
    final egresos = calc.egresosDelMes(mes);

    final respaldo = almacen.datos.ultimoRespaldo;
    final hayDatos = l.ingresos.isNotEmpty || l.egresos.isNotEmpty;
    final respaldoViejo =
        hayDatos && (respaldo == null || DateTime.now().difference(respaldo).inDays >= 7);
    // El respaldo ya tiene su propia línea.
    final alertas = almacen.datos
        .pendientesAutomaticos(DateTime.now(), mes)
        .where((a) => a != alertaRespaldo);

    Widget pendiente(String texto, Widget pantalla, {String? nota, Dibujo? icono}) => ListTile(
      leading: Icono(icono ?? Iconos.advertencia, color: colores.tertiary),
      title: Text(texto),
      subtitle: nota == null ? null : Text(nota, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: const Icono(Iconos.siguiente),
      onTap: () => abrir(context, pantalla),
    );
    Widget titulo(String texto) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Semantics(header: true, child: Text(texto, style: textos.titleMedium)),
    );
    Widget delMes(String nombre, int monto, String? nota) => ListTile(
      title: Text(nombre),
      subtitle: nota == null ? null : Text(nota),
      trailing: Text(rd(monto), style: textos.titleMedium),
    );

    return Scaffold(
      appBar: AppBar(title: Text(almacen.datos.iglesia, style: textos.titleMedium, maxLines: 2), actions: [SelectorMes()]),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: BarraCuadre(calc.resumen(mes)),
          ),
          titulo('Pendiente de hacer'),
          for (final s in calc.departamentos(mes))
            if (s.saldo < 0)
              pendiente(
                '${s.depto.nombre} está sobregirado',
                const FormTrasladoDepto(),
                nota: '${rd(s.saldo)}. Toque para trasladarle fondos',
              ),
          for (final c in l.cuentas)
            if (calc.saldoCuenta(c.id, mes) < 0)
              pendiente(
                '${c.nombre} tiene saldo negativo',
                const ListaConfig(Tipo.cuentas),
                nota: rd(calc.saldoCuenta(c.id, mes)),
              ),
          for (final c in l.cuentas.where((c) => c.esBanco))
            if (calc.conciliacion(c.id, mes).estado == 'REVISAR')
              pendiente(
                'Revisar la conciliación de ${c.nombre}',
                PantallaConciliacion(cuentaId: c.id),
              ),
          if (respaldoViejo)
            pendiente(
              'Hacer un respaldo',
              const PantallaRespaldo(),
              icono: Iconos.respaldo,
              nota: respaldo == null
                  ? 'Todavía no ha hecho ninguno'
                  : 'El último fue el ${fechaCorta(respaldo)}',
            ),
          if (alertas.isNotEmpty)
            pendiente(
              'Alertas del mes',
              const PantallaAgenda(vista: 'Alertas'),
              icono: Iconos.pendientes,
              nota: alertas.join(', '),
            ),
          const ResumenAgenda(),
          titulo('Este mes'),
          delMes('Ingresos', ingresos, _variacion(mes, ingresos, calc.ingresosDelMes)),
          delMes('Egresos', egresos, _variacion(mes, egresos, calc.egresosDelMes)),
          const Divider(),
          ListTile(
            leading: const Icono(Iconos.analisis),
            title: const Text('Ver análisis'),
            subtitle: const Text('Totales del año, promedios y gráficos'),
            trailing: const Icono(Iconos.siguiente),
            onTap: () => abrir(context, const PantallaAnalisis()),
          ),
        ],
      ),
    );
  }
}

/// Dinero = fondos de la iglesia + por remitir. La barra muestra de quién es cada parte.
class BarraCuadre extends StatelessWidget {
  const BarraCuadre(this.r, {super.key});
  final Resumen r;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final textos = Theme.of(context).textTheme;
    final diferencia = r.dinero - r.pendiente - r.fondos;
    final tramos = [
      (r.fondos, colores.secondary),
      (r.pendiente, colores.tertiary),
      (diferencia.abs(), colores.error),
    ].where((t) => t.$1 > 0);

    Widget parte(String nombre, int monto, Color color) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: 4),
              Expanded(child: Text(nombre, style: textos.bodySmall)),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(rd(monto), style: textos.titleMedium),
          ),
        ],
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dinero en caja y bancos', style: textos.bodyMedium),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                rd(r.dinero),
                style: textos.headlineMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 12),
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 14,
                  child: tramos.isEmpty
                      ? ColoredBox(
                          color: colores.surfaceContainerHighest,
                          child: const SizedBox.expand(),
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 2,
                          children: [
                            for (final (monto, color) in tramos)
                              Expanded(
                                flex: monto,
                                child: ColoredBox(color: color),
                              ),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                parte('Fondos de la iglesia', r.fondos, colores.secondary),
                const SizedBox(width: 12),
                parte('Por remitir al campo', r.pendiente, colores.tertiary),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icono(
                  r.cuadrado ? Iconos.completada : Iconos.error,
                  tamano: 20,
                  color: r.cuadrado ? colores.secondary : colores.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    r.cuadrado
                        ? 'Cuadrado'
                        : 'Descuadrado por ${rd(diferencia)}. Revise los saldos iniciales.',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: r.cuadrado ? colores.secondary : colores.error,
                    ),
                  ),
                ),
                if (!r.cuadrado)
                  TextButton(
                    onPressed: () => abrir(context, const ListaConfig(Tipo.cuentas)),
                    child: const Text('Revisar'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class PantallaAnalisis extends StatelessWidget {
  const PantallaAnalisis({super.key});

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: almacen, builder: (context, _) => _contenido(context));

  Widget _contenido(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final l = almacen.libro;
    final mes = almacen.mes;
    final calc = Calculo(l);
    final r = calc.resumen(mes);
    final ingMes = calc.ingresosDelMes(mes);
    final egrMes = calc.egresosDelMes(mes);
    var mayor = 0;
    for (final e in l.egresos.where((e) => e.fecha.year == l.anio && e.fecha.month <= mes)) {
      if (!calc.esRemesa(e) && calc.total(e) > mayor) mayor = calc.total(e);
    }
    final gastosDepto = calc.gastosPorDepto(1, mes).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final deptos = calc.departamentos(mes);

    return Scaffold(
      appBar: AppBar(title: const Text('Análisis'), actions: [SelectorMes()]),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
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
                nota: _variacion(mes, ingMes, calc.ingresosDelMes)),
            Dato('Egresos del mes', rd(egrMes),
                nota: _variacion(mes, egrMes, calc.egresosDelMes)),
            Dato('Promedio mensual de ingresos', rd((r.ingresos / mes).round())),
            Dato('Promedio mensual de gastos', rd((r.gastosIglesia / mes).round())),
            Dato('Mayor gasto', rd(mayor)),
            Dato('Departamento que más gasta',
                gastosDepto.isEmpty ? '-' : l.nombreDepto(gastosDepto.first.key)),
          ]),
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
