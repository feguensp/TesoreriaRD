// Informes y recibos en PDF.
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'aportantes.dart';
import 'contabilidad.dart';
import 'formato.dart';
import 'gestion.dart';
import 'modelos.dart';

const ceroTabularInter = 1359;

/// Inter con cifras del mismo ancho: el paquete pdf no aplica la función «tnum» de la fuente,
/// así que se apunta cada cifra a su glifo tabular. Son consecutivos en Inter 4.1.
class _Inter extends pw.TtfFont {
  _Inter(super.data);

  @override
  PdfFont buildFont(PdfDocument pdfDocument) {
    final fuente = super.buildFont(pdfDocument) as PdfTtfFont;
    for (var i = 0; i < 10; i++) {
      fuente.font.charToGlyphIndexMap[0x30 + i] = ceroTabularInter + i;
    }
    return fuente;
  }
}

ByteData? _regular, _negrita;
Set<int> _disponibles = const {};

Future<void> _cargarFuentes() async {
  if (_disponibles.isNotEmpty) return;
  _regular = await rootBundle.load('assets/fonts/Inter-Regular.ttf');
  _negrita = await rootBundle.load('assets/fonts/Inter-Bold.ttf');
  _disponibles = TtfParser(_regular!).charToGlyphIndexMap.keys.toSet();
}

pw.Document _nuevo() => pw.Document(
  theme: pw.ThemeData.withFont(base: _Inter(_regular!), bold: _Inter(_negrita!)),
);

/// Lo que la fuente no tiene, como un emoji, se marca con «?».
String _t(String s) => String.fromCharCodes(
  s.runes.map((c) => c == 10 || _disponibles.contains(c) ? c : 63),
);

pw.Widget _encabezado(Datos d, String titulo, String sub) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(_t('Iglesia Adventista del Séptimo Día ${d.iglesia}'),
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.Text(_t('Distrito ${d.distrito} - ${d.asociacion}'), style: const pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 6),
        pw.Text(_t(titulo), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.Text(_t(sub), style: const pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 10),
      ],
    );

pw.Widget _seccion(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
      child: pw.Text(_t(t), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
    );

/// [numericas] indica a partir de qué columna se alinea a la derecha.
pw.Widget _tabla(List<String> cab, List<List<String>> filas, {int numericas = 1}) {
  if (filas.isEmpty) {
    return pw.Text('Sin registros.', style: const pw.TextStyle(fontSize: 9));
  }
  return pw.TableHelper.fromTextArray(
    headers: cab.map(_t).toList(),
    data: filas.map((f) => f.map(_t).toList()).toList(),
    headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
    cellStyle: const pw.TextStyle(fontSize: 8),
    headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
    cellAlignments: {
      for (var i = 0; i < cab.length; i++)
        i: i >= numericas ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
    },
  );
}

pw.Widget _firmas(List<String> nombres) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 40),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          for (final n in nombres)
            pw.Column(children: [
              pw.Container(width: 140, height: 0.5, color: PdfColors.black),
              pw.SizedBox(height: 3),
              pw.Text(_t(n), style: const pw.TextStyle(fontSize: 9)),
            ]),
        ],
      ),
    );

Future<Uint8List> _documento(List<pw.Widget> contenido, {bool horizontal = false}) {
  final doc = _nuevo();
  doc.addPage(pw.MultiPage(
    pageFormat: horizontal ? PdfPageFormat.letter.landscape : PdfPageFormat.letter,
    margin: const pw.EdgeInsets.all(32),
    maxPages: 1000,
    footer: (c) => pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text(_t('Página ${c.pageNumber} de ${c.pagesCount}'),
          style: const pw.TextStyle(fontSize: 8)),
    ),
    build: (c) => contenido,
  ));
  return doc.save();
}

const _firmasInforme = ['Tesorero(a)', 'Anciano', 'Pastor'];

