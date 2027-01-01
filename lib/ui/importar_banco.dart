import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../extracto_banco.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import 'adaptable.dart';
import 'comunes.dart';

/// Elige un CSV y abre la revisión. Nada cambia en el libro hasta confirmar.
Future<void> importarEstadoDeCuenta(BuildContext context, String cuentaId) async {
  try {
    final archivo = await elegirArchivo(maximo: 5000000);
    if (archivo == null || !context.mounted) return;
    final filas = leerCsv(archivo.bytes);
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => PantallaImportarBanco(cuentaId, filas)),
    );
  } catch (e) {
    if (context.mounted) aviso(context, tr('No se pudo leer el archivo. {0}', [mensajeError(e)]));
  }
}

class PantallaImportarBanco extends StatefulWidget {
  const PantallaImportarBanco(this.cuentaId, this.filas, {super.key});
  final String cuentaId;
  final List<List<String>> filas;
  @override
  State<PantallaImportarBanco> createState() => _PantallaImportarBancoState();
}

class _PantallaImportarBancoState extends State<PantallaImportarBanco> {
  late final formato = Formato.detectar(widget.filas);
  late final bool _detectado = formato.completo;
  Extraccion extraccion = Extraccion();
  Propuesta propuesta = Propuesta();
  final elegidas = <Coincidencia>{};
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _calcular();
  }

  void _calcular() {
    extraccion = formato.completo ? extraer(widget.filas, formato) : Extraccion();
    propuesta = proponer(Calculo(almacen.libro), widget.cuentaId, extraccion.lineas);
    elegidas
      ..clear()
      ..addAll(propuesta.coincidencias.where((c) => c.segura));
  }

  Future<void> _aplicar() async {
    if (_guardando) return;
    setState(() => _guardando = true);
    final total = elegidas.length;
    final guardado = await guardarCambio(
      context,
      () => conciliar(Calculo(almacen.libro), widget.cuentaId, elegidas),
    );
    if (!mounted) return;
    if (!guardado) {
      setState(() => _guardando = false);
      return;
    }
    aviso(context, total == 1 ? tr('1 movimiento conciliado') : tr('{0} movimientos conciliados', [total]));
    Navigator.pop(context);
  }

  Widget _columnas() {
    final titulos = formato.encabezado >= 0 ? widget.filas[formato.encabezado] : const <String>[];
    var ancho = 0;
    for (final f in widget.filas) {
      if (f.length > ancho) ancho = f.length;
    }
    String ejemplo(int i) {
      for (final f in widget.filas.skip(formato.encabezado + 1)) {
        if (i < f.length && f[i].isNotEmpty) return f[i];
      }
      return tr('vacía');
    }

    return ExpansionTile(
      title: Text(tr('Columnas del archivo')),
      subtitle: Text(
        _detectado ? tr('Detectadas. Revíselas si algo no cuadra.') : tr('Indique qué contiene cada columna.'),
      ),
      initiallyExpanded: !_detectado,
      childrenPadding: const EdgeInsets.only(top: 12),
      children: [
        for (final c in Columna.values)
          Selector(
            etiqueta: trDato(c.titulo),
            valor: '${formato.columnas[c] ?? ''}',
            opciones: {
              '': tr('No aparece'),
              for (var i = 0; i < ancho; i++)
                '$i':
                    '${i < titulos.length && titulos[i].isNotEmpty ? titulos[i] : tr('Columna {0}', [i + 1])} (${ejemplo(i)})',
            },
            alCambiar: (v) => setState(() {
              if (v.isEmpty) {
                formato.columnas.remove(c);
              } else {
                formato.columnas[c] = int.parse(v);
              }
              _calcular();
            }),
          ),
      ],
    );
  }

  Widget _opcion(Coincidencia c) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    value: elegidas.contains(c),
    onChanged: (v) => setState(() => v == true ? elegidas.add(c) : elegidas.remove(c)),
    title: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text('${fechaCorta(c.linea.fecha)}, ${c.linea.descripcion}')),
        const SizedBox(width: 8),
        Text(rd(c.linea.monto)),
      ],
    ),
    subtitle: Text(
      [
        for (final p in c.partidas) '${fechaCorta(p.fecha)}, ${p.descripcion.trim()}',
        if (c.sinImpuesto) tr('El banco no incluye aquí el impuesto. Búsquelo en otra línea.'),
      ].join('\n'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final titulo = Theme.of(context).textTheme.titleMedium;
    final seguras = propuesta.coincidencias.where((c) => c.segura).toList();
    final dudosas = propuesta.coincidencias.where((c) => !c.segura).toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr('Importar a {0}', [almacen.libro.nombreCuenta(widget.cuentaId)]))),
      body: ListView(
        padding: margen(context, arriba: 16, abajo: 16),
        children: [
          _columnas(),
          const SizedBox(height: 12),
          if (!formato.completo)
            Text(tr('Elija la fecha y el monto, o la fecha, el débito y el crédito.'))
          else ...[
            Text(
              [
                tr('{0} movimientos leídos.', [extraccion.lineas.length]),
                if (propuesta.yaConciliadas > 0) tr('{0} ya estaban conciliados.', [propuesta.yaConciliadas]),
                if (propuesta.otroAnio > 0) tr('{0} son de otro año y no se usan.', [propuesta.otroAnio]),
                if (extraccion.ilegibles.isNotEmpty)
                  tr('Filas sin fecha o monto claro: {0}'
                      '{1}. Suelen ser títulos o saldos.', [extraccion.ilegibles.take(12).join(', '), extraccion.ilegibles.length > 12 ? '…' : '']),
              ].join(' '),
            ),
            if (seguras.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(tr('Coincidencias claras ({0})', [seguras.length]), style: titulo),
              for (final c in seguras) _opcion(c),
            ],
            if (dudosas.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(tr('Por revisar ({0})', [dudosas.length]), style: titulo),
              Text(tr('Coincide el monto, pero hay otra opción igual o las fechas están lejos.')),
              for (final c in dudosas) _opcion(c),
            ],
            if (propuesta.sinRegistro.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(tr('En el banco, sin registro en la app ({0})', [propuesta.sinRegistro.length]), style: titulo),
              Text(tr('Anote en Registros las comisiones, los impuestos y los intereses que falten.')),
              for (final l in propuesta.sinRegistro)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.descripcion.isEmpty ? tr('Sin descripción') : l.descripcion),
                  subtitle: Text('${fechaCorta(l.fecha)} ${l.referencia}'),
                  trailing: Text(rd(l.monto)),
                ),
            ],
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: margen(context, lado: 12, arriba: 12, abajo: 12),
          child: FilledButton(
            onPressed: elegidas.isEmpty || _guardando ? null : _aplicar,
            child: Text(tr('Conciliar {0} seleccionados', [elegidas.length])),
          ),
        ),
      ),
    );
  }
}
