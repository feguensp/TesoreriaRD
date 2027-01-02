import 'package:flutter/material.dart';

import '../almacen.dart';
import '../formato.dart';
import '../idioma.dart';
import '../permisos.dart';
import '../modelos.dart';
import '../gestion.dart';
import 'comunes.dart';
import 'iconos.dart';
import 'vista_informe.dart';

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
    testigo.text,
    transferencia.text,
    cheques.text,
    for (final c in cantidades.values) c.text,
  ];

  late DateTime fecha;
  final cantidades = <int, TextEditingController>{};
  final culto = TextEditingController();
  final testigo = TextEditingController();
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
    testigo.text = o?.testigo ?? '';
    transferencia.text = o == null ? '' : montoEditable(o.transferencia);
    cheques.text = o == null ? '' : montoEditable(o.cheques);
  }

  @override
  void dispose() {
    for (final c in cantidades.values) {
      c.dispose();
    }
    culto.dispose();
    testigo.dispose();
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
    testigo: testigo.text.trim(),
  );

  bool _montosValidos() {
    if (cantidades.values.any(
      (c) => c.text.trim().isNotEmpty && (int.tryParse(c.text.trim()) ?? -1) < 0,
    )) {
      aviso(context, tr('Use cantidades enteras no negativas'));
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
    final textos = Theme.of(context).textTheme;
    final colores = Theme.of(context).colorScheme;
    void redibujar() => setState(() {});
    return protegido(Scaffold(
      appBar: AppBar(
        title: Text(tr('Conteo del sábado')),
        actions: [
          if (!widget.auxiliar)
            IconButton(
              tooltip: tr('Informe en PDF'),
              icon: const Icono(Iconos.pdf),
              onPressed: () {
                if (!_montosValidos()) return;
                abrir(context, InformeConteo(_leer()));
              },
            ),
          if (o != null && almacen.puede(Permiso.anular))
            IconButton(
              tooltip: tr('Eliminar'),
              icon: const Icono(Iconos.eliminar),
              onPressed: () async {
                final si = await confirmar(context, tr('Eliminar conteo'), tr('¿Eliminar este conteo?'));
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
      body: CuerpoFormulario(
        permiso: widget.auxiliar ? Permiso.contar : Permiso.registrar,
        campos: [
          if (widget.auxiliar) Campo(tr('Culto'), culto),
          Pareja(
            CampoFecha(
              etiqueta: tr('Fecha del culto'),
              valor: fecha,
              alCambiar: (v) => setState(() => fecha = v ?? fecha),
            ),
            Campo(tr('Segunda persona'), testigo),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(child: Text(tr('Valor'), style: textos.bodySmall)),
                          SizedBox(
                            width: 84,
                            child: Text(
                              tr('Cantidad'),
                              textAlign: TextAlign.center,
                              style: textos.bodySmall,
                            ),
                          ),
                          Expanded(
                            child: Text(tr('Importe'), textAlign: TextAlign.end, style: textos.bodySmall),
                          ),
                        ],
                      ),
                    ),
                  ),
                  for (final d in denominaciones) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'RD\$ ${cifra(d * 100).split('.').first}',
                              style: textos.titleMedium,
                            ),
                          ),
                          CampoMonto(
                            tr('Cantidad de RD\$ {0}', [d]),
                            cantidades[d]!,
                            entero: true,
                            ancho: 84,
                            alCambiar: redibujar,
                          ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Cifra(d * 100 * (c.cantidades[d] ?? 0)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Pareja(
            Campo(tr('Transferencias'), transferencia, numero: true, alCambiar: (_) => redibujar()),
            Campo(tr('Cheques'), cheques, numero: true, alCambiar: (_) => redibujar()),
          ),
        ],
        pie: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: TotalPie(tr('Contado'), c.total)),
                const SizedBox(width: 12),
                if (!widget.auxiliar)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          tr('En sobres {0}', [cifra(sobres)]),
                          textAlign: TextAlign.end,
                          style: textos.bodySmall,
                        ),
                        Text(
                          c.total == sobres
                              ? tr('Coincide')
                              : c.total > sobres
                              ? tr('Sobran {0}', [cifra(c.total - sobres)])
                              : tr('Faltan {0}', [cifra(sobres - c.total)]),
                          textAlign: TextAlign.end,
                          style: textos.titleMedium?.copyWith(
                            color: c.total == sobres ? colores.secondary : colores.error,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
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
            child: Text(tr('Guardar conteo')),
          ),
          ],
        ),
      ),
    ));
  }
}
