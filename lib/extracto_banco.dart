// Lectura del estado de cuenta en CSV y propuesta de coincidencias. Sin dependencias de Flutter.
import 'dart:convert';
import 'dart:math';

import 'contabilidad.dart';
import 'formato.dart';
import 'idioma.dart';
import 'modelos.dart';

/// Filas de un CSV con comillas opcionales. El separador se deduce del contenido.
List<List<String>> leerCsv(List<int> bytes) {
  if (bytes.length > 1 && bytes[0] == 0x50 && bytes[1] == 0x4B) {
    throw FormatException(tr('Es un archivo de Excel. Ábralo y guárdelo como CSV.'));
  }
  if (bytes.length > 3 && String.fromCharCodes(bytes.take(4)) == '%PDF') {
    throw FormatException(tr('Es un PDF. Descargue el estado de cuenta en formato CSV.'));
  }
  String texto;
  try {
    texto = utf8.decode(bytes);
  } on FormatException {
    texto = latin1.decode(bytes); // Exportado desde Windows.
  }
  if (texto.startsWith('\uFEFF')) texto = texto.substring(1);
  if (texto.contains('\u0000')) throw FormatException(tr('El archivo no es un CSV de texto.'));

  List<List<String>> separar(String sep) {
    final filas = <List<String>>[];
    var fila = <String>[];
    final celda = StringBuffer();
    var comillas = false;
    void cerrarCelda() {
      fila.add(celda.toString().trim());
      celda.clear();
    }

    void cerrarFila() {
      cerrarCelda();
      if (fila.any((c) => c.isNotEmpty)) filas.add(fila);
      fila = [];
    }

    for (var i = 0; i < texto.length; i++) {
      final c = texto[i];
      if (comillas) {
        if (c != '"') {
          celda.write(c);
        } else if (i + 1 < texto.length && texto[i + 1] == '"') {
          celda.write('"');
          i++;
        } else {
          comillas = false;
        }
      } else if (c == '"' && celda.toString().trim().isEmpty) {
        celda.clear();
        comillas = true;
      } else if (c == sep) {
        cerrarCelda();
      } else if (c == '\n' || c == '\r') {
        cerrarFila();
      } else {
        celda.write(c);
      }
    }
    cerrarFila();
    return filas;
  }

  // El separador correcto es el que da más filas con el mismo número de columnas.
  var mejor = <List<String>>[];
  var puntos = 0;
  for (final sep in [',', ';', '\t', '|']) {
    final filas = separar(sep);
    final cuenta = <int, int>{};
    for (final f in filas.where((f) => f.length > 1)) {
      cuenta[f.length] = (cuenta[f.length] ?? 0) + 1;
    }
    for (final e in cuenta.entries) {
      final p = e.value * 100 + (e.key < 99 ? e.key : 99);
      if (p > puntos) {
        puntos = p;
        mejor = filas;
      }
    }
  }
  if (mejor.isEmpty) throw FormatException(tr('No se encontraron columnas en el archivo.'));
  return mejor;
}

enum Columna {
  fecha('Fecha', r'fecha|date'),
  descripcion('Descripción', r'descrip|concepto|detalle|transacci'),
  referencia('Referencia', r'referencia|ref\b|cheque|documento|serial|n[uú]mero'),
  debito('Débito / retiro', r'd[eé]bito|retiro|cargo'),
  credito('Crédito / depósito', r'cr[eé]dito|dep[oó]sito|abono'),
  monto('Monto con signo', r'monto|importe|valor|amount');

  const Columna(this.titulo, this.patron);
  final String titulo;
  final String patron;
}

/// Qué columna del archivo contiene cada dato y en qué fila están los títulos (-1: no hay).
class Formato {
  Formato(this.encabezado, this.columnas);
  int encabezado;
  Map<Columna, int> columnas;

  bool get completo =>
      columnas.containsKey(Columna.fecha) &&
      (columnas.containsKey(Columna.monto) ||
          columnas.containsKey(Columna.debito) && columnas.containsKey(Columna.credito));

  factory Formato.detectar(List<List<String>> filas) {
    for (var f = 0; f < min(filas.length, 40); f++) {
      final columnas = <Columna, int>{};
      final usadas = <int>{};
      for (final c in Columna.values) {
        for (var i = 0; i < filas[f].length; i++) {
          if (usadas.contains(i)) continue;
          if (RegExp(c.patron, caseSensitive: false).hasMatch(filas[f][i])) {
            columnas[c] = i;
            usadas.add(i);
            break;
          }
        }
      }
      // Con débito y crédito, una columna «monto» suele ser otro dato.
      if (columnas.containsKey(Columna.debito) && columnas.containsKey(Columna.credito)) {
        columnas.remove(Columna.monto);
      }
      final formato = Formato(f, columnas);
      if (formato.completo) return formato;
    }
    return Formato(-1, {});
  }
}

