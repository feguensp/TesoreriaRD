// Informes y recibos en PDF.
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'aportantes.dart';
import 'contabilidad.dart';
import 'formato.dart';
import 'gestion.dart';
import 'idioma.dart';
import 'modelos.dart';

const ceroTabular = 476;

/// Archivo con cifras del mismo ancho: el paquete pdf no aplica la función «tnum» de la fuente,
/// así que se apunta cada cifra a su glifo tabular. Son consecutivos en los archivos incluidos.
class _Archivo extends pw.TtfFont {
  _Archivo(super.data);

  @override
  PdfFont buildFont(PdfDocument pdfDocument) {
    final fuente = super.buildFont(pdfDocument) as PdfTtfFont;
    for (var i = 0; i < 10; i++) {
      fuente.font.charToGlyphIndexMap[0x30 + i] = ceroTabular + i;
    }
    return fuente;
  }
}

ByteData? _regular, _negrita;
Set<int> _disponibles = const {};

Future<void> _cargarFuentes() async {
  if (_disponibles.isNotEmpty) return;
  _regular = await rootBundle.load('assets/fonts/Archivo-Regular.ttf');
  _negrita = await rootBundle.load('assets/fonts/Archivo-SemiBold.ttf');
  _disponibles = TtfParser(_regular!).charToGlyphIndexMap.keys.toSet();
}

/// Lo que la fuente no tiene, como un emoji, se marca con «?».
String _t(String s) => String.fromCharCodes(
  s.runes.map((c) => c == 10 || _disponibles.contains(c) ? c : 63),
);

const _azul = PdfColor.fromInt(0xFF13263F);
const _tinta = PdfColor.fromInt(0xFF16222F);
const _suave = PdfColor.fromInt(0xFF46535F);
const _raya = PdfColor.fromInt(0xFFCBD4DB);
const _rojo = PdfColor.fromInt(0xFF9B1C15);
const _jade = PdfColor.fromInt(0xFF2CC7A3);
const _oro = PdfColor.fromInt(0xFFFFBF47);
const _jadeGrafico = PdfColor.fromInt(0xFF0F9C7C);
const _oroGrafico = PdfColor.fromInt(0xFFE8A317);

pw.Text _texto(
  String s, {
  double tamano = 10,
  bool fuerte = false,
  PdfColor color = _tinta,
  pw.TextAlign? alinear,
}) => pw.Text(
  _t(s),
  textAlign: alinear,
  style: pw.TextStyle(
    fontSize: tamano,
    color: color,
    fontWeight: fuerte ? pw.FontWeight.bold : pw.FontWeight.normal,
  ),
);

/// Quién firma además del tesorero y el anciano, que firman siempre.
class Firmas {
  const Firmas({this.mayordomia = false, this.diacono = false});
  final bool mayordomia;
  final bool diacono;

  List<(String nombre, String cargo)> de(Datos d) => [
    (d.tesorero, tr('Tesorero(a)')),
    (d.anciano, tr('Primer anciano')),
    if (mayordomia) (d.mayordomia, tr('Dir. de Mayordomía')),
    if (diacono) (d.diacono, tr('Diácono')),
  ];
}

pw.Widget _firmas(List<(String nombre, String cargo)> firmas) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 46),
  child: pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      for (final (i, f) in firmas.indexed) ...[
        if (i > 0) pw.SizedBox(width: 20),
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.only(top: 5),
            decoration: const pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: _tinta, width: 0.75)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Sin nombre en el perfil, queda el espacio para escribirlo.
                if (f.$1.trim().isNotEmpty) _texto(f.$1, fuerte: true),
                _texto(f.$2, tamano: 9.5),
              ],
            ),
          ),
        ),
      ],
      // Una o dos firmas no se estiran a todo el ancho.
      if (firmas.length < 3) pw.Spacer(flex: 3 - firmas.length),
    ],
  ),
);

/// Una imagen dañada no debe impedir el informe: sale sin logo.
pw.ImageProvider? _imagen(Uint8List? logo) {
  if (logo == null) return null;
  try {
    return pw.MemoryImage(logo);
  } catch (_) {
    return null;
  }
}

pw.Widget _membrete(Datos d, pw.ImageProvider? logo, {double k = 1}) => pw.Container(
  padding: pw.EdgeInsets.only(bottom: 12 * k),
  margin: pw.EdgeInsets.only(bottom: 16 * k),
  decoration: const pw.BoxDecoration(
    border: pw.Border(bottom: pw.BorderSide(color: _azul, width: 1.5)),
  ),
  child: pw.Row(
    children: [
      if (logo != null)
        pw.Container(
          width: 69 * k,
          height: 69 * k,
          margin: pw.EdgeInsets.only(right: 14 * k),
          child: pw.Image(logo, fit: pw.BoxFit.cover),
        ),
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _texto(tr(nombreOficial), tamano: 12 * k, fuerte: true),
            if (d.iglesia.trim().isNotEmpty)
              _texto(d.iglesia, tamano: 20 * k, fuerte: true, color: _azul),
            pw.SizedBox(height: 2),
            if (d.ubicacion.isNotEmpty) _texto(d.ubicacion, tamano: k < 1 ? 9 : 10),
            if (d.contacto.isNotEmpty) _texto(d.contacto, tamano: k < 1 ? 9 : 10),
          ],
        ),
      ),
    ],
  ),
);