Future<Uint8List> pdfInformeMensual(Datos d, int mes) async {
  await _cargarFuentes();
  final l = d.libro;
  final calc = Calculo(l);
  final r = calc.resumen(mes);
  return _documento([
    _encabezado(d, 'Informe mensual de tesorería', periodo(mes, l.anio)),
    _seccion('Resumen acumulado a la fecha'),
    _tabla(['Concepto', 'Monto'], [
      ['Ingresos', rd(r.ingresos)],
      ['Gastos de la iglesia (con impuestos)', rd(r.gastosIglesia)],
      ['Remesado al campo', rd(r.remesado)],
      ['Pendiente por remitir', rd(r.pendiente)],
      ['Fondos de la iglesia', rd(r.fondos)],
      ['Dinero en caja y bancos', rd(r.dinero)],
      ['Balance', r.cuadrado ? 'CUADRADO' : 'DESCUADRADO'],
    ]),
    _seccion('Ingresos del mes'),
    _tabla(['Concepto', 'Monto'], [
      for (final e in calc.ingresosPorConcepto(mes, mes).entries)
        [l.nombreConcepto(e.key), rd(e.value)],
      ['TOTAL', rd(calc.ingresosDelMes(mes))],
    ]),
    _seccion('Egresos del mes'),
    _tabla(['Categoría', 'Monto'], [
      for (final e in calc.egresosPorCategoria(mes, mes).entries)
        [l.nombreCategoria(e.key), rd(e.value)],
      ['TOTAL', rd(calc.egresosDelMes(mes))],
    ]),
    _seccion('Saldos por cuenta'),
    _tabla(['Cuenta', 'Saldo'], [
      for (final c in l.cuentas) [c.nombre, rd(calc.saldoCuenta(c.id, mes))],
    ]),
    _seccion('Fondos por departamento'),
    _tabla(['Departamento', 'Disponible', 'Gastos', 'Saldo'], [
      for (final s in calc.departamentos(mes))
        [s.depto.nombre, rd(s.disponible), rd(s.gastos), rd(s.saldo)],
    ]),
    _firmas(_firmasInforme),
  ]);
}

Future<Uint8List> pdfRemesa(Datos d, int mes) async {
  await _cargarFuentes();
  final l = d.libro;
  final calc = Calculo(l);
  final r = calc.remesa(mes);
  final detalle = <List<String>>[];
  for (final c in l.conceptos) {
    var campo = 0, mundial = 0, radio = 0;
    for (final i in l.ingresos) {
      if (i.conceptoId != c.id || i.fecha.year != l.anio || i.fecha.month != mes) continue;
      final p = calc.reparto(i);
      campo += p.campo;
      mundial += p.mundial;
      radio += p.radio;
    }
    if (campo + mundial + radio != 0) {
      detalle.add([c.nombre, rd(campo), rd(mundial), rd(radio), rd(campo + mundial + radio)]);
    }
  }
  return _documento([
    _encabezado(d, 'Remesa a la Asociación/Misión', periodo(mes, l.anio)),
    _tabla(['Renglón', 'Monto'], [
      ['Diezmos', rd(r.diezmos)],
      ['Ofrendas para el campo', rd(r.ofrendasCampo)],
      ['Misión Mundial', rd(r.mundial)],
      ['Radio Amanecer', rd(r.radio)],
      ['TOTAL DEL MES', rd(r.total)],
      ['Remitido en el mes', rd(r.remitido)],
      ['Pendiente acumulado', rd(r.pendienteAcumulado)],
    ]),
    _seccion('Detalle por concepto'),
    _tabla(['Concepto', 'Asoc./Misión', 'Misión Mundial', 'Radio Amanecer', 'Total'], detalle),
    _firmas(_firmasInforme),
  ]);
}

