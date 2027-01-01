import 'package:flutter/material.dart';

import '../almacen.dart';
import '../formato.dart';
import '../modelos.dart';
import '../gestion.dart';
import '../pdf.dart';
import 'comunes.dart';
import 'movimientos.dart';
import 'iconos.dart';

/// Total de sobres registrados ese día (efectivo, cheque y transferencia).
Ficha? loteConfirmado(String? id) =>
    almacen.datos.delAnio('Lote').where((r) => r['conteo'] == id).firstOrNull;

int totalSobres(DateTime fecha, {String? conteo}) {
  final lote = loteConfirmado(conteo);
  final asignadas = almacen.datos.asignadas;
  var t = 0;
  for (final i in almacen.libro.ingresos) {
    if (lote == null ? asignadas.contains(i.id) : !lote['lineas'].contains(i.id)) continue;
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
                  title: Text(
                    '${fechaCorta(c.fecha)} · ${loteConfirmado(c.id)?['culto'] ?? 'Sin confirmar'}',
                  ),
                  subtitle: Text('Diferencia: ${rd(c.total - totalSobres(c.fecha, conteo: c.id))}'),
                  trailing: Text(rd(c.total)),
                  onTap: () {
                    if (loteConfirmado(c.id) == null) {
                      abrir(context, FormConteo(original: c));
                    } else {
                      generarPdf(
                        context,
                        'Conteo_${c.id}.pdf',
                        () => pdfConteo(almacen.datos, c, totalSobres(c.fecha, conteo: c.id)),
                      );
                    }
                  },
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => abrir(context, const FormConteo()),
            child: const Icono(Iconos.agregar),
          ),
        );
      },
    );
  }
}

class FormConteo extends StatefulWidget {
  const FormConteo({super.key, this.original, this.auxiliar = false});
  final bool auxiliar;
  final Conteo? original;
  @override
  State<FormConteo> createState() => _FormConteoState();
}

class _FormConteoState extends State<FormConteo> with AvisaAlSalir {
  bool _guardando = false;
  @override
  bool get guardando => _guardando;
  @override
  List<Object?> get valores => [
    fecha,
    culto.text,
    transferencia.text,
    cheques.text,
    for (final c in cantidades.values) c.text,
  ];

  late DateTime fecha;
  final cantidades = <int, TextEditingController>{};
  final culto = TextEditingController();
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
    culto.dispose();
    transferencia.dispose();
    cheques.dispose();
    super.dispose();
  }

  Conteo _leer() => Conteo(
    id: widget.original?.id ?? nuevoId(),
    fecha: fecha,
    cantidades: {for (final e in cantidades.entries) e.key: int.tryParse(e.value.text.trim()) ?? 0},
    transferencia: leerMonto(transferencia.text) ?? 0,
    cheques: leerMonto(cheques.text) ?? 0,
  );

  bool _montosValidos() {
    if (cantidades.values.any(
      (c) => c.text.trim().isNotEmpty && (int.tryParse(c.text.trim()) ?? -1) < 0,
    )) {
      aviso(context, 'Use cantidades enteras no negativas');
      return false;
    }
    if (montoValido(transferencia.text) && montoValido(cheques.text)) return true;
    aviso(context, avisoMonto);
    return false;
  }

  Future<bool> _guardar(Conteo c) => guardarCambio(context, () {
    almacen.libro.conteos.removeWhere((x) => x.id == c.id);
    almacen.libro.conteos.add(c);
  });

  @override
  Widget build(BuildContext context) {
    final c = _leer();
    final sobres = widget.auxiliar ? 0 : totalSobres(fecha);
    final o = widget.original;
    return protegido(Scaffold(
      appBar: AppBar(
        title: const Text('Conteo'),
        actions: [
          if (!widget.auxiliar)
            IconButton(
              tooltip: 'Informe en PDF',
              icon: const Icono(Iconos.pdf),
              onPressed: () {
                if (!_montosValidos()) return;
                generarPdf(
                  context,
                  'Conteo_${fechaIso(fecha)}.pdf',
                  () => pdfConteo(almacen.datos, _leer(), totalSobres(fecha)),
                );
              },
            ),
          if (o != null)
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icono(Iconos.eliminar),
              onPressed: () async {
                final si = await confirmar(context, 'Eliminar conteo', '¿Eliminar este conteo?');
                if (!si || !context.mounted) return;
                final motivo = await pedirMotivo(context);
                if (motivo == null || !context.mounted) return;
                final borrado = await guardarCambio(
                  context,
                  () => almacen.libro.conteos.removeWhere((x) => x.id == o.id),
                  motivo: motivo,
                );
                if (borrado && context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.auxiliar) Campo('Culto', culto),
          CampoFecha(
            etiqueta: 'Fecha del sábado',
            valor: fecha,
            alCambiar: (v) => setState(() => fecha = v ?? fecha),
          ),
          for (final d in denominaciones)
            Campo(
              'Cantidad de RD\$ $d',
              cantidades[d]!,
              numero: true,
              alCambiar: (_) => setState(() {}),
            ),
          Campo(
            'Transferencias (monto)',
            transferencia,
            numero: true,
            alCambiar: (_) => setState(() {}),
          ),
          Campo('Cheques (monto)', cheques, numero: true, alCambiar: (_) => setState(() {})),
          Rejilla([
            Dato('Efectivo', rd(c.efectivo)),
            Dato('Total contado', rd(c.total)),
            if (!widget.auxiliar) Dato('Sin asignar del día', rd(sobres)),
            if (!widget.auxiliar)
              Dato(
                'Diferencia',
                rd(c.total - sobres),
                color: c.total == sobres ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.error,
              ),
          ]),
          FilledButton(
            onPressed: () async {
              if (_guardando || !_montosValidos()) return;
              _guardando = true;
              try {
                if (widget.auxiliar) {
                  await almacen.registrarConteo(_leer(), culto.text);
                } else if (!await _guardar(_leer())) {
                  _guardando = false;
                  return;
                }
              } catch (e) {
                _guardando = false;
                if (context.mounted) aviso(context, mensajeError(e));
                return;
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    ));
  }
}