/// Encabezado de la segunda página en adelante.
pw.Widget _corto(Datos d, pw.ImageProvider? logo, String titulo) => pw.Container(
  padding: const pw.EdgeInsets.only(bottom: 8),
  margin: const pw.EdgeInsets.only(bottom: 16),
  decoration: const pw.BoxDecoration(
    border: pw.Border(bottom: pw.BorderSide(color: _azul, width: 1.5)),
  ),
  child: pw.Row(
    children: [
      if (logo != null)
        pw.Container(
          width: 26,
          height: 26,
          margin: const pw.EdgeInsets.only(right: 9),
          child: pw.Image(logo, fit: pw.BoxFit.cover),
        ),
      pw.Expanded(
        child: _texto(
          d.iglesia.trim().isEmpty ? tr(nombreOficial) : d.iglesia,
          tamano: 10.5,
          fuerte: true,
        ),
      ),
      pw.SizedBox(width: 12),
      _texto(titulo, tamano: 9.5),
    ],
  ),
);

/// Título a la izquierda y, a la derecha, la cifra que importa.
pw.Widget _titulo(String titulo, String detalle, {String? etiqueta, int? cifraClave}) =>
    pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 14),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [_texto(titulo, tamano: 16, fuerte: true), _texto(detalle, tamano: 10.5)],
            ),
          ),
          if (cifraClave != null) ...[
            pw.SizedBox(width: 16),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                _texto(etiqueta ?? ''),
                _texto('RD\$ ${cifra(cifraClave)}', tamano: 19, fuerte: true),
              ],
            ),
          ],
        ],
      ),
    );

/// Columna de una tabla: nombre, ancho relativo y si lleva números.
typedef _Col = (String, double, bool);
const _Col _rd = ('RD\$', 36, true);

/// Cada fila es una lista de textos. La última puede ser el total.
List<pw.Widget> _tabla(
  List<_Col> columnas,
  List<List<String>> filas, {
  String? titulo,
  List<String>? total,
  String? vacia,
}) {
  pw.TableRow fila(List<String> f, {bool fuerte = false, pw.BoxDecoration? caja, bool repetir = false}) =>
      pw.TableRow(
        repeat: repetir,
        decoration: caja,
        children: [
          for (final (i, c) in columnas.indexed)
            pw.Padding(
              padding: pw.EdgeInsets.fromLTRB(
                i == 0 ? 0 : 4,
                3.6,
                i == columnas.length - 1 ? 0 : 4,
                3.6,
              ),
              child: _texto(
                f[i],
                tamano: 9.6,
                fuerte: fuerte || (c.$3 && f[i].startsWith('−') && c.$1 == tr('Saldo')),
                color: c.$3 && f[i].startsWith('−') && c.$1 == tr('Saldo') ? _rojo : _tinta,
                alinear: c.$3 ? pw.TextAlign.right : pw.TextAlign.left,
              ),
            ),
        ],
      );
  pw.BoxDecoration linea({bool arriba = false, PdfColor color = _raya, double ancho = 0.6}) {
    final l = pw.BorderSide(color: color, width: ancho);
    return pw.BoxDecoration(border: arriba ? pw.Border(top: l) : pw.Border(bottom: l));
  }

  return [
    if (titulo != null)
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: _texto(titulo, tamano: 11.2, fuerte: true),
      ),
    if (filas.isEmpty)
      pw.Padding(padding: const pw.EdgeInsets.only(bottom: 16), child: _texto(vacia ?? tr('Sin registros.'), color: _suave))
    else ...[
      pw.Table(
        columnWidths: {
          for (final (i, c) in columnas.indexed) i: pw.FlexColumnWidth(c.$2),
        },
        children: [
          fila(
            [for (final c in columnas) c.$1],
            fuerte: true,
            repetir: true,
            caja: linea(color: _tinta, ancho: 1),
          ),
          for (final (i, f) in filas.indexed)
            fila(f, caja: i == filas.length - 1 ? null : linea()),
          if (total != null)
            fila(total, fuerte: true, caja: linea(arriba: true, color: _tinta, ancho: 1)),
        ],
      ),
      pw.SizedBox(height: 16),
    ],
  ];
}

List<_Col> get _colConcepto => [(tr('Concepto'), 64.0, false), _rd];

