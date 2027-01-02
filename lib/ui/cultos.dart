// Conteos de los cultos, cuadre con los sobres y depósitos.
import 'package:flutter/material.dart';

import '../almacen.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../permisos.dart';
import '../modelos.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'conteo.dart';
import 'gestion_local.dart' show intentar, pedir;
import 'iconos.dart';
import 'vista_informe.dart';

/// Relaciona un conteo con los sobres de ese culto. Desde ahí quedan protegidos.
Future<void> cuadrarConteo(BuildContext context, Conteo c) => intentar(context, () async {
  final d = almacen.datos;
  final ocupadas = d.asignadas;
  final grupos = <String, List<Ingreso>>{};
  for (final i in d.libro.ingresos) {
    if (fechaIso(i.fecha) != fechaIso(c.fecha) || ocupadas.contains(i.id)) continue;
    (grupos[i.sobreId.isEmpty ? i.id : i.sobreId] ??= []).add(i);
  }
  exigir(grupos.isNotEmpty, tr('Registre primero los sobres de ese día'));
  final culto = d.tipo('Conteo').where((r) => r['conteoId'] == c.id).firstOrNull?['culto'];
  final elegidos = <String>{};
  final v = await pedir(
    context,
    tr('Cuadrar culto'),
    {'Culto': null, 'Contado por': null, 'Revisado por': null},
    iniciales: {
      'Culto': culto is String ? culto : tr('Culto de adoración'),
      'Contado por': c.testigo,
      'Revisado por': d.tesorero,
    },
    nota:
        tr('Efectivo {0}, cheques {1}, transferencias {2}. '
        'Marque los sobres de este culto.', [rd(c.efectivo), rd(c.cheques), rd(c.transferencia)]),
    seleccion: {
      for (final e in grupos.entries)
        e.key: [
          if (e.value.first.recibo.isNotEmpty) numeroSobre(e.value.first.recibo),
          e.value.first.aportante.isEmpty ? tr('Anónimo') : e.value.first.aportante,
          trDato(e.value.first.metodo),
          rd(e.value.fold<int>(0, (a, i) => a + i.monto)),
        ].join(', '),
    },
    marcados: elegidos,
    boton: tr('Confirmar'),
  );
  if (v == null) return;
  final ids = elegidos.expand((k) => grupos[k]!.map((i) => i.id)).toSet();
  await almacen.operar(
    (x, u) => x.confirmarLote(
      u,
      x.libro.conteos.firstWhere((a) => a.id == c.id),
      v['Culto']!,
      v['Contado por']!,
      v['Revisado por']!,
      ids,
    ),
  );
});

Future<void> depositarLote(BuildContext context, Ficha lote, String caja) =>
    intentar(context, () async {
      final d = almacen.datos;
      final fecha = await elegirFecha(context, DateTime.parse(lote['fecha']));
      if (fecha == null || !context.mounted) return;
      final v = await pedir(
        context,
        tr('Registrar depósito'),
        {
          'Banco': {
            for (final c in d.libro.cuentas.where((c) => c.esBanco)) c.id: c.rotulo,
          },
          'Monto': null,
          'Referencia': null,
        },
        iniciales: {'Monto': montoEditable(d.porDepositar(lote, caja))},
        importes: {'Monto'},
        nota: tr('Fecha del depósito: {0}', [fechaLarga(fecha)]),
      );
      if (v == null) return;
      await almacen.operar(
        (x, u) => x.depositar(
          u,
          x.tipo('Lote').firstWhere((a) => a['id'] == lote['id']),
          caja,
          v['Banco']!,
          leerMonto(v['Monto']!)!,
          fecha,
          v['Referencia']!,
        ),
      );
    });

class VistaCultos extends StatelessWidget {
  const VistaCultos({super.key});

  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final l = d.libro;
    // Lo que falta por hacer se ve siempre, aunque sea de otro mes.
    bool pendiente(Conteo c) {
      final lote = loteConfirmado(c.id);
      return lote == null || (lote['cajas'] as Map).keys.any((k) => d.porDepositar(lote, k) > 0);
    }

