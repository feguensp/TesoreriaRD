// Cierre del mes en cinco pasos. Los pasos avisan; solo el descuadre impide cerrar.
import 'dart:convert';

import 'package:flutter/material.dart';

import '../agenda.dart';
import '../almacen.dart';
import '../animaciones.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../modelos.dart';
import '../pdf.dart';
import '../permisos.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'conciliacion.dart';
import 'formularios.dart';
import 'gestion_local.dart';
import 'iconos.dart';
import 'importar_banco.dart';
import 'navegacion.dart';
import 'vista_informe.dart';

class PasoCierre {
  const PasoCierre(this.titulo, this.nota, this.hecho, this.sigue);
  final String titulo;
  final String nota;
  final bool hecho;

  /// Lo que se dice en la tarjeta de Informes cuando es el siguiente paso.
  final String sigue;
}

/// Sábados del mes que ya pasaron.
List<DateTime> sabados(int anio, int mes, DateTime hoy) => [
  for (var f = DateTime(anio, mes); f.month == mes; f = mover(f, 1))
    if (f.weekday == DateTime.saturday && !f.isAfter(hoy)) f,
];

bool _listo(Conciliacion c) =>
    c.estado == 'CONCILIADO' || (c.estadoCuenta == null && c.libros == 0 && c.partidas.isEmpty);

List<PasoCierre> pasosDelCierre(Datos d, int mes, {DateTime? hoy}) {
  final l = d.libro;
  final calc = Calculo(l);
  final dias = sabados(d.activo, mes, dia(hoy ?? DateTime.now()));
  final sinContar = dias.where((f) => !l.conteos.any((c) => fechaIso(c.fecha) == fechaIso(f)));
  final lotes = {for (final r in d.delAnio('Lote')) r['conteo']};
  final sinCuadrar = l.conteos.where((c) => c.fecha.month == mes && !lotes.contains(c.id)).length;

  final bancos = [
    for (final c in l.cuentas)
      if (c.esBanco && !_listo(calc.conciliacion(c.id, mes))) c.rotulo,
  ];

  final inicios = {for (final r in d.delAnio('Cotejo')) DateTime.parse(r['inicio'])};
  final sinCotejar = dias.where(
    (f) => !inicios.any((i) => !f.isBefore(i) && f.isBefore(mover(i, 7))),
  );

  final r = calc.remesa(mes);
  final antes = r.pendienteAcumulado - r.total + r.remitido;
  final cerrado = d.cerrado(periodoId(d.activo, mes));
  return [
    PasoCierre(
      tr('Contar los cultos'),
      sinContar.isNotEmpty
          ? tr('Falta contar el {0}.', [enumerar(sinContar.map((f) => '${f.day}'))])
          : sinCuadrar > 0
          ? tr('{0} {1} sin cuadrar con los sobres.', [sinCuadrar, sinCuadrar == 1 ? tr('conteo está') : tr('conteos están')])
          : dias.isEmpty
          ? tr('Todavía no hay sábados en este mes.')
          : tr('Los sábados están contados y cuadrados.'),
      dias.isNotEmpty && sinContar.isEmpty && sinCuadrar == 0,
      tr('contar los cultos'),
    ),
    PasoCierre(
      tr('Conciliar los bancos'),
      bancos.isEmpty
          ? tr('Todos los bancos están conciliados.')
          : tr('Falta conciliar {0}.', [enumerar(bancos)]),
      bancos.isEmpty,
      bancos.isEmpty ? '' : tr('conciliar {0}', [bancos.first]),
    ),
    PasoCierre(
      tr('Cotejar con el campo'),
      sinCotejar.isEmpty && dias.isNotEmpty
          ? tr('Las semanas del mes están cotejadas.')
          : tr('Compare los totales por semana con los que tiene el campo.'),
      dias.isNotEmpty && sinCotejar.isEmpty,
      tr('cotejar con el campo'),
    ),
    PasoCierre(
      tr('Enviar la remesa'),
      r.pendienteAcumulado <= 0
          ? tr('No queda nada por enviar.')
          : '${rd(r.pendienteAcumulado)}.'
                '${antes > 0 && mes > 1 ? tr(' Incluye {0} de antes de {1}.', [cifra(antes), mesEnFrase(mes)]) : ''}',
      r.pendienteAcumulado <= 0,
      tr('enviar la remesa'),
    ),
    PasoCierre(
      tr('Revisar el informe y cerrar'),
      cerrado ? tr('El mes está cerrado.') : tr('Lo firman el tesorero y el primer anciano. Puede pedir otra firma.'),
      cerrado,
      tr('revisar el informe y cerrar'),
    ),
  ];
}