/// Dos tablas lado a lado. Una tabla muy larga no cabe así y va debajo de la otra.
List<pw.Widget> _par(List<pw.Widget> uno, List<pw.Widget> dos, int filas) => filas > 24
    ? [...uno, ...dos]
    : [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            for (final (i, t) in [uno, dos].indexed) ...[
              if (i > 0) pw.SizedBox(width: 22),
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: t),
              ),
            ],
          ],
        ),
      ];

/// Jade, de la iglesia; oro, del campo. Corte a 45°.
pw.Widget _barra(int iglesia, int campo) {
  final a = iglesia < 0 ? 0 : iglesia, b = campo < 0 ? 0 : campo;
  if (a + b == 0) return pw.SizedBox();
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 16),
    child: pw.Column(
      children: [
        pw.SizedBox(
          height: 19,
          width: double.infinity,
          child: pw.CustomPaint(
            painter: (lienzo, s) {
              final h = s.y, parte = a / (a + b);
              void figura(List<double> p, PdfColor c) {
                lienzo
                  ..setFillColor(c)
                  ..moveTo(p[0], p[1]);
                for (var i = 2; i < p.length; i += 2) {
                  lienzo.lineTo(p[i], p[i + 1]);
                }
                lienzo
                  ..closePath()
                  ..fillPath();
              }

              if (parte <= 0 || parte >= 1) {
                figura([0, 0, s.x, 0, s.x, h, 0, h], parte <= 0 ? _oro : _jade);
                return;
              }
              final x = (s.x * parte).clamp(h / 2 + 2, s.x - h / 2 - 2).toDouble();
              // En el PDF, la vertical crece hacia arriba.
              figura([0, 0, x - h / 2 - 1, 0, x + h / 2 - 1, h, 0, h], _jade);
              figura([x - h / 2 + 1, 0, s.x, 0, s.x, h, x + h / 2 + 1, h], _oro);
            },
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            _texto(tr('De la iglesia {0}', [cifra(iglesia)]), fuerte: true),
            _texto(tr('Por remitir al campo {0}', [cifra(campo)]), fuerte: true),
          ],
        ),
      ],
    ),
  );
}

Future<Uint8List> _documento(
  Datos d,
  String titulo,
  List<pw.Widget> contenido, {
  Uint8List? logo,
  bool horizontal = false,
  String? pie,
}) {
  final imagen = _imagen(logo);
  final doc = pw.Document(
    title: titulo,
    author: d.iglesia,
    theme: pw.ThemeData.withFont(base: _Archivo(_regular!), bold: _Archivo(_negrita!)),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: horizontal ? PdfPageFormat.letter.landscape : PdfPageFormat.letter,
      margin: horizontal
          ? const pw.EdgeInsets.fromLTRB(42, 28, 42, 22)
          : const pw.EdgeInsets.fromLTRB(42, 36, 42, 30),
      maxPages: 1000,
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      header: (c) => c.pageNumber == 1
          ? _membrete(d, imagen, k: horizontal ? 0.84 : 1)
          : _corto(d, imagen, titulo),
      footer: (c) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 10),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            _texto(pie ?? tr('Generado el {0}', [_fecha(DateTime.now())]), tamano: 9, color: _suave),
            _texto(tr('Página {0} de {1}', [c.pageNumber, c.pagesCount]), tamano: 9, color: _suave),
          ],
        ),
      ),
      build: (_) => contenido,
    ),
  );
  return doc.save();
}

/// «27 de marzo de 2027» y «27 mar. 2027».
String _fecha(DateTime f) => conAnio(diaDelMes(f), f.year);
String _fechaTabla(DateTime f) => segun(
  es: '${diaCorto(f)} ${f.year}',
  en: '${diaCorto(f)}, ${f.year}',
  fr: '${diaCorto(f)} ${f.year}',
);
String _mes(int mes) => mesEnFrase(mes);
String _hasta(int mes) => mes == 1 ? _mes(1) : tr('{0} a {1}', [_mes(1), _mes(mes)]);

