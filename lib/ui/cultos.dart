// Conteos de los cultos, cuadre con los sobres y depósitos.
import 'package:flutter/material.dart';

import '../almacen.dart';
import '../formato.dart';
import '../gestion.dart';
import '../modelos.dart';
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
  exigir(grupos.isNotEmpty, 'Registre primero los sobres de ese día');
  final culto = d.tipo('Conteo').where((r) => r['conteoId'] == c.id).firstOrNull?['culto'];
  final elegidos = <String>{};
  final v = await pedir(
    context,
    'Cuadrar culto',
    {'Culto': null, 'Contado por': null, 'Revisado por': null},
    iniciales: {
      'Culto': culto is String ? culto : 'Culto de adoración',
      'Contado por': c.testigo,
      'Revisado por': d.tesorero,
    },
    nota:
        'Efectivo ${rd(c.efectivo)}, cheques ${rd(c.cheques)}, transferencias ${rd(c.transferencia)}. '
        'Marque los sobres de este culto.',
    seleccion: {
      for (final e in grupos.entries)
        e.key: [
          if (e.value.first.recibo.isNotEmpty) e.value.first.recibo,
          e.value.first.aportante.isEmpty ? 'Anónimo' : e.value.first.aportante,
          e.value.first.metodo,
          rd(e.value.fold<int>(0, (a, i) => a + i.monto)),
        ].join(', '),
    },
    marcados: elegidos,
    boton: 'Confirmar',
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
        'Registrar depósito',
        {
          'Banco': {
            for (final c in d.libro.cuentas.where((c) => c.esBanco)) c.id: c.nombre,
          },
          'Monto': null,
          'Referencia': null,
        },
        iniciales: {'Monto': montoEditable(d.porDepositar(lote, caja))},
        importes: {'Monto'},
        nota: 'Fecha del depósito: ${fechaLarga(fecha)}',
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (lista.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 20),
            child: Text(
              'Sin cultos contados en este mes. Registre los sobres, cuente el dinero y compare los dos totales.',
            ),
          ),
        for (final c in lista) _Culto(c),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: () => abrir(context, const FormConteo()),
          icon: const Icono(Iconos.conteo, tamano: 20),
          label: const Text('Contar un culto'),
        ),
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
                            ? 'Sin cuadrar con los sobres'
                            : 'Contó ${c.testigo}. Sin cuadrar con los sobres',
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
                          ? 'Coincide con los sobres'
                          : 'Diferencia ${cifra(diferencia)}',
                      style: textos.bodyMedium,
                    ),
                    Enlace('Editar conteo', () => abrir(context, FormConteo(original: c))),
                  ],
                ),
                FilledButton(
                  onPressed: () => cuadrarConteo(context, c),
                  child: const Text('Cuadrar'),
                ),
              )
            else ...[
              for (final caja in faltan)
                linea(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Falta depositar', style: textos.bodyMedium),
                      Cifra(d.porDepositar(lote, caja), moneda: true),
                      if (cajas.length > 1)
                        Text(d.libro.nombreCuenta(caja), style: textos.bodySmall),
                    ],
                  ),
                  FilledButton(
                    onPressed: () => depositarLote(context, lote, caja),
                    child: const Text('Depositar'),
                  ),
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
                                  ? 'Sin efectivo por depositar'
                                  : 'Depositado el ${diaDelMes(DateTime.parse(depositos.last['fecha']))}',
                              style: textos.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                Enlace('Ver', () => abrir(context, InformeConteo(c))),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