Future<Uint8List> pdfMovimientos(Datos d, int mes) async {
  await _cargarFuentes();
  final l = d.libro;
  final calc = Calculo(l);
  bool delMes(DateTime f) => f.year == l.anio && f.month == mes;
  final ing = l.ingresos.where((i) => delMes(i.fecha)).toList()
    ..sort((a, b) => a.fecha.compareTo(b.fecha));
  final egr = l.egresos.where((e) => delMes(e.fecha)).toList()
    ..sort((a, b) => a.fecha.compareTo(b.fecha));
  return _documento([
    _encabezado(d, 'Movimientos del mes', periodo(mes, l.anio)),
    _seccion('Ingresos'),
    _tabla(['Fecha', 'Recibo', 'Aportante', 'Concepto', 'Cuenta', 'Monto'], [
      for (final i in ing)
        [
          fechaCorta(i.fecha), i.recibo, i.aportante, l.nombreConcepto(i.conceptoId),
          l.nombreCuenta(i.cuentaId), rd(i.monto),
        ],
    ], numericas: 5),
    _seccion('Egresos'),
    _tabla(['Fecha', 'Comp.', 'Beneficiario', 'Categoría', 'Departamento', 'Impuesto', 'Total'], [
      for (final e in egr)
        [
          fechaCorta(e.fecha), e.comprobante, e.beneficiario, l.nombreCategoria(e.categoriaId),
          calc.esRemesa(e) ? '' : l.nombreDepto(calc.deptoDeEgreso(e)),
          rd(calc.impuesto(e)), rd(calc.total(e)),
        ],
    ], numericas: 5),
    _seccion('Traslados entre departamentos'),
    _tabla(['Fecha', 'Desde', 'Hacia', 'Motivo', 'Monto'], [
      for (final t in l.trasladosDepto.where((t) => delMes(t.fecha)))
        [fechaCorta(t.fecha), l.nombreDepto(t.desdeId), l.nombreDepto(t.haciaId), t.motivo, rd(t.monto)],
    ], numericas: 4),
    _seccion('Traslados entre cuentas'),
    _tabla(['Fecha', 'Sale de', 'Entra a', 'Referencia', 'Monto'], [
      for (final t in l.trasladosCuenta.where((t) => delMes(t.fecha)))
        [fechaCorta(t.fecha), l.nombreCuenta(t.desdeId), l.nombreCuenta(t.haciaId), t.referencia, rd(t.monto)],
    ], numericas: 4),
  ], horizontal: true);
}

Future<Uint8List> pdfDepartamentos(Datos d, int mes) async {
  await _cargarFuentes();
  final calc = Calculo(d.libro);
  return _documento([
    _encabezado(d, 'Balance por departamento', 'Acumulado a ${periodo(mes, d.libro.anio)}'),
    _tabla(
      ['Departamento', 'Inicial', 'Asignado', 'Designado', 'Traslados', 'Gastos', 'Saldo', 'Estado'],
      [
        for (final s in calc.departamentos(mes))
          [
            s.depto.nombre, rd(s.depto.inicial), rd(s.asignado), rd(s.designado),
            rd(s.trasladosNetos), rd(s.gastos), rd(s.saldo), s.estado,
          ],
      ],
    ),
    _firmas(_firmasInforme),
  ], horizontal: true);
}

Future<Uint8List> pdfResumenAnual(Datos d) async {
  await _cargarFuentes();
  final l = d.libro;
  final calc = Calculo(l);
  return _documento([
    _encabezado(d, 'Resumen anual', 'Año ${l.anio}'),
    _seccion('Por mes'),
    _tabla(['Mes', 'Ingresos', 'Egresos', 'Remitido', 'Pendiente', 'Dinero al cierre'], [
      for (var m = 1; m <= 12; m++)
        [
          meses[m - 1], rd(calc.ingresosDelMes(m)), rd(calc.egresosDelMes(m)),
          rd(calc.remesa(m).remitido), rd(calc.pendiente(m)), rd(calc.totalDinero(m)),
        ],
    ]),
    _seccion('Ingresos por concepto'),
    _tabla(['Concepto', 'Monto'], [
      for (final e in calc.ingresosPorConcepto(1, 12).entries)
        [l.nombreConcepto(e.key), rd(e.value)],
    ]),
    _seccion('Egresos por categoría'),
    _tabla(['Categoría', 'Monto'], [
      for (final e in calc.egresosPorCategoria(1, 12).entries)
        [l.nombreCategoria(e.key), rd(e.value)],
    ]),
    _seccion('Gastos por departamento'),
    _tabla(['Departamento', 'Monto'], [
      for (final e in calc.gastosPorDepto(1, 12).entries) [l.nombreDepto(e.key), rd(e.value)],
    ]),
    _firmas(_firmasInforme),
  ]);
}

