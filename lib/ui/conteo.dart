import 'package:flutter/material.dart';

import '../almacen.dart';
import '../formato.dart';
import '../modelos.dart';
import '../pdf.dart';
import 'comunes.dart';
import 'movimientos.dart';

/// Total de sobres registrados ese día (efectivo, cheque y transferencia).
int totalSobres(DateTime fecha) {
  var t = 0;
  for (final i in almacen.libro.ingresos) {
    final metodoContado =
        i.metodo == 'Efectivo' || i.metodo == 'Cheque' || i.metodo == 'Transferencia';
    if (metodoContado && fechaIso(i.fecha) == fechaIso(fecha)) t += i.monto;
  }
  return t;
}

class PantallaConteos extends StatelessWidget {
  const PantallaConteos({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: almacen,
      builder: (context, _) {
        final lista = [...almacen.libro.conteos]..sort((a, b) => b.fecha.compareTo(a.fecha));
        return Scaffold(
          appBar: AppBar(title: const Text('Conteo del sábado')),
          body: ListView(
            children: [
              for (final c in lista)
                ListTile(
                  title: Text(fechaCorta(c.fecha)),
                  subtitle: Text('Diferencia: ${rd(c.total - totalSobres(c.fecha))}'),
                  trailing: Text(rd(c.total)),
                  onTap: () => abrir(context, FormConteo(original: c)),
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => abrir(context, const FormConteo()),
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }
}

class FormConteo extends StatefulWidget {
  const FormConteo({super.key, this.original});
  final Conteo? original;
  @override
  State<FormConteo> createState() => _FormConteoState();
}

class _FormConteoState extends State<FormConteo> {
  late DateTime fecha;
  final cantidades = <int, TextEditingController>{};
  final transferencia = TextEditingController();
  final cheques = TextEditingController();

  @override
  void initState() {
    super.initState();
    final o = widget.original;
    fecha = o?.fecha ?? fechaPorDefecto();
    for (final d in denominaciones) {
      final n = o?.cantidades[d] ?? 0;
      cantidades[d] = TextEditingController(text: n == 0 ? '' : '$n');
    }
    transferencia.text = o == null ? '' : montoEditable(o.transferencia);
    cheques.text = o == null ? '' : montoEditable(o.cheques);
  }

  @override
  void dispose() {
    for (final c in cantidades.values) {
      c.dispose();
    }
    transferencia.dispose();
    cheques.dispose();
    super.dispose();
  }

  Conteo _leer() => Conteo(
        id: widget.original?.id ?? nuevoId(),
        fecha: fecha,
        cantidades: {
          for (final e in cantidades.entries) e.key: int.tryParse(e.value.text.trim()) ?? 0,
        },
        transferencia: leerMonto(transferencia.text) ?? 0,
        cheques: leerMonto(cheques.text) ?? 0,
      );

  bool _montosValidos() {
    if (montoValido(transferencia.text) && montoValido(cheques.text)) return true;
    aviso(context, avisoMonto);
    return false;
  }

  Future<void> _guardar(Conteo c) => almacen.cambiar(() {
        almacen.libro.conteos.removeWhere((x) => x.id == c.id);
        almacen.libro.conteos.add(c);
      });

  @override
  Widget build(BuildContext context) {
    final c = _leer();
    final sobres = totalSobres(fecha);
    final o = widget.original;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Conteo'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () {
              if (!_montosValidos()) return;
              generarPdf(context, 'Conteo_${fechaIso(fecha)}.pdf',
                  () => pdfConteo(almacen.datos, _leer(), totalSobres(fecha)));
            },
          ),
          if (o != null)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: () async {
                final si = await confirmar(context, 'Eliminar conteo', '¿Eliminar este conteo?');
                if (!si || !context.mounted) return;
                await almacen
                    .cambiar(() => almacen.libro.conteos.removeWhere((x) => x.id == o.id));
                if (context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CampoFecha(
              etiqueta: 'Fecha del sábado',
              valor: fecha,
              alCambiar: (v) => setState(() => fecha = v ?? fecha)),
          for (final d in denominaciones)
            Campo('Cantidad de RD\$ $d', cantidades[d]!,
                numero: true, alCambiar: (_) => setState(() {})),
          Campo('Transferencias (monto)', transferencia,
              numero: true, alCambiar: (_) => setState(() {})),
          Campo('Cheques (monto)', cheques, numero: true, alCambiar: (_) => setState(() {})),
          Rejilla([
            Dato('Efectivo', rd(c.efectivo)),
            Dato('Total contado', rd(c.total)),
            Dato('Según sobres', rd(sobres)),
            Dato('Diferencia', rd(c.total - sobres),
                color: c.total == sobres ? Colors.green.shade700 : Colors.red),
          ]),
          FilledButton(
            onPressed: () async {
              if (!_montosValidos()) return;
              await _guardar(_leer());
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
