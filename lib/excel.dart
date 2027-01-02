// Exportación a Excel (.xlsx) sin paquetes externos.
import 'dart:convert';
import 'dart:typed_data';

import 'contabilidad.dart';
import 'idioma.dart';
import 'formato.dart';
import 'modelos.dart';

class Dinero {
  const Dinero(this.centavos);
  final int centavos;
}

class Porciento {
  const Porciento(this.valor);
  final double valor;
}

class Hoja {
  Hoja(this.nombre, this.encabezados);
  final String nombre;
  final List<String> encabezados;
  final List<List<Object?>> filas = [];
}

String _xml(String s) => s
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _columna(int i) {
  var n = i + 1;
  var s = '';
  while (n > 0) {
    final r = (n - 1) % 26;
    s = String.fromCharCode(65 + r) + s;
    n = (n - 1) ~/ 26;
  }
  return s;
}

String _celda(String ref, Object? v, {bool titulo = false}) {
  if (v == null) return '';
  if (v is Dinero) return '<c r="$ref" s="2"><v>${v.centavos / 100}</v></c>';
  if (v is Porciento) return '<c r="$ref" s="3"><v>${v.valor}</v></c>';
  if (v is DateTime) {
    final serie = DateTime.utc(v.year, v.month, v.day)
        .difference(DateTime.utc(1899, 12, 30))
        .inDays;
    return '<c r="$ref" s="4"><v>$serie</v></c>';
  }
  if (v is num) return '<c r="$ref"><v>$v</v></c>';
  final estilo = titulo ? ' s="1"' : '';
  return '<c r="$ref"$estilo t="inlineStr"><is><t xml:space="preserve">${_xml('$v')}</t></is></c>';
}

String _hojaXml(Hoja h) {
  final b = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">')
    ..write('<sheetViews><sheetView workbookViewId="0">')
    ..write('<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>')
    ..write('</sheetView></sheetViews>')
    ..write('<cols><col min="1" max="${h.encabezados.length}" width="20" customWidth="1"/></cols>')
    ..write('<sheetData><row r="1">');
  for (var c = 0; c < h.encabezados.length; c++) {
    b.write(_celda('${_columna(c)}1', h.encabezados[c], titulo: true));
  }
  b.write('</row>');
  for (var f = 0; f < h.filas.length; f++) {
    final n = f + 2;
    b.write('<row r="$n">');
    for (var c = 0; c < h.filas[f].length; c++) {
      b.write(_celda('${_columna(c)}$n', h.filas[f][c]));
    }
    b.write('</row>');
  }
  b.write('</sheetData></worksheet>');
  return b.toString();
}

const String _estilos =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<fonts count="2"><font><sz val="11"/><name val="Arial"/></font>'
    '<font><b/><sz val="11"/><name val="Arial"/></font></fonts>'
    '<fills count="2"><fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill></fills>'
    '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="5">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
    '<xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '<xf numFmtId="10" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '<xf numFmtId="14" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '</cellXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
    '</styleSheet>';

Uint8List crearXlsx(List<Hoja> hojas) {
  const tipoHoja = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  const rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const cab = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  final archivos = <String, String>{};

  final tipos = StringBuffer(
      '$cab<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="$tipoHoja.sheet.main+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="$tipoHoja.styles+xml"/>');
  final libro = StringBuffer(
      '$cab<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="$rel"><sheets>');
  final rels = StringBuffer(
      '$cab<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">');
  for (var i = 0; i < hojas.length; i++) {
    final n = i + 1;
    tipos.write(
        '<Override PartName="/xl/worksheets/sheet$n.xml" ContentType="$tipoHoja.worksheet+xml"/>');
    libro.write('<sheet name="${_xml(hojas[i].nombre)}" sheetId="$n" r:id="rId$n"/>');
    rels.write('<Relationship Id="rId$n" Type="$rel/worksheet" Target="worksheets/sheet$n.xml"/>');
    archivos['xl/worksheets/sheet$n.xml'] = _hojaXml(hojas[i]);
  }
  tipos.write('</Types>');
  libro.write('</sheets></workbook>');
  rels.write(
      '<Relationship Id="rId${hojas.length + 1}" Type="$rel/styles" Target="styles.xml"/></Relationships>');

  archivos['[Content_Types].xml'] = tipos.toString();
  archivos['_rels/.rels'] =
      '$cab<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>';
  archivos['xl/workbook.xml'] = libro.toString();
  archivos['xl/_rels/workbook.xml.rels'] = rels.toString();
  archivos['xl/styles.xml'] = _estilos;
  return _zip(archivos);
}