class PantallaCierre extends StatefulWidget {
  const PantallaCierre({super.key});
  @override
  State<PantallaCierre> createState() => _PantallaCierreState();
}

class _PantallaCierreState extends State<PantallaCierre> {
  int? _abierto;
  Firmas _firmas = const Firmas();
  bool _ocupado = false;

  Future<void> _ejecutar(Future<void> Function() tarea) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    await intentar(context, tarea);
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _cerrar() => _ejecutar(() async {
    final d = almacen.datos;
    final mes = almacen.mes;
    final faltan = pasosDelCierre(d, mes).take(4).where((p) => !p.hecho).length;
    final tareas = d
        .agenda(DateTime(d.activo, mes + 1, 0))
        .where((c) => c.vence.year == d.activo)
        .length;
    if (!await confirmar(
      context,
      tr('Cerrar {0}', [mesEnFrase(mes)]),
      [
        if (faltan > 0) tr('Quedan {0} pasos sin completar.', [faltan]),
        if (tareas > 0) tr('Actividades pendientes en la agenda: {0}.', [tareas]),
        tr('Se guardará una copia del informe mensual.'),
      ].join(' '),
      boton: tr('Cerrar el mes'),
    )) {
      return;
    }
    final pdf = await pdfInformeMensual(d, mes, firmas: _firmas, logo: almacen.logo);
    await almacen.operar((x, u) => x.cierre(u, mes, informe: base64Encode(pdf)));
  });

  Future<void> _reabrir() => _ejecutar(() async {
    final mes = almacen.mes;
    final v = await pedir(context, tr('Reabrir {0}', [mesEnFrase(mes)]), {
      'Motivo': null,
    }, boton: tr('Reabrir'));
    if (v != null) await almacen.operar((x, u) => x.cierre(u, mes, motivo: v['Motivo']!));
  });