List<List<String>> _montos(Map<String, int> m, String Function(String) nombre) => [
  for (final e in m.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
    [nombre(e.key), cifra(e.value)],
];

int _suma(Iterable<int> v) => v.fold(0, (a, b) => a + b);

Future<Uint8List> pdfInformeMensual(
  Datos d,
  int mes, {
  Firmas firmas = const Firmas(),
  Uint8List? logo,
}) async {
  await _cargarFuentes();
  final l = d.libro;
  final calc = Calculo(l);
  final r = calc.resumen(mes);
  final entra = _montos(calc.ingresosPorConcepto(mes, mes), l.nombreConcepto);
  final sale = _montos(calc.egresosPorCategoria(mes, mes), l.nombreCategoria);
  final deptos = calc.departamentos(mes);
  final mal = deptos.where((s) => s.saldo < 0);
  return _documento(d, tr('Informe mensual de tesorería, {0}', [mesAnio(mes, l.anio)]), [
    _titulo(
      tr('Informe mensual de tesorería'),
      mesAnioInicial(mes, l.anio),
      etiqueta: tr('Dinero en caja y bancos'),
      cifraClave: r.dinero,
    ),
    _barra(r.fondos, r.pendiente),
    if (!r.cuadrado)
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 14),
        child: _texto(
          tr('El libro está descuadrado por RD\$ {0}.', [cifra(r.dinero - r.pendiente - r.fondos)]),
          fuerte: true,
          color: _rojo,
        ),
      ),
    ..._tabla(
      _colConcepto,
      [
        [tr('Dinero al iniciar el mes'), cifra(calc.dineroAlIniciar(mes))],
        [tr('Ingresos del mes'), cifra(calc.ingresosDelMes(mes))],
        [tr('Gastos del mes, con impuestos'), cifra(calc.remesa(mes).remitido - calc.egresosDelMes(mes))],
        [tr('Remesado al campo'), cifra(-calc.remesa(mes).remitido)],
      ],
      titulo: tr('Cómo cambió el dinero en {0}', [_mes(mes)]),
      total: [tr('Dinero al cerrar el mes'), cifra(r.dinero)],
    ),
    ..._par(
      _tabla(
        _colConcepto,
        entra,
        titulo: tr('Ingresos del mes'),
        total: [tr('Total'), cifra(calc.ingresosDelMes(mes))],
      ),
      _tabla(
        [(tr('Categoría'), 64, false), _rd],
        sale,
        titulo: tr('Egresos del mes'),
        total: [tr('Total'), cifra(calc.egresosDelMes(mes))],
      ),
      entra.length > sale.length ? entra.length : sale.length,
    ),
    ..._tabla(
      [(tr('Cuenta'), 44, false), (tr('Tipo'), 28, false), ('RD\$', 28, true)],
      [for (final c in l.cuentas) [c.rotulo, trDato(c.tipo), cifra(calc.saldoCuenta(c.id, mes))]],
      titulo: tr('Saldo de cada cuenta'),
      total: [tr('Total'), '', cifra(r.dinero)],
    ),
    ..._tabla(
      [
        (tr('Departamento'), 40, false),
        (tr('Disponible'), 20, true),
        (tr('Gastado'), 20, true),
        (tr('Saldo'), 20, true),
      ],
      [
        for (final s in deptos)
          [s.depto.rotulo, cifra(s.disponible), cifra(s.gastos), cifra(s.saldo)],
      ],
      titulo: tr('Fondos por departamento'),
      total: [
        tr('Total'),
        cifra(_suma(deptos.map((s) => s.disponible))),
        cifra(_suma(deptos.map((s) => s.gastos))),
        cifra(_suma(deptos.map((s) => s.saldo))),
      ],
    ),
    _texto(
      [
        tr('Cifras de departamentos acumuladas de {0}.', [_hasta(mes)]),
        for (final s in mal)
          tr('{0} gastó RD\$ {1} más de lo que tenía.', [s.depto.rotulo, cifra(-s.saldo)]),
      ].join(' '),
    ),
    _firmas(firmas.de(d)),
  ], logo: logo);
}

Future<Uint8List> pdfRemesa(
  Datos d,
  int mes, {
  Firmas firmas = const Firmas(),
  Uint8List? logo,
}) async {
  await _cargarFuentes();
  final l = d.libro;
  final calc = Calculo(l);
  final r = calc.remesa(mes);
  final detalle = <List<String>>[];
  final aparte = r.otros.isNotEmpty;
  var campoT = 0, mundialT = 0, radioT = 0, otrosT = 0;
  for (final c in l.conceptos) {
    var campo = 0, mundial = 0, radio = 0, otros = 0;
    for (final i in l.ingresos) {
      if (i.conceptoId != c.id || i.fecha.year != l.anio || i.fecha.month != mes) continue;
      final p = calc.reparto(i);
      campo += p.campo;
      mundial += p.mundial;
      radio += p.radio;
      otros += p.aparte;
    }
    campoT += campo;
    mundialT += mundial;
    radioT += radio;
    otrosT += otros;
    if (campo != 0 || mundial != 0 || radio != 0 || otros != 0) {
      detalle.add([
        c.rotulo, cifra(campo), cifra(mundial), cifra(radio), if (aparte) cifra(otros),
        cifra(campo + mundial + radio + otros),
      ]);
    }
  }
  final antes = r.pendienteAcumulado - r.total + r.remitido;
  return _documento(d, tr('Remesa al campo, {0}', [mesAnio(mes, l.anio)]), [
    _titulo(
      tr('Remesa al campo'),
      d.asociacion.trim().isEmpty
          ? mesAnioInicial(mes, l.anio)
          : '${d.asociacion.trim()}, ${mesAnio(mes, l.anio)}',
      etiqueta: tr('Total por enviar'),
      cifraClave: r.pendienteAcumulado,
    ),
    ..._tabla(
      [
        (tr('Concepto'), aparte ? 25 : 32, false),
        (tr('Campo'), aparte ? 15 : 17, true),
        (tr('Misión Mundial'), aparte ? 15 : 17, true),
        (tr('Radio Amanecer'), aparte ? 15 : 17, true),
        if (aparte) (tr('Otros destinos'), 15, true),
        (tr('Total'), aparte ? 15 : 17, true),
      ],
      detalle,
      titulo: tr('Lo recaudado en {0}', [_mes(mes)]),
      total: [
        tr('Total del mes'), cifra(campoT), cifra(mundialT), cifra(radioT),
        if (aparte) cifra(otrosT),
        cifra(r.total),
      ],
      vacia: tr('No hubo ingresos para el campo.'),
    ),
    if (aparte)
      ..._tabla(
        _colConcepto,
        [for (final e in r.otros.entries) [e.key, cifra(e.value)]],
        titulo: tr('Otros destinos'),
        total: [tr('Total'), cifra(otrosT)],
      ),
    ..._tabla(
      _colConcepto,
      [
        [
          mes == 1 ? tr('Pendiente del año anterior') : tr('Pendiente a {0}', [_mes(mes - 1)]),
          cifra(antes),
        ],
        [tr('Total de {0}', [_mes(mes)]), cifra(r.total)],
        [tr('Enviado en {0}', [_mes(mes)]), cifra(-r.remitido)],
      ],
      titulo: tr('Lo que se debe enviar'),
      total: [tr('Total por enviar'), cifra(r.pendienteAcumulado)],
    ),
    _firmas(firmas.de(d)),
  ], logo: logo);
}