int _crc32(List<int> datos) {
  var crc = 0xFFFFFFFF;
  for (final b in datos) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

/// ZIP sin compresión (suficiente para un .xlsx).
Uint8List _zip(Map<String, String> archivos) {
  final salida = BytesBuilder();
  final central = BytesBuilder();
  void n16(BytesBuilder b, int v) => b.add([v & 0xFF, (v >> 8) & 0xFF]);
  void n32(BytesBuilder b, int v) =>
      b.add([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);

  archivos.forEach((nombre, texto) {
    final datos = utf8.encode(texto);
    final nom = utf8.encode(nombre);
    final crc = _crc32(datos);
    final inicio = salida.length;

    n32(salida, 0x04034b50);
    n16(salida, 20);
    n16(salida, 0x0800);
    n16(salida, 0);
    n16(salida, 0);
    n16(salida, 0x21);
    n32(salida, crc);
    n32(salida, datos.length);
    n32(salida, datos.length);
    n16(salida, nom.length);
    n16(salida, 0);
    salida.add(nom);
    salida.add(datos);

    n32(central, 0x02014b50);
    n16(central, 20);
    n16(central, 20);
    n16(central, 0x0800);
    n16(central, 0);
    n16(central, 0);
    n16(central, 0x21);
    n32(central, crc);
    n32(central, datos.length);
    n32(central, datos.length);
    n16(central, nom.length);
    n16(central, 0);
    n16(central, 0);
    n16(central, 0);
    n16(central, 0);
    n32(central, 0);
    n32(central, inicio);
    central.add(nom);
  });

  final inicioCentral = salida.length;
  final dir = central.toBytes();
  salida.add(dir);
  n32(salida, 0x06054b50);
  n16(salida, 0);
  n16(salida, 0);
  n16(salida, archivos.length);
  n16(salida, archivos.length);
  n32(salida, dir.length);
  n32(salida, inicioCentral);
  n16(salida, 0);
  return salida.toBytes();
}

/// Libro completo del año activo.
Uint8List exportarExcel(Datos datos) {
  final l = datos.libro;
  final calc = Calculo(l);
  int porFecha(DateTime a, DateTime b) => a.compareTo(b);

  final repartos = {for (final i in l.ingresos) i.id: calc.reparto(i)};
  // Una columna por destino adicional que se haya usado en el año.
  final destinos = {for (final r in repartos.values) ...r.otros.keys}.toList();

  final ing = Hoja(tr('Ingresos'), [
    tr('Fecha'), tr('Recibo'), tr('Aportante'), tr('Concepto'), tr('Departamento'), tr('Cuenta'), tr('Método'), tr('Monto'),
    tr('Fecha en banco'), tr('Observación'), tr('Asociación/Misión'), tr('Misión Mundial'), tr('Radio Amanecer'),
    ...destinos, tr('Iglesia local'),
  ]);
  for (final i in [...l.ingresos]..sort((a, b) => porFecha(a.fecha, b.fecha))) {
    final r = repartos[i.id]!;
    ing.filas.add([
      i.fecha, numeroSobre(i.recibo), i.aportante, l.nombreConcepto(i.conceptoId),
      l.nombreDepto(calc.deptoDeIngreso(i)), l.nombreCuenta(i.cuentaId), trDato(i.metodo),
      Dinero(i.monto), i.fechaBanco, i.nota, Dinero(r.campo), Dinero(r.mundial),
      Dinero(r.radio), for (final n in destinos) Dinero(r.otros[n] ?? 0), Dinero(r.local),
    ]);
  }

  final egr = Hoja(tr('Egresos'), [
    tr('Fecha'), tr('Comprobante/Cheque'), tr('Beneficiario'), tr('Descripción'), tr('Categoría'), tr('Departamento'),
    tr('Cuenta'), tr('Método'), tr('Monto'), tr('Impuesto'), tr('Total debitado'), tr('Exento'), tr('Voto/Acta'),
    tr('NCF/Factura'), tr('Fecha en banco'),
  ]);
  for (final e in [...l.egresos]..sort((a, b) => porFecha(a.fecha, b.fecha))) {
    egr.filas.add([
      e.fecha, e.comprobante, e.beneficiario, e.descripcion, l.nombreCategoria(e.categoriaId),
      calc.esRemesa(e) ? '' : l.nombreDepto(calc.deptoDeEgreso(e)), l.nombreCuenta(e.cuentaId),
      trDato(e.metodo), Dinero(e.monto), Dinero(calc.impuesto(e)), Dinero(calc.total(e)),
      e.exento ? tr('Sí') : '', e.voto, e.ncf, e.fechaBanco,
    ]);
  }

  final td = Hoja(tr('Traslados departamentos'),
      [tr('Fecha'), tr('Desde'), tr('Hacia'), tr('Monto'), tr('Motivo'), tr('Voto/Acta')]);
  for (final t in [...l.trasladosDepto]..sort((a, b) => porFecha(a.fecha, b.fecha))) {
    td.filas.add([
      t.fecha, l.nombreDepto(t.desdeId), l.nombreDepto(t.haciaId), Dinero(t.monto), t.motivo, t.voto,
    ]);
  }

  final tc = Hoja(tr('Traslados cuentas'),
      [tr('Fecha'), tr('Sale de'), tr('Entra a'), tr('Monto'), tr('Referencia'), tr('Descripción'), tr('Fecha en banco')]);
  for (final t in [...l.trasladosCuenta]..sort((a, b) => porFecha(a.fecha, b.fecha))) {
    tc.filas.add([
      t.fecha, l.nombreCuenta(t.desdeId), l.nombreCuenta(t.haciaId), Dinero(t.monto),
      t.referencia, t.descripcion, t.fechaBanco,
    ]);
  }

  final dep = Hoja(tr('Departamentos'), [
    tr('Departamento'), tr('Director(a)'), tr('Método'), '%', tr('Saldo inicial'), tr('Asignado'), tr('Designado'),
    tr('Traslados'), tr('Gastos'), tr('Saldo'), tr('Estado'),
  ]);
  for (final s in calc.departamentos(12)) {
    dep.filas.add([
      s.depto.rotulo, s.depto.director, trDato(s.depto.metodo), Porciento(s.porcentajeEfectivo),
      Dinero(s.depto.inicial), Dinero(s.asignado), Dinero(s.designado),
      Dinero(s.trasladosNetos), Dinero(s.gastos), Dinero(s.saldo), trDato(s.estado),
    ]);
  }

  final cue = Hoja(tr('Cuentas'), [tr('Cuenta'), tr('Tipo'), tr('Saldo inicial'), ...meses]);
  for (final c in l.cuentas) {
    cue.filas.add([
      c.rotulo, trDato(c.tipo), Dinero(c.inicial),
      for (var m = 1; m <= 12; m++) Dinero(calc.saldoCuenta(c.id, m)),
    ]);
  }

  final rem = Hoja(tr('Remesas'), [
    tr('Mes'), tr('Diezmos'), tr('Ofrendas al campo'), tr('Misión Mundial'), tr('Radio Amanecer'),
    ...destinos, tr('Total'),
    tr('Remitido'), tr('Pendiente acumulado'),
  ]);
  for (var m = 1; m <= 12; m++) {
    final r = calc.remesa(m);
    rem.filas.add([
      meses[m - 1], Dinero(r.diezmos), Dinero(r.ofrendasCampo), Dinero(r.mundial),
      Dinero(r.radio), for (final n in destinos) Dinero(r.otros[n] ?? 0), Dinero(r.total), Dinero(r.remitido), Dinero(r.pendienteAcumulado),
    ]);
  }

  Hoja matriz(String nombre, String primera, Map<String, String> filas,
      Map<String, int> Function(int) delMes) {
    final h = Hoja(nombre, [primera, ...meses, tr('Total')]);
    final porMes = [for (var m = 1; m <= 12; m++) delMes(m)];
    filas.forEach((id, n) {
      final valores = [for (final m in porMes) m[id] ?? 0];
      final total = valores.fold<int>(0, (a, b) => a + b);
      h.filas.add([n, for (final v in valores) Dinero(v), Dinero(total)]);
    });
    return h;
  }

  final hojas = [
    ing, egr, td, tc, dep, cue, rem,
    matriz(tr('Anual por concepto'), tr('Concepto'), {for (final c in l.conceptos) c.id: c.rotulo},
        (m) => calc.ingresosPorConcepto(m, m)),
    matriz(tr('Anual por categoría'), tr('Categoría'), {for (final c in l.categorias) c.id: c.rotulo},
        (m) => calc.egresosPorCategoria(m, m)),
    matriz(tr('Anual por departamento'), tr('Departamento'),
        {for (final d in l.departamentos) d.id: d.rotulo}, (m) => calc.gastosPorDepto(m, m)),
  ];
  return crearXlsx(hojas);
}