    final lista =
        l.conteos.where((c) => c.fecha.month == almacen.mes || pendiente(c)).toList()
          ..sort((a, b) => b.fecha.compareTo(a.fecha));
    final cultos = ListView(
      padding: margen(context),
      children: [
        if (lista.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 20),
            child: Text(
              tr('Sin cultos contados en este mes. Registre los sobres, cuente el dinero y compare los dos totales.'),
            ),
          ),
        for (final c in lista) _Culto(c),
      ],
    );
    // El botón queda fuera de la lista: se alcanza aunque haya muchos cultos.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (almacen.puede(Permiso.registrar)) Padding(
          padding: margen(context, arriba: 8, abajo: 8),
          child: OutlinedButton.icon(
            onPressed: () => abrir(context, const FormConteo()),
            icon: const Icono(Iconos.conteo, tamano: 20),
            label: Text(tr('Registrar conteo')),
          ),
        ),
        Expanded(child: cultos),
      ],
    );
  }
}

class _Culto extends StatelessWidget {
  const _Culto(this.c);
  final Conteo c;

  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final textos = Theme.of(context).textTheme;
    final registra = almacen.puede(Permiso.registrar);
    final lote = loteConfirmado(c.id);
    final depositos = lote == null
        ? const <Ficha>[]
        : d.tipo('Depósito').where((t) => t['lote'] == lote['id']).toList();
    final cajas = lote == null ? const <String>[] : (lote['cajas'] as Map).keys.cast<String>();
    final faltan = [for (final k in cajas) if (d.porDepositar(lote!, k) > 0) k];
    final diferencia = c.total - totalSobres(c.fecha, conteo: c.id);

    Widget linea(Widget texto, Widget boton) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [Expanded(child: texto), const SizedBox(width: 12), boton]),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fechaLarga(c.fecha), style: textos.titleMedium),
                      Text(
                        lote != null
                            ? '${lote['culto']}. ${lote['responsables']}'
                            : c.testigo.isEmpty
                            ? tr('Sin cuadrar con los sobres')
                            : tr('Contó {0}. Sin cuadrar con los sobres', [c.testigo]),
                        style: textos.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Cifra(c.total, tamano: 19),
              ],
            ),
            if (lote == null)
              linea(
                Wrap(
                  spacing: 4,
                  children: [
                    Text(
                      diferencia == 0
                          ? tr('Coincide con los sobres')
                          : tr('Diferencia {0}', [cifra(diferencia)]),
                      style: textos.bodyMedium,
                    ),
                    if (registra)
                      Enlace(tr('Editar conteo'), () => abrir(context, FormConteo(original: c))),
                  ],
                ),
                registra
                    ? FilledButton(
                        onPressed: () => cuadrarConteo(context, c),
                        child: Text(tr('Cuadrar')),
                      )
                    : Enlace(tr('Ver'), () => abrir(context, InformeConteo(c))),
              )
            else ...[
              for (final caja in faltan)
                linea(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Falta depositar'), style: textos.bodyMedium),
                      Cifra(d.porDepositar(lote, caja), moneda: true),
                      if (cajas.length > 1)
                        Text(d.libro.nombreCuenta(caja), style: textos.bodySmall),
                    ],
                  ),
                  registra
                      ? FilledButton(
                      onPressed: () => depositarLote(context, lote, caja),
                      child: Text(tr('Depositar')),
                    )
                      : const SizedBox.shrink(),
                ),
              linea(
                faltan.isNotEmpty
                    ? const SizedBox.shrink()
                    : Row(
                        children: [
                          const Icono(Iconos.listo, tamano: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              depositos.isEmpty
                                  ? tr('Sin efectivo por depositar')
                                  : tr('Depositado el {0}', [diaDelMes(DateTime.parse(depositos.last['fecha']))]),
                              style: textos.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                Enlace(tr('Ver'), () => abrir(context, InformeConteo(c))),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