class LineaBanco {
  LineaBanco(this.fila, this.fecha, this.monto, this.descripcion, this.referencia);
  final int fila; // número de fila con datos del archivo, desde 1
  final DateTime fecha;
  final int monto; // > 0 entra, < 0 sale
  final String descripcion;
  final String referencia;
}

class Extraccion {
  final lineas = <LineaBanco>[];
  final ilegibles = <int>[];
}

DateTime? _fecha(String texto, {required bool mesPrimero}) {
  int? anio, mes, dia;
  final iso = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?!\d)').firstMatch(texto);
  final corta = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4}|\d{2})(?!\d)').firstMatch(texto);
  if (iso != null) {
    anio = int.parse(iso[1]!);
    mes = int.parse(iso[2]!);
    dia = int.parse(iso[3]!);
  } else if (corta != null) {
    dia = int.parse(corta[mesPrimero ? 2 : 1]!);
    mes = int.parse(corta[mesPrimero ? 1 : 2]!);
    anio = int.parse(corta[3]!);
    if (anio < 100) anio += 2000;
  } else {
    return null;
  }
  final f = DateTime(anio, mes, dia);
  return f.month == mes && f.day == dia ? f : null;
}

/// Acepta además (100.00), 100.00- y +100.00. Lo dudoso devuelve null.
int? _monto(String texto) {
  var s = texto.replaceAll(RegExp(r'\s|DOP', caseSensitive: false), '');
  var negativo = false;
  if (s.startsWith('(') && s.endsWith(')')) {
    negativo = true;
    s = s.substring(1, s.length - 1);
  } else if (s.endsWith('-')) {
    negativo = true;
    s = s.substring(0, s.length - 1);
  } else if (s.startsWith('+')) {
    s = s.substring(1);
  }
  final v = leerMonto(s);
  return v == null ? null : (negativo ? -v.abs() : v);
}

Extraccion extraer(List<List<String>> filas, Formato formato) {
  final col = formato.columnas;
  String celda(List<String> f, Columna c) {
    final i = col[c];
    return i == null || i >= f.length ? '' : f[i];
  }

  final datos = [
    for (var i = formato.encabezado + 1; i < filas.length; i++) (i + 1, filas[i]),
  ];
  // Se asume día/mes. Solo se invierte si así ninguna fecha queda imposible.
  final textos = [
    for (final (_, f) in datos)
      if (RegExp(r'^\d{1,2}[-/.]\d{1,2}[-/.]\d').hasMatch(celda(f, Columna.fecha)))
        celda(f, Columna.fecha),
  ];
  final mesPrimero =
      textos.any((t) => _fecha(t, mesPrimero: false) == null) &&
      textos.every((t) => _fecha(t, mesPrimero: true) != null);

  final r = Extraccion();
  for (final (n, f) in datos) {
    final fecha = _fecha(celda(f, Columna.fecha), mesPrimero: mesPrimero);
    int? monto;
    if (col.containsKey(Columna.monto)) {
      monto = _monto(celda(f, Columna.monto));
    } else {
      final d = celda(f, Columna.debito), c = celda(f, Columna.credito);
      final debito = d.isEmpty || d == '-' ? 0 : _monto(d);
      final credito = c.isEmpty || c == '-' ? 0 : _monto(c);
      if (debito != null && credito != null) monto = credito.abs() - debito.abs();
    }
    if (fecha == null || monto == null || monto == 0) {
      r.ilegibles.add(n);
      continue;
    }
    r.lineas.add(
      LineaBanco(n, fecha, monto, celda(f, Columna.descripcion), celda(f, Columna.referencia)),
    );
  }
  return r;
}

/// Una línea del banco con las partidas del libro que la explican.
class Coincidencia {
  Coincidencia(this.linea, this.partidas, {required this.segura, required this.sinImpuesto});
  final LineaBanco linea;
  final List<Partida> partidas;

  /// Solo hay una opción posible y cercana, o coincide la referencia.
  final bool segura;

  /// El banco muestra el pago sin el impuesto, que irá en otra línea.
  final bool sinImpuesto;
}

class Propuesta {
  final coincidencias = <Coincidencia>[];
  final sinRegistro = <LineaBanco>[];
  var yaConciliadas = 0;
  var otroAnio = 0;
}

class _Grupo {
  final partidas = <Partida>[];
  int get monto => partidas.fold(0, (s, p) => s + p.monto);
  int get impuesto => partidas.fold(0, (s, p) => s + p.impuesto);
  DateTime get fecha => partidas.first.fecha;
}

List<_Grupo> _agrupar(List<Partida> partidas) {
  final mapa = <String, _Grupo>{};
  for (final p in partidas) {
    (mapa[p.grupo.isEmpty ? p.id : 'sobre-${p.grupo}'] ??= _Grupo()).partidas.add(p);
  }
  return mapa.values.toList();
}

