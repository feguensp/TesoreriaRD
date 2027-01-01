import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../modelos.dart';
import 'comunes.dart';
import 'formularios.dart';
import 'gestion_local.dart';
import 'iconos.dart';
import 'libro.dart';

/// Gasto del departamento frente a lo que tiene, con una barra.
class _Fondo extends StatelessWidget {
  const _Fondo(this.s);
  final SaldoDepto s;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final textos = Theme.of(context).textTheme;
    final mal = s.saldo < 0;
    return InkWell(
      onTap: () => abrir(context, DetalleDepto(s.depto.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(s.depto.nombre, style: textos.bodyLarge)),
                const SizedBox(width: 12),
                Cifra(s.saldo, alerta: true),
              ],
            ),
            const SizedBox(height: 8),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: mal ? 1 : s.usado.clamp(0.0, 1.0).toDouble(),
                minHeight: 5,
                borderRadius: BorderRadius.circular(3),
                color: mal ? colores.error : null,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              mal
                  ? 'Gastó ${cifra(-s.saldo)} más de lo que tiene'
                  : 'Gastó ${cifra(s.gastos)} de ${cifra(s.disponible)}',
              style: textos.bodySmall?.copyWith(color: mal ? colores.error : null),
            ),
          ],
        ),
      ),
    );
  }
}

class VistaFondos extends StatefulWidget {
  const VistaFondos({super.key});
  @override
  State<VistaFondos> createState() => _VistaFondosState();
}

class _VistaFondosState extends State<VistaFondos> {
  static const _primeros = 8;
  bool _todos = false;

  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    // Primero los sobregirados; después, de mayor a menor saldo.
    final lista = Calculo(d.libro).departamentos(almacen.mes)
      ..sort(
        (a, b) => (a.saldo < 0) == (b.saldo < 0)
            ? b.saldo.compareTo(a.saldo)
            : a.saldo < 0
            ? -1
            : 1,
      );
    final resueltas = {for (final r in d.tipo('Decisión')) r['solicitud']};
    final esperan = d.delAnio('Solicitud').where((s) => !resueltas.contains(s['id'])).toList();
    final caben = _todos || lista.length <= _primeros + 1;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        TotalVista(
          'Fondos de la iglesia',
          lista.fold(0, (a, s) => a + s.saldo),
          accion: Enlace('Trasladar', () => abrir(context, const FormTrasladoDepto())),
        ),
        if (esperan.isNotEmpty)
          Grupo([
            Renglon(
              esperan.length == 1
                  ? '1 solicitud espera a la junta'
                  : '${esperan.length} solicitudes esperan a la junta',
              icono: Iconos.presupuesto,
              nota: rd(esperan.fold<int>(0, (a, s) => a + (s['monto'] as int))),
              alTocar: () => abrir(context, const GestionLocal(Seccion.solicitudes)),
            ),
          ]),
        const Titulo('Departamentos'),
        Grupo([
          for (final s in caben ? lista : lista.take(_primeros)) _Fondo(s),
          if (!caben)
            Renglon(
              'Ver los ${lista.length} departamentos',
              fuerte: true,
              alTocar: () => setState(() => _todos = true),
            ),
        ]),
      ],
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
        final s = calc.departamentos(mes).where((x) => x.depto.id == deptoId).firstOrNull;
        if (s == null) return const Scaffold();
        final egresos =
            l.egresos
                .where(
                  (e) =>
                      e.fecha.year == l.anio &&
                      e.fecha.month <= mes &&
                      !calc.esRemesa(e) &&
                      calc.deptoDeEgreso(e) == deptoId,
                )
                .toList()
              ..sort((a, b) => b.fecha.compareTo(a.fecha));
        return Scaffold(
          appBar: AppBar(title: Text(s.depto.nombre)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              TotalVista(
                'Saldo a ${periodo(mes, l.anio).toLowerCase()}',
                s.saldo,
                accion: Enlace(
                  'Trasladar',
                  () => abrir(
                    context,
                    s.saldo < 0
                        ? FormTrasladoDepto(hacia: deptoId)
                        : FormTrasladoDepto(desde: deptoId),
                  ),
                ),
              ),
              Grupo([
                if (s.depto.director.isNotEmpty)
                  Renglon(s.depto.director, icono: Iconos.persona, nota: 'Dirige el departamento'),
                Renglon('Saldo inicial', monto: s.depto.inicial),
                Renglon(
                  'Asignado',
                  nota: s.depto.metodo == 'Partida'
                      ? 'Partida de ${cifra(s.depto.partida)} al año'
                      : '${pct(s.porcentajeEfectivo)} de lo que se reparte',
                  monto: s.asignado,
                ),
                Renglon('Designado', nota: 'Ofrendas dadas para este fondo', monto: s.designado),
                Renglon('Traslados', monto: s.trasladosNetos),
                Renglon('Gastos', monto: -s.gastos),
                Renglon('Saldo', fuerte: true, monto: s.saldo),
              ]),
              const Titulo('Gastos registrados'),
              if (egresos.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Text('Este departamento no tiene gastos.'),
                )
              else
                Grupo([for (final e in egresos) _gasto(context, l, calc, e)]),
            ],
          ),
        );
      },
    );
  }

  Widget _gasto(BuildContext context, Libro l, Calculo calc, Egreso e) => Renglon(
    e.beneficiario.isEmpty ? l.nombreCategoria(e.categoriaId) : e.beneficiario,
    nota: [
      fechaBreve(e.fecha),
      if (e.descripcion.isNotEmpty) e.descripcion else l.nombreCategoria(e.categoriaId),
    ].join(' '),
    monto: -calc.total(e),
    alTocar: () => abrir(context, FormEgreso(original: e)),
  );
}