Future<Uint8List> pdfConciliacion(Datos d, String cuentaId, int mes) async {
  await _cargarFuentes();
  final l = d.libro;
  final c = Calculo(l).conciliacion(cuentaId, mes);
  String o(int? v) => v == null ? '-' : rd(v);
  return _documento([
    _encabezado(d, 'Conciliación bancaria - ${l.nombreCuenta(cuentaId)}', periodo(mes, l.anio)),
    _tabla(['Renglón', 'Monto'], [
      ['Saldo según estado de cuenta', o(c.estadoCuenta)],
      ['(+) Depósitos en tránsito', rd(c.depositos)],
      ['(-) Pagos en tránsito', rd(c.pagos)],
      ['(+/-) Ajustes', rd(c.ajuste)],
      ['Saldo bancario conciliado', o(c.conciliado)],
      ['Saldo según libros', rd(c.libros)],
      ['Diferencia', o(c.diferencia)],
      ['Estado', c.estado],
    ]),
    _seccion('Partidas en tránsito'),
    _tabla(['Fecha', 'Descripción', 'Monto'], [
      for (final p in c.partidas) [fechaCorta(p.fecha), p.descripcion, rd(p.monto)],
    ], numericas: 2),
    _firmas(_firmasInforme),
  ]);
}

Future<Uint8List> pdfConteo(Datos d, Conteo c, int sobres) async {
  await _cargarFuentes();
  return _documento([
    _encabezado(d, 'Conteo de diezmos y ofrendas del sábado', fechaCorta(c.fecha)),
    _tabla(['Denominación', 'Cantidad', 'Importe'], [
      for (final n in denominaciones)
        ['$n', '${c.cantidades[n] ?? 0}', rd(n * 100 * (c.cantidades[n] ?? 0))],
    ]),
    pw.SizedBox(height: 8),
    _tabla(['Renglón', 'Monto'], [
      ['Total efectivo', rd(c.efectivo)],
      ['Transferencias', rd(c.transferencia)],
      ['Cheques', rd(c.cheques)],
      ['TOTAL CONTADO', rd(c.total)],
      ['Total según sobres registrados', rd(sobres)],
      ['Diferencia', rd(c.total - sobres)],
    ]),
    _firmas(['Tesorero(a)', 'Diácono / Testigo 1', 'Anciano / Testigo 2']),
  ]);
}

/// Comprobante de aporte (una o varias líneas del mismo sobre).
Future<Uint8List> pdfRecibo(Datos d, List<Ingreso> lineas) async {
  await _cargarFuentes();
  final l = d.libro;
  final primero = lineas.first;
  final total = lineas.fold<int>(0, (a, i) => a + i.monto);
  final doc = _nuevo();
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a5,
    margin: const pw.EdgeInsets.all(24),
    build: (c) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _encabezado(d, 'Comprobante de aporte No. ${primero.recibo.isEmpty ? '-' : primero.recibo}',
            'Fecha: ${fechaCorta(primero.fecha)}'),
        pw.Text(_t('Recibimos de: ${primero.aportante.isEmpty ? 'Anónimo' : primero.aportante}'),
            style: const pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 8),
        _tabla(['Concepto', 'Monto'], [
          for (final i in lineas) [l.nombreConcepto(i.conceptoId), rd(i.monto)],
          ['TOTAL', rd(total)],
        ]),
        pw.SizedBox(height: 8),
        pw.Text(_t('Forma de pago: ${primero.metodo}'), style: const pw.TextStyle(fontSize: 9)),
        _firmas(['Tesorero(a): ${d.tesorero}']),
        pw.SizedBox(height: 12),
        pw.Text(_t('Que Dios bendiga su fidelidad. Malaquías 3:10'),
            style: const pw.TextStyle(fontSize: 9)),
      ],
    ),
  ));
  return doc.save();
}

Future<Uint8List> pdfEstadoIndividual(Datos d, String codigo, int desde, int hasta) async {
  await _cargarFuentes();
  final filas = d.estado(codigo, desde, hasta);
  final nombre = d.nombreDeEstado(codigo, filas);
  final total = filas.fold<int>(0, (n, i) => n + i.monto);
  return _documento([
    _encabezado(d, 'Estado individual de aportes',
        '${meses[desde - 1]} - ${meses[hasta - 1]} de ${d.activo}'),
    _seccion('$nombre · $codigo'),
    _tabla(['Fecha', 'Recibo', 'Concepto', 'Monto'],
        [for (final i in filas)
          [fechaCorta(i.fecha), i.recibo, d.libro.nombreConcepto(i.conceptoId), rd(i.monto)]],
        numericas: 3),
    _seccion('Total de aportes: ${rd(total)}'),
  ]);
}
