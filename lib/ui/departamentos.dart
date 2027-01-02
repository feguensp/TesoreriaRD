import 'package:flutter/material.dart';

import '../almacen.dart';
import '../animaciones.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../modelos.dart';
import '../permisos.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'formularios.dart';
import 'gestion_local.dart';
import 'iconos.dart';
import 'marcas.dart';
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
                Expanded(child: Text(s.depto.rotulo, style: textos.bodyLarge)),
                const SizedBox(width: 12),
                Cifra(s.saldo, alerta: true),
              ],
            ),
            const SizedBox(height: 8),
            ExcludeSemantics(
              child: Deslizar(
                mal ? 1 : s.usado.clamp(0.0, 1.0).toDouble(),
                (v) => LinearProgressIndicator(
                  value: v,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(3),
                  color: mal ? colores.error : null,
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              mal
                  ? tr('Gastó {0} más de lo que tiene', [cifra(-s.saldo)])
                  : tr('Gastó {0} de {1}', [cifra(s.gastos), cifra(s.disponible)]),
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
      padding: margen(context, arriba: 0),
      children: [
        TotalVista(
          tr('Fondos de la iglesia'),
          lista.fold(0, (a, s) => a + s.saldo),
          accion: !almacen.puede(Permiso.registrar) ? null : Enlace(tr('Trasladar'), () => abrir(context, const FormTrasladoDepto())),
        ),
        if (esperan.isNotEmpty)
          Grupo([
            Renglon(
              esperan.length == 1
                  ? tr('1 solicitud espera a la junta')
                  : tr('{0} solicitudes esperan a la junta', [esperan.length]),
              icono: Iconos.presupuesto,
              nota: rd(esperan.fold<int>(0, (a, s) => a + (s['monto'] as int))),
              alTocar: () => abrir(context, const GestionLocal(Seccion.solicitudes)),
            ),
          ]),
        Titulo(tr('Departamentos')),
        Grupo([
          for (final s in caben ? lista : lista.take(_primeros)) _Fondo(s),
          if (!caben)
            Renglon(
              tr('Ver los {0} departamentos', [lista.length]),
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
          appBar: AppBar(title: Text(s.depto.rotulo)),
          body: ListView(
            padding: margen(context, arriba: 0),
            children: [
              TotalVista(
                tr('Saldo a {0}', [periodoEnFrase(mes, l.anio)]),
                s.saldo,
                accion: !almacen.puede(Permiso.registrar) ? null : Enlace(
                  tr('Trasladar'),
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
                  Renglon(s.depto.director, icono: Iconos.persona, nota: tr('Dirige el departamento')),
                Renglon(tr('Saldo inicial'), monto: s.depto.inicial),
                Renglon(
                  tr('Asignado'),
                  nota: s.depto.metodo == 'Partida'
                      ? tr('Partida de {0} al año', [cifra(s.depto.partida)])
                      : tr('{0} de lo que se reparte', [pct(s.porcentajeEfectivo)]),
                  monto: s.asignado,
                ),
                Renglon(tr('Designado'), nota: tr('Ofrendas dadas para este fondo'), monto: s.designado),
                Renglon(tr('Traslados'), monto: s.trasladosNetos),
                Renglon(tr('Gastos'), monto: -s.gastos),
                Renglon(tr('Saldo'), fuerte: true, monto: s.saldo),
              ]),
              Titulo(tr('Gastos registrados')),
              if (egresos.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(tr('Este departamento no tiene gastos.')),
                )
              else
                Grupo([for (final e in egresos) _gasto(context, l, calc, e)]),
            ],
          ),
        );
      },
    );
  }

  Widget _gasto(BuildContext context, Libro l, Calculo calc, Egreso e) {
    final categoria = l.categorias.where((c) => c.id == e.categoriaId).firstOrNull;
    return Renglon(
      e.beneficiario.isEmpty ? l.nombreCategoria(e.categoriaId) : e.beneficiario,
      icono: dibujoDe(categoria),
      color: trazoDe(context, categoria),
      nota: [
        fechaBreve(e.fecha),
        if (e.descripcion.isNotEmpty) e.descripcion else l.nombreCategoria(e.categoriaId),
      ].join(' '),
      monto: -calc.total(e),
      alTocar: () => abrir(context, FormEgreso(original: e)),
    );
  }
}
