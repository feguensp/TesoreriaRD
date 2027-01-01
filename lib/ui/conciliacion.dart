import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../modelos.dart';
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
        title: const Text('Estado de cuenta'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Campo('Saldo según el banco', saldo, numero: true),
              Campo('Ajustes (+/-)', ajuste, numero: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Guardar')),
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
            if (c.esBanco) c.id: c.nombre,
        };
        if (bancos.isEmpty) {
          return Scaffold(
              appBar: AppBar(title: const Text('Conciliación')),
              body: const Center(child: Text('No hay cuentas de banco')));
        }
        if (!bancos.containsKey(cuentaId)) cuentaId = bancos.keys.first;
        final mes = almacen.mes;
        final c = Calculo(l).conciliacion(cuentaId, mes);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Conciliación'),
            actions: [
              const SelectorMes(),
              IconButton(
                tooltip: 'Informe en PDF',
                icon: const Icono(Iconos.pdf),
                onPressed: () => abrir(context, VistaInforme.conciliacion(cuentaId, mes)),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Selector(
                  etiqueta: 'Cuenta',
                  valor: cuentaId,
                  opciones: bancos,
                  alCambiar: (v) => setState(() => cuentaId = v)),
              FilledButton(
                  onPressed: () => _editarSaldo(c),
                  child: const Text('Anotar saldo del estado de cuenta')),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                  onPressed: () => importarEstadoDeCuenta(context, cuentaId),
                  icon: const Icono(Iconos.subir),
                  label: const Text('Importar estado de cuenta (CSV)')),
              const SizedBox(height: 16),
              Grupo([
                Renglon('Según el banco',
                    monto: c.estadoCuenta, nota: c.estadoCuenta == null ? 'Sin anotar' : null),
                Renglon('Depósitos en tránsito', monto: c.depositos),
                Renglon('Pagos en tránsito', monto: -c.pagos),
                if (c.ajuste != 0) Renglon('Ajustes', monto: c.ajuste),
                if (c.conciliado != null)
                  Renglon('Saldo conciliado', fuerte: true, monto: c.conciliado),
                Renglon('Según el libro', monto: c.libros),
                Renglon(
                  switch (c.estado) {
                    'CONCILIADO' => 'Conciliado',
                    'REVISAR' => 'No coincide',
                    _ => 'Falta el saldo del banco',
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
              const Titulo('Partidas en tránsito'),
              if (c.partidas.isEmpty)
                const Padding(
                    padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text('No hay partidas sin marcar.'))
              else ...[
                const Padding(
                    padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text('Toque una para anotar la fecha en que apareció en el banco.')),
                Grupo([
                  for (final p in c.partidas)
                    Renglon(
                      p.descripcion,
                      nota: fechaBreve(p.fecha),
                      monto: p.monto,
                      alTocar: () async {
                        final f = await elegirFecha(context, p.fecha, permiteSiguiente: true);
                        if (f != null && context.mounted) {
                          await guardarCambio(context, () => p.marcar(f));
                        }
                      },
                    ),
                ]),
              ],
              ExpansionTile(
                title: const Text('Partidas marcadas del libro'),
                children: [
                  for (final p in Calculo(l).marcadas(cuentaId))
                    ListTile(
                      title: Text(p.descripcion),
                      subtitle: Text('En el banco el ${diaDelMes(p.fechaBanco!)}, ${rd(p.monto)}'),
                      trailing: IconButton(
                        tooltip: 'Quitar fecha bancaria',
                        icon: const Icono(Iconos.deshacer),
                        onPressed: () async {
                          if (await confirmar(context, 'Quitar fecha bancaria', p.descripcion, boton: 'Desmarcar') &&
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