Future<Uint8List> pdfMovimientos(Datos d, int mes, {Uint8List? logo}) async {
  await _cargarFuentes();
  final l = d.libro;
  final calc = Calculo(l);
  List<T> delMes<T>(List<T> lista, DateTime Function(T) fecha) => [
    for (final x in lista)
      if (fecha(x).year == l.anio && fecha(x).month == mes) x,
  ]..sort((a, b) => fecha(a).compareTo(fecha(b)));
  final ing = delMes(l.ingresos, (i) => i.fecha);
  final egr = delMes(l.egresos, (e) => e.fecha);
  final deptos = delMes(l.trasladosDepto, (t) => t.fecha);
  final cuentas = delMes(l.trasladosCuenta, (t) => t.fecha);
  return _documento(d, tr('Movimientos, {0}', [mesAnio(mes, l.anio)]), [
    _titulo(
      tr('Movimientos del mes'),
      tr('{0}. Ingresos {1}, '
          'egresos {2}', [mesAnioInicial(mes, l.anio), cifra(calc.ingresosDelMes(mes)), cifra(calc.egresosDelMes(mes))]),
    ),
    ..._tabla(
      [
        (tr('Fecha'), 13, false),
        (tr('Sobre'), 10, false),
        (tr('Aportante'), 23, false),
        (tr('Concepto'), 26, false),
        (tr('Cuenta'), 14, false),
        ('RD\$', 14, true),
      ],
      [
        for (final i in ing)
          [
            _fechaTabla(i.fecha), numeroSobre(i.recibo), i.aportante.isEmpty ? tr('Anónimo') : i.aportante,
            l.nombreConcepto(i.conceptoId), l.nombreCuenta(i.cuentaId), cifra(i.monto),
          ],
      ],
      titulo: tr('Ingresos'),
      total: [tr('Total'), '', '', '', '', cifra(_suma(ing.map((i) => i.monto)))],
    ),
    ..._tabla(
      [
        (tr('Fecha'), 12, false),
        (tr('Comp.'), 9, false),
        (tr('Beneficiario'), 21, false),
        (tr('Categoría'), 19, false),
        (tr('Departamento'), 17, false),
        (tr('Impuesto'), 9, true),
        ('RD\$', 13, true),
      ],
      [
        for (final e in egr)
          [
            _fechaTabla(e.fecha), e.comprobante, e.beneficiario, l.nombreCategoria(e.categoriaId),
            calc.esRemesa(e) ? '' : l.nombreDepto(calc.deptoDeEgreso(e)),
            cifra(calc.impuesto(e)), cifra(calc.total(e)),
          ],
      ],
      titulo: tr('Gastos y remesas, con impuesto'),
      total: [
        tr('Total'), '', '', '', '',
        cifra(_suma(egr.map(calc.impuesto))), cifra(_suma(egr.map(calc.total))),
      ],
    ),
    ..._tabla(
      [
        (tr('Fecha'), 13, false),
        (tr('Desde'), 23, false),
        (tr('Hacia'), 23, false),
        (tr('Motivo'), 27, false),
        ('RD\$', 14, true),
      ],
      [
        for (final t in deptos)
          [
            _fechaTabla(t.fecha), l.nombreDepto(t.desdeId), l.nombreDepto(t.haciaId), t.motivo,
            cifra(t.monto),
          ],
      ],
      titulo: tr('Traslados entre departamentos'),
    ),
    ..._tabla(
      [
        (tr('Fecha'), 13, false),
        (tr('Sale de'), 23, false),
        (tr('Entra a'), 23, false),
        (tr('Referencia'), 27, false),
        ('RD\$', 14, true),
      ],
      [
        for (final t in cuentas)
          [
            _fechaTabla(t.fecha), l.nombreCuenta(t.desdeId), l.nombreCuenta(t.haciaId),
            t.referencia, cifra(t.monto),
          ],
      ],
      titulo: tr('Traslados entre cuentas'),
    ),
  ], logo: logo, horizontal: true);
}

