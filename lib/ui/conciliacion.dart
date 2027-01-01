import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../modelos.dart';
import '../pdf.dart';
import 'comunes.dart';
import 'importar_banco.dart';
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
        String o(int? v) => v == null ? '-' : rd(v);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Conciliación'),
            actions: [
              SelectorMes(),
              IconButton(
                tooltip: 'Informe en PDF',
                icon: const Icono(Iconos.pdf),
                onPressed: () => generarPdf(context, 'Conciliacion_${l.anio}_$mes.pdf',
                    () => pdfConciliacion(almacen.datos, cuentaId, mes)),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Selector(
                  etiqueta: 'Cuenta',
                  valor: cuentaId,
                  opciones: bancos,
                  alCambiar: (v) => setState(() => cuentaId = v)),
              FilledButton(
                  onPressed: () => _editarSaldo(c),
                  child: const Text('Anotar saldo del estado de cuenta')),
              OutlinedButton.icon(
                  onPressed: () => importarEstadoDeCuenta(context, cuentaId),
                  icon: const Icono(Iconos.subir),
                  label: const Text('Importar estado de cuenta (CSV)')),
              Rejilla([
                Dato('Estado de cuenta', o(c.estadoCuenta)),
                Dato('(+) Depósitos en tránsito', rd(c.depositos)),
                Dato('(-) Pagos en tránsito', rd(c.pagos)),
                Dato('(+/-) Ajustes', rd(c.ajuste)),
                Dato('Saldo conciliado', o(c.conciliado)),
                Dato('Saldo en libros', rd(c.libros)),
                Dato('Diferencia', o(c.diferencia)),
                Dato('Estado', c.estado,
                    color: c.estado == 'CONCILIADO'
                        ? Theme.of(context).colorScheme.secondary
                        : (c.estado == 'REVISAR' ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.tertiary)),
              ]),
              const ListTile(
                  title: Text('Partidas en tránsito'),
                  subtitle: Text('Toque una para anotar la fecha en que apareció en el banco')),
              for (final p in c.partidas)
                ListTile(
                  title: Text(p.descripcion),
                  subtitle: Text(fechaCorta(p.fecha)),
                  trailing: Text(rd(p.monto)),
                  onTap: () async {
                    final f = await elegirFecha(context, p.fecha, permiteSiguiente: true);
                    if (f != null && context.mounted) await guardarCambio(context, () => p.marcar(f));
                  },
                ),
              ExpansionTile(
                title: const Text('Partidas marcadas del libro'),
                children: [
                  for (final p in Calculo(l).marcadas(cuentaId))
                    ListTile(
                      title: Text(p.descripcion),
                      subtitle: Text('Banco: ${fechaCorta(p.fechaBanco!)} · ${rd(p.monto)}'),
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