bool _mismaReferencia(LineaBanco l, _Grupo g) {
  final texto = RegExp(r'\d+')
      .allMatches('${l.referencia} ${l.descripcion}')
      .map((m) => BigInt.parse(m[0]!))
      .toSet();
  return g.partidas.any((p) {
    final numeros = RegExp(r'\d+').allMatches(p.referencia).map((m) => BigInt.parse(m[0]!));
    // Un número corto puede coincidir por azar.
    return numeros.any((n) => n >= BigInt.from(100) && texto.contains(n));
  });
}

Propuesta proponer(Calculo calc, String cuentaId, List<LineaBanco> lineas) {
  final r = Propuesta();
  final anio = calc.libro.anio;
  final libres = <LineaBanco>[];

  // Al importar otra vez el mismo archivo, no se vuelve a ofrecer lo ya conciliado.
  final marcadas = _agrupar(calc.marcadas(cuentaId));
  for (final l in lineas) {
    if (l.fecha.year != anio && l.fecha.year != anio + 1) {
      r.otroAnio++;
      continue;
    }
    final i = marcadas.indexWhere(
      (g) =>
          g.partidas.every((p) => fechaIso(p.fechaBanco!) == fechaIso(l.fecha)) &&
          (g.monto == l.monto || g.impuesto > 0 && g.monto + g.impuesto == l.monto),
    );
    if (i < 0) {
      libres.add(l);
    } else {
      marcadas.removeAt(i);
      r.yaConciliadas++;
    }
  }

  final pares = <({LineaBanco linea, _Grupo grupo, int dias, bool ref, bool sinImpuesto})>[];
  for (final l in libres) {
    for (final g in _agrupar(calc.sinBanco(cuentaId))) {
      final exacto = g.monto == l.monto;
      final sinImpuesto = !exacto && g.impuesto > 0 && g.monto + g.impuesto == l.monto;
      if (!exacto && !sinImpuesto) continue;
      final dias = DateTime.utc(l.fecha.year, l.fecha.month, l.fecha.day)
          .difference(DateTime.utc(g.fecha.year, g.fecha.month, g.fecha.day))
          .inDays;
      // Un cheque puede tardar meses; un registro puede anotarse unos días tarde.
      if (dias < -10 || dias > 180) continue;
      pares.add((
        linea: l,
        grupo: g,
        dias: dias.abs(),
        ref: _mismaReferencia(l, g),
        sinImpuesto: sinImpuesto,
      ));
    }
  }
  String clave(_Grupo g) => g.partidas.first.id;
  final opcionesLinea = <LineaBanco, int>{}, opcionesGrupo = <String, int>{};
  for (final p in pares) {
    opcionesLinea.update(p.linea, (n) => n + 1, ifAbsent: () => 1);
    opcionesGrupo.update(clave(p.grupo), (n) => n + 1, ifAbsent: () => 1);
  }
  pares.sort((a, b) {
    if (a.ref != b.ref) return a.ref ? -1 : 1;
    if (a.dias != b.dias) return a.dias.compareTo(b.dias);
    if (a.sinImpuesto != b.sinImpuesto) return a.sinImpuesto ? 1 : -1;
    return a.linea.fila.compareTo(b.linea.fila);
  });
  final lineasUsadas = <LineaBanco>{};
  final gruposUsados = <String>{};
  for (final p in pares) {
    if (lineasUsadas.contains(p.linea) || gruposUsados.contains(clave(p.grupo))) continue;
    lineasUsadas.add(p.linea);
    gruposUsados.add(clave(p.grupo));
    final unica = opcionesLinea[p.linea] == 1 && opcionesGrupo[clave(p.grupo)] == 1;
    r.coincidencias.add(
      Coincidencia(
        p.linea,
        p.grupo.partidas,
        segura: p.ref || unica && p.dias <= 10,
        sinImpuesto: p.sinImpuesto,
      ),
    );
  }
  r.coincidencias.sort((a, b) => a.linea.fecha.compareTo(b.linea.fecha));
  r.sinRegistro.addAll(libres.where((l) => !lineasUsadas.contains(l)));
  return r;
}

/// Anota la fecha del banco. Las partidas se buscan de nuevo en el libro vigente.
void conciliar(Calculo calc, String cuentaId, Iterable<Coincidencia> elegidas) {
  final vigentes = {for (final p in calc.sinBanco(cuentaId)) p.id: p};
  for (final c in elegidas) {
    for (final p in c.partidas) {
      final actual = vigentes[p.id];
      if (actual == null || actual.monto != p.monto) {
        throw StateError(tr('El libro cambió mientras revisaba. Vuelva a importar el archivo.'));
      }
      actual.marcar(c.linea.fecha);
    }
  }
}