Future<Uint8List> pdfDepartamentos(
  Datos d,
  int mes, {
  Firmas firmas = const Firmas(),
  Uint8List? logo,
}) async {
  await _cargarFuentes();
  final lista = Calculo(d.libro).departamentos(mes);
  List<int> montos(SaldoDepto s) => [
    s.depto.inicial, s.asignado, s.designado, s.trasladosNetos, s.gastos, s.saldo,
  ];
  return _documento(d, tr('Balance por departamento, {0}', [mesAnio(mes, d.activo)]), [
    _titulo(tr('Balance por departamento'), tr('Acumulado de {0} de {1}', [_hasta(mes), d.activo])),
    ..._tabla(
      [
        (tr('Departamento'), 26, false),
        (tr('Saldo inicial'), 13, true),
        (tr('Asignado'), 12, true),
        (tr('Designado'), 12, true),
        (tr('Traslados'), 11, true),
        (tr('Gastado'), 13, true),
        (tr('Saldo'), 13, true),
      ],
      [for (final s in lista) [s.depto.rotulo, ...montos(s).map(cifra)]],
      total: [
        tr('Total'),
        for (var i = 0; i < 6; i++) cifra(_suma(lista.map((s) => montos(s)[i]))),
      ],
    ),
    _firmas(firmas.de(d)),
  ], logo: logo, horizontal: true);
}

Future<Uint8List> pdfResumenAnual(
  Datos d, {
  Firmas firmas = const Firmas(),
  Uint8List? logo,
}) async {
  await _cargarFuentes();
  final l = d.libro;
  final calc = Calculo(l);
  final hasta = calc.ultimoMes;
  final repartos = [for (var m = 1; m <= hasta; m++) calc.repartoDelMes(m)];
  var mayor = 1;
  for (final r in repartos) {
    if (r.iglesia + r.campo > mayor) mayor = r.iglesia + r.campo;
  }
  final entra = _montos(calc.ingresosPorConcepto(1, 12), l.nombreConcepto);
  final sale = _montos(calc.egresosPorCategoria(1, 12), l.nombreCategoria);
  final porDepto = _montos(calc.gastosPorDepto(1, 12), l.nombreDepto);
  final mitad = (porDepto.length / 2).ceil();
  final colDepto = [(tr('Departamento'), 64.0, false), _rd];

  pw.Widget clave(PdfColor color, String texto) => pw.Row(
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.Container(width: 8, height: 8, color: color),
      pw.SizedBox(width: 5),
      _texto(texto),
      pw.SizedBox(width: 18),
    ],
  );

  return _documento(d, tr('Resumen anual, año {0}', [l.anio]), [
    _titulo(tr('Resumen anual'), tr('Año {0}, de {1}', [l.anio, _hasta(hasta)])),
    if (entra.isNotEmpty) ...[
      _texto(tr('De lo que entró, cuánto se quedó en la iglesia'), tamano: 11.2, fuerte: true),
      pw.SizedBox(height: 6),
      for (final (i, r) in repartos.indexed)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 5),
          child: pw.Row(
            children: [
              pw.SizedBox(width: 62, child: _texto(meses[i])),
              pw.Expanded(
                child: pw.Row(
                  children: [
                    for (final (monto, color) in [
                      (r.iglesia, _jadeGrafico),
                      (r.campo, _oroGrafico),
                    ])
                      if (monto > 0)
                        pw.Expanded(
                          flex: (monto / mayor * 10000).ceil(),
                          child: pw.Container(
                            height: 13,
                            color: color,
                            margin: const pw.EdgeInsets.only(right: 1.5),
                          ),
                        ),
                    if (r.iglesia + r.campo < mayor)
                      pw.Spacer(flex: ((mayor - r.iglesia - r.campo) / mayor * 10000).ceil()),
                  ],
                ),
              ),
              pw.SizedBox(
                width: 84,
                child: _texto(
                  cifra(r.iglesia + r.campo),
                  fuerte: true,
                  alinear: pw.TextAlign.right,
                ),
              ),
            ],
          ),
        ),
      pw.Padding(
        padding: const pw.EdgeInsets.only(left: 62, top: 2, bottom: 16),
        child: pw.Row(
          children: [
            clave(_jadeGrafico, tr('De la iglesia {0}', [cifra(_suma(repartos.map((r) => r.iglesia)))])),
            clave(_oroGrafico, tr('Para el campo {0}', [cifra(_suma(repartos.map((r) => r.campo)))])),
          ],
        ),
      ),
    ],
    ..._tabla(
      [
        (tr('Mes'), 16, false),
        (tr('Ingresos'), 17, true),
        (tr('Gastos'), 17, true),
        (tr('Remitido'), 17, true),
        (tr('Por remitir'), 16, true),
        (tr('Dinero al cierre'), 17, true),
      ],
      [
        for (var m = 1; m <= hasta; m++)
          [
            meses[m - 1], cifra(calc.ingresosDelMes(m)), cifra(calc.egresosDelMes(m)),
            cifra(calc.remesa(m).remitido), cifra(calc.pendiente(m)), cifra(calc.totalDinero(m)),
          ],
      ],
      titulo: tr('Por mes'),
      total: [
        tr('Total'),
        cifra(_suma([for (var m = 1; m <= hasta; m++) calc.ingresosDelMes(m)])),
        cifra(_suma([for (var m = 1; m <= hasta; m++) calc.egresosDelMes(m)])),
        cifra(_suma([for (var m = 1; m <= hasta; m++) calc.remesa(m).remitido])),
        '', '',
      ],
    ),
    ..._par(
      _tabla(
        _colConcepto,
        entra,
        titulo: tr('Ingresos por concepto'),
        total: [tr('Total'), cifra(_suma(calc.ingresosPorConcepto(1, 12).values))],
      ),
      _tabla(
        [(tr('Categoría'), 64, false), _rd],
        sale,
        titulo: tr('Gastos por categoría'),
        total: [tr('Total'), cifra(_suma(calc.egresosPorCategoria(1, 12).values))],
      ),
      entra.length > sale.length ? entra.length : sale.length,
    ),
    if (porDepto.length > 1)
      ..._par(
        _tabla(colDepto, porDepto.take(mitad).toList(), titulo: tr('Gastos por departamento')),
        _tabla(colDepto, porDepto.skip(mitad).toList(), titulo: ' '),
        mitad,
      )
    else
      ..._tabla(colDepto, porDepto, titulo: tr('Gastos por departamento')),
    _firmas(firmas.de(d)),
  ], logo: logo);
}

