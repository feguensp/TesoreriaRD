import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../idioma.dart';
import '../modelos.dart';
import '../permisos.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'importar_banco.dart';
import 'vista_informe.dart';
import 'iconos.dart';

class PantallaConciliacion extends StatefulWidget {
  const PantallaConciliacion({super.key, this.cuentaId = ''});
  final String cuentaId;
  @override
  State<PantallaConciliacion> createState() => _PantallaConciliacionState();
}

class _PantallaConciliacionState extends State<PantallaConciliacion> {
  late String cuentaId = widget.cuentaId;

  Future<void> _editarSaldo(Conciliacion c) async {
    final actual = c.estadoCuenta;
    final saldo = TextEditingController(text: actual == null ? '' : montoEditable(actual));
    final ajuste = TextEditingController(text: montoEditable(c.ajuste));
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr('Estado de cuenta')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Campo(tr('Saldo según el banco'), saldo, numero: true, negativo: true),
              Campo(tr('Ajustes (+/-)'), ajuste, numero: true, negativo: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Guardar'))),
        ],
      ),
    );
    if (ok != true) return;
    if (!montoValido(saldo.text) || !montoValido(ajuste.text)) {
      if (mounted) aviso(context, avisoMonto);
      return;
    }
    final mes = almacen.mes;
    final l = almacen.libro;
    if (!mounted) return;
    await guardarCambio(context, () {
      l.extractos.removeWhere((x) => x.cuentaId == cuentaId && x.mes == mes);
      l.extractos.add(Extracto(
          cuentaId: cuentaId,
          mes: mes,
          saldo: leerMonto(saldo.text),
          ajuste: leerMonto(ajuste.text) ?? 0));
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: almacen,
      builder: (context, _) {
        final l = almacen.libro;
        final bancos = {
          for (final c in l.cuentas)
            if (c.esBanco) c.id: c.rotulo,
        };
        if (bancos.isEmpty) {
          return Scaffold(
              appBar: AppBar(title: Text(tr('Conciliación'))),
              body: Center(child: Text(tr('No hay cuentas de banco'))));
        }
        if (!bancos.containsKey(cuentaId)) cuentaId = bancos.keys.first;
        final mes = almacen.mes;
        final c = Calculo(l).conciliacion(cuentaId, mes);
        final registra = almacen.puede(Permiso.registrar);
        return Scaffold(
          appBar: AppBar(
            title: Text(tr('Conciliación')),
            actions: [
              const SelectorMes(),
              IconButton(
                tooltip: tr('Informe en PDF'),
                icon: const Icono(Iconos.pdf),
                onPressed: () => abrir(context, VistaInforme.conciliacion(cuentaId, mes)),
              ),
            ],
          ),
          body: ListView(
            padding: margen(context),
            children: [
              Selector(
                  etiqueta: tr('Cuenta'),
                  valor: cuentaId,
                  opciones: bancos,
                  alCambiar: (v) => setState(() => cuentaId = v)),
              if (registra) FilledButton(
                  onPressed: () => _editarSaldo(c),
                  child: Text(tr('Anotar saldo del estado de cuenta'))),
              if (registra) const SizedBox(height: 8),
              if (registra) OutlinedButton.icon(
                  onPressed: () => importarEstadoDeCuenta(context, cuentaId),
                  icon: const Icono(Iconos.subir),
                  label: Text(tr('Importar estado de cuenta (CSV)'))),
              const SizedBox(height: 16),
              Grupo([
                Renglon(tr('Según el banco'),
                    monto: c.estadoCuenta, nota: c.estadoCuenta == null ? tr('Sin anotar') : null),
                Renglon(tr('Depósitos en tránsito'), monto: c.depositos),
                Renglon(tr('Pagos en tránsito'), monto: -c.pagos),
                if (c.ajuste != 0) Renglon(tr('Ajustes'), monto: c.ajuste),
                if (c.conciliado != null)
                  Renglon(tr('Saldo conciliado'), fuerte: true, monto: c.conciliado),
                Renglon(tr('Según el libro'), monto: c.libros),
                Renglon(
                  switch (c.estado) {
                    'CONCILIADO' => tr('Conciliado'),
                    'REVISAR' => tr('No coincide'),
                    _ => tr('Falta el saldo del banco'),
                  },
                  icono: c.estado == 'CONCILIADO' ? Iconos.listo : Iconos.advertencia,
                  color: c.estado == 'CONCILIADO'
                      ? Theme.of(context).colorScheme.secondary
                      : c.estado == 'REVISAR'
                      ? Theme.of(context).colorScheme.error
                      : Theme.of(context).colorScheme.tertiary,
                  fuerte: true,
                  monto: c.diferencia,
                ),
              ]),
              Titulo(tr('Partidas en tránsito')),
              if (c.partidas.isEmpty)
                Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text(tr('No hay partidas sin marcar.')))
              else ...[
                if (registra) Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text(tr('Toque una para anotar la fecha en que apareció en el banco.'))),
                Grupo([
                  for (final p in c.partidas)
                    Renglon(
                      p.descripcion,
                      nota: fechaBreve(p.fecha),
                      monto: p.monto,
                      alTocar: !registra ? null : () async {
                        final f = await elegirFecha(context, p.fecha, permiteSiguiente: true);
                        if (f != null && context.mounted) {
                          await guardarCambio(context, () => p.marcar(f));
                        }
                      },
                    ),
                ]),
              ],
              ExpansionTile(
                title: Text(tr('Partidas marcadas del libro')),
                children: [
                  for (final p in Calculo(l).marcadas(cuentaId))
                    ListTile(
                      title: Text(p.descripcion),
                      subtitle: Text(tr('En el banco el {0}, {1}', [diaDelMes(p.fechaBanco!), rd(p.monto)])),
                      trailing: !registra ? null : IconButton(
                        tooltip: tr('Quitar fecha bancaria'),
                        icon: const Icono(Iconos.deshacer),
                        onPressed: () async {
                          if (await confirmar(context, tr('Quitar fecha bancaria'), p.descripcion, boton: tr('Desmarcar')) &&
                              context.mounted) {
                            await guardarCambio(context, () => p.marcar(null));
                          }
                        },
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