  List<Widget> _acciones(int n) {
    final d = almacen.datos;
    final mes = almacen.mes;
    final calc = Calculo(d.libro);
    switch (n) {
      case 0:
        return [
          FilledButton(
            onPressed: () => irAlLibro(context, VistaLibro.cultos),
            child: Text(tr('Ver los cultos')),
          ),
        ];
      case 1:
        final bancos = [
          for (final c in d.libro.cuentas)
            if (c.esBanco) (c, calc.conciliacion(c.id, mes)),
        ];
        return [
          for (final (c, x) in bancos)
            Renglon(
              c.rotulo,
              nota: _listo(x)
                  ? tr('Listo')
                  : x.partidas.isEmpty
                  ? tr('Anote el saldo del estado de cuenta')
                  : tr('{0} {1} sin marcar', [x.partidas.length, x.partidas.length == 1 ? tr('partida') : tr('partidas')]),
              cola: _listo(x) ? const Icono(Iconos.listo, tamano: 20) : null,
              alTocar: () => abrir(context, PantallaConciliacion(cuentaId: c.id)),
            ),
          if (almacen.puede(Permiso.registrar))
          for (final (c, _) in bancos.where((b) => !_listo(b.$2)).take(1))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.icon(
                onPressed: () => importarEstadoDeCuenta(context, c.id),
                icon: const Icono(Iconos.subir, tamano: 20),
                label: Text(tr('Importar estado de {0}', [c.rotulo]), textAlign: TextAlign.center),
              ),
            ),
        ];
      case 2:
        return [
          FilledButton(
            onPressed: () => abrir(context, const GestionLocal(Seccion.cotejo)),
            child: Text(tr('Cotejar las semanas')),
          ),
        ];
      case 3:
        return [
          if (almacen.puede(Permiso.registrar)) ...[
            FilledButton(
              onPressed: () => abrir(context, const FormEgreso(remesa: true)),
              child: Text(tr('Registrar el pago')),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton(
            onPressed: () => abrir(context, const GestionLocal(Seccion.remesas)),
            child: Text(tr('Pagos y acuses del campo')),
          ),
        ];
      default:
        return [
          if (almacen.puede(Permiso.cerrar))
            SelectorFirmas(_firmas, (f) => setState(() => _firmas = f)),
          OutlinedButton(
            onPressed: () => abrir(context, VistaInforme.mensual(mes)),
            child: Text(tr('Revisar el informe')),
          ),
          const SizedBox(height: 8),
          if (almacen.puede(Permiso.cerrar))
            FilledButton(
              onPressed: _ocupado ? null : _cerrar,
              child: Text(tr('Cerrar {0}', [mesEnFrase(mes)])),
            )
          else
            Text(tr('Solo el tesorero puede cerrar o reabrir el mes.')),
        ];
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final d = almacen.datos;
      final mes = almacen.mes;
      final nombre = mesEnFrase(mes);
      final p = periodoId(d.activo, mes);
      final cerrado = d.cerrado(p);
      final pasos = pasosDelCierre(d, mes);
      final siguiente = pasos.indexWhere((x) => !x.hecho);
      final abierto = _abierto ?? siguiente;
      final eventos = d.tipo('Cierre').where((r) => r['periodo'] == p).toList().reversed;
      return Scaffold(
        appBar: AppBar(
          title: Text(cerrado ? tr('Cierre de {0}', [nombre]) : tr('Cerrar {0}', [nombre])),
          actions: const [SelectorMes(), SizedBox(width: 12)],
        ),
        body: ListView(
          padding: margen(context),
          children: [
            if (_ocupado) const LinearProgressIndicator(),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
              child: Text(
                cerrado
                    ? tr('El mes está cerrado. Para cambiar un registro de {0} o de un mes anterior, reábralo primero.', [nombre])
                    : tr('Al terminar, nadie podrá cambiar los registros de {0} sin reabrir el mes.', [nombre]),
              ),
            ),
            if (cerrado && almacen.puede(Permiso.cerrar))
              OutlinedButton(
                onPressed: _ocupado ? null : _reabrir,
                child: Text(tr('Reabrir {0}', [nombre])),
              ),
            if (!cerrado)
              for (final (i, paso) in pasos.indexed)
                _Paso(
                  numero: i + 1,
                  paso: paso,
                  ultimo: i == pasos.length - 1,
                  abierto: i == abierto,
                  alTocar: () => setState(() => _abierto = i == abierto ? -1 : i),
                  acciones: i == abierto ? _acciones(i) : const [],
                ),
            if (eventos.isNotEmpty) ...[
              Titulo(tr('Historial de este mes')),
              Grupo([
                for (final r in eventos)
                  Renglon(
                    r['cerrado'] ? tr('Informe archivado') : tr('Mes reabierto'),
                    icono: r['cerrado'] ? Iconos.pdf : Iconos.deshacer,
                    nota: [
                      if (!r['cerrado']) r['motivo'],
                      '${r['usuario']}, ${fechaCorta(DateTime.parse(r['instante']))}',
                    ].join('. '),
                    alTocar: r['cerrado']
                        ? () => _ejecutar(() async {
                            final bytes = await almacen.adjunto(r['informe']);
                            if (!context.mounted) return;
                            await entregarArchivo(
                              context,
                              'Cierre_${p}_${r['id']}.pdf',
                              bytes,
                              mimePdf,
                            );
                          })
                        : null,
                  ),
              ]),
            ],
          ],
        ),
      );
    },
  );
}

class _Paso extends StatelessWidget {
  const _Paso({
    required this.numero,
    required this.paso,
    required this.ultimo,
    required this.abierto,
    required this.alTocar,
    required this.acciones,
  });
  final int numero;
  final PasoCierre paso;
  final bool ultimo;
  final bool abierto;
  final VoidCallback alTocar;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final m = Marca.de(context);
    final principal = tema.colorScheme.primary;
    final texto = Semantics(
      button: true,
      expanded: abierto,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                paso.titulo,
                semanticsLabel:
                    tr('Paso {0}. {1}. {2}', [numero, paso.titulo, paso.hecho ? tr('Listo') : tr('Pendiente')]),
                style: tema.textTheme.titleMedium?.copyWith(
                  color: paso.hecho || abierto ? null : m.suave,
                ),
              ),
              Text(paso.nota, style: tema.textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    );
    return Acomodar(child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: paso.hecho ? principal : null,
                    border: Border.all(
                      color: paso.hecho || abierto ? principal : m.borde,
                      width: abierto ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: paso.hecho
                      ? Icono(Iconos.listo, tamano: 20, color: tema.colorScheme.onPrimary)
                      : Text(
                          '$numero',
                          textScaler: TextScaler.noScaling,
                          style: tema.textTheme.titleSmall,
                        ),
                ),
                if (!ultimo)
                  Expanded(
                    child: Container(width: 2, color: paso.hecho ? principal : m.linea),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: !abierto
                  ? texto
                  : Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [texto, const SizedBox(height: 8), ...acciones],
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    ));
  }
}