Future<Uint8List> pdfConciliacion(
  Datos d,
  String cuentaId,
  int mes, {
  Firmas firmas = const Firmas(),
  Uint8List? logo,
}) async {
  await _cargarFuentes();
  final l = d.libro;
  final c = Calculo(l).conciliacion(cuentaId, mes);
  String o(int? v) => v == null ? tr('Sin anotar') : cifra(v);
  final sub = '${l.nombreCuenta(cuentaId)}, ${mesAnio(mes, l.anio)}';
  return _documento(d, tr('Conciliación bancaria, {0}', [sub]), [
    _titulo(
      tr('Conciliación bancaria'),
      sub,
      etiqueta: tr('Diferencia'),
      cifraClave: c.diferencia,
    ),
    ..._tabla(
      _colConcepto,
      [
        [tr('Saldo según el estado de cuenta'), o(c.estadoCuenta)],
        [tr('Más depósitos en tránsito'), cifra(c.depositos)],
        [tr('Menos pagos en tránsito'), cifra(-c.pagos.abs())],
        if (c.ajuste != 0) [tr('Ajustes'), cifra(c.ajuste)],
      ],
      titulo: tr('Del banco al libro'),
      total: [tr('Saldo conciliado'), o(c.conciliado)],
    ),
    ..._tabla(
      _colConcepto,
      [
        [tr('Saldo conciliado'), o(c.conciliado)],
        [tr('Saldo según el libro'), cifra(c.libros)],
      ],
      titulo: tr('Comparación con el libro'),
      total: [tr('Diferencia'), o(c.diferencia)],
    ),
    ..._tabla(
      [(tr('Fecha'), 20, false), (tr('Descripción'), 55, false), ('RD\$', 25, true)],
      [
        for (final p in c.partidas) [_fechaTabla(p.fecha), p.descripcion.trim(), cifra(p.monto)],
      ],
      titulo: tr('Partidas en tránsito'),
      vacia: tr('No hay partidas en tránsito.'),
    ),
    _firmas(firmas.de(d)),
  ], logo: logo);
}

Future<Uint8List> pdfConteo(
  Datos d,
  Conteo c,
  int sobres, {
  Firmas firmas = const Firmas(diacono: true),
  Uint8List? logo,
}) async {
  await _cargarFuentes();
  final dia = conAnio(fechaLarga(c.fecha), c.fecha.year);
  return _documento(d, tr('Conteo de diezmos y ofrendas'), [
    _titulo(tr('Conteo de diezmos y ofrendas'), dia),
    ..._par(
      _tabla(
        [(tr('Valor'), 34, false), (tr('Cantidad'), 28, true), ('RD\$', 38, true)],
        [
          for (final n in denominaciones)
            [
              cifra(n * 100).split('.').first, '${c.cantidades[n] ?? 0}',
              cifra(n * 100 * (c.cantidades[n] ?? 0)),
            ],
        ],
        titulo: tr('Efectivo'),
        total: [tr('Total'), '${_suma(c.cantidades.values)}', cifra(c.efectivo)],
      ),
      [
        ..._tabla(
          _colConcepto,
          [
            [tr('Efectivo'), cifra(c.efectivo)],
            [tr('Transferencias'), cifra(c.transferencia)],
            [tr('Cheques'), cifra(c.cheques)],
          ],
          titulo: tr('Total contado'),
          total: [tr('Contado'), cifra(c.total)],
        ),
        ..._tabla(
          _colConcepto,
          [
            [tr('Contado'), cifra(c.total)],
            [tr('Según los sobres'), cifra(sobres)],
          ],
          titulo: tr('Comparación'),
          total: [tr('Diferencia'), cifra(c.total - sobres)],
        ),
        if (c.testigo.isNotEmpty) _texto(tr('Segunda persona en el conteo: {0}', [c.testigo])),
      ],
      denominaciones.length,
    ),
    _firmas(firmas.de(d)),
  ], logo: logo);
}

/// Comprobante de aporte (una o varias líneas del mismo sobre), en media hoja.
Future<Uint8List> pdfRecibo(Datos d, List<Ingreso> lineas, {Uint8List? logo}) async {
  await _cargarFuentes();
  final l = d.libro;
  final primero = lineas.first;
  final numero = numeroSobre(primero.recibo);
  final doc = pw.Document(
    title: tr('Recibo de aporte'),
    author: d.iglesia,
    theme: pw.ThemeData.withFont(base: _Archivo(_regular!), bold: _Archivo(_negrita!)),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.fromLTRB(27, 27, 27, 24),
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      header: (c) => c.pageNumber == 1
          ? _membrete(d, _imagen(logo), k: 0.84)
          : _corto(d, _imagen(logo), tr('Recibo {0}', [numero])),
      footer: (_) => _texto(tr('Que Dios bendiga su fidelidad. Malaquías 3:10')),
      build: (_) => [
        _titulo(tr('Recibo de aporte{0}', [numero.isEmpty ? '' : tr(' No. {0}', [numero])]), _fecha(primero.fecha)),
        _texto(tr('Recibimos de')),
        _texto(primero.aportante.isEmpty ? tr('Anónimo') : primero.aportante, tamano: 15, fuerte: true),
        pw.SizedBox(height: 14),
        ..._tabla(
          _colConcepto,
          [for (final i in lineas) [l.nombreConcepto(i.conceptoId), cifra(i.monto)]],
          total: [tr('Total'), cifra(_suma(lineas.map((i) => i.monto)))],
        ),
        _texto(tr('Forma de pago: {0}.', [trDato(primero.metodo).toLowerCase()])),
        _firmas([(d.tesorero, tr('Tesorero(a)'))]),
      ],
    ),
  );
  return doc.save();
}

Future<Uint8List> pdfEstadoIndividual(
  Datos d,
  String codigo,
  int desde,
  int hasta, {
  Uint8List? logo,
}) async {
  await _cargarFuentes();
  final l = d.libro;
  final filas = d.estado(codigo, desde, hasta);
  final nombre = d.nombreDeEstado(codigo, filas);
  final total = _suma(filas.map((i) => i.monto));
  final conceptos = <String, int>{};
  for (final i in filas) {
    conceptos.update(i.conceptoId, (v) => v + i.monto, ifAbsent: () => i.monto);
  }
  return _documento(
    d,
    tr('Estado individual de aportes'),
    [
      _titulo(
        tr('Estado individual de aportes'),
        desde == hasta
            ? mesAnioInicial(desde, d.activo)
            : tr('De {0} a {1}', [_mes(desde), mesAnio(hasta, d.activo)]),
      ),
      _titulo(nombre, tr('Código {0}', [codigo]), etiqueta: tr('Total de aportes'), cifraClave: total),
      ..._tabla(
        _colConcepto,
        _montos(conceptos, l.nombreConcepto),
        titulo: tr('Por concepto'),
        total: [tr('Total'), cifra(total)],
      ),
      ..._tabla(
        [
          (tr('Fecha'), 24, false),
          (tr('Recibo'), 16, false),
          (tr('Concepto'), 36, false),
          ('RD\$', 24, true),
        ],
        [
          for (final i in filas)
            [_fechaTabla(i.fecha), numeroSobre(i.recibo), l.nombreConcepto(i.conceptoId), cifra(i.monto)],
        ],
        titulo: tr('Detalle'),
        total: [tr('Total'), '', '', cifra(total)],
      ),
    ],
    logo: logo,
    pie: tr('Documento personal. Entregar solo a {0}.', [nombre]),
  );
}
