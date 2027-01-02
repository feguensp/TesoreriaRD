// Lee una lista de personas pegada o de un archivo .txt, .csv o .xlsx. Sin dependencias de Flutter.
import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:math';
import 'dart:typed_data';

import 'aportantes.dart';
import 'extracto_banco.dart' show leerCsv;
import 'idioma.dart';

const maximoPersonas = 3000;
const _maximoDescomprimido = 40000000;

typedef PersonaLeida = ({String nombres, String apellido, String codigo});

class ListaLeida {
  const ListaLeida(this.personas, {this.enColumnas = false});
  final List<PersonaLeida> personas;

  /// El nombre y el apellido venían en columnas distintas, así que pueden estar al revés.
  final bool enColumnas;
}

ListaLeida leerListaDeArchivo(List<int> bytes) {
  bool empieza(List<int> marca) =>
      bytes.length >= marca.length &&
      [for (var i = 0; i < marca.length; i++) bytes[i] == marca[i]].every((x) => x);
  if (empieza(const [0xD0, 0xCF, 0x11, 0xE0])) {
    throw FormatException(
      tr('Es un archivo de Excel antiguo (.xls). Ábralo y guárdelo como .xlsx.'),
    );
  }
  if (empieza(const [0x50, 0x4B])) return _interpretar(leerXlsx(bytes));
  if (empieza(const [0xFF, 0xFE])) {
    // «Texto Unicode» de Excel.
    return leerListaDeTexto(
      String.fromCharCodes([
        for (var i = 2; i + 1 < bytes.length; i += 2) bytes[i] | bytes[i + 1] << 8,
      ]),
    );
  }
  String texto;
  try {
    texto = utf8.decode(bytes);
  } on FormatException {
    texto = latin1.decode(bytes); // Guardado desde Windows.
  }
  if (texto.contains('\u0000') || texto.startsWith('%PDF')) {
    throw FormatException(tr('Use un archivo .txt, .csv o .xlsx.'));
  }
  return leerListaDeTexto(texto);
}

ListaLeida leerListaDeTexto(String texto) {
  if (texto.startsWith('\uFEFF')) texto = texto.substring(1);
  final lineas = const LineSplitter().convert(texto).where((x) => x.trim().isNotEmpty).toList();
  if (!lineas.any((x) => RegExp(r'[,;\t|]').hasMatch(x))) {
    return _interpretar([for (final x in lineas) [x]]);
  }
  // «Ruiz, Ana» lleva el apellido delante; «Ana,Ruiz» y las demás columnas, el nombre.
  final conComa = lineas.where((x) => RegExp(r'^[^",;\t|]+, +[^",;\t|]+$').hasMatch(x)).length;
  return _interpretar(leerCsv(utf8.encode(texto)), apellidoDelante: conComa * 2 > lineas.length);
}

final _tituloNombre = RegExp(
  r'^((primer |segundo )?nombres?|nombres? y apellidos?|nombre completo|(first |full )?name|prenoms?|nom complet)$',
);
final _tituloApellido = RegExp(
  r'^((primer |segundo )?apellidos?|last name|surname|nom|nom de famille)$',
);
final _tituloCodigo = RegExp(r'^(codigo|code)$');

ListaLeida _interpretar(List<List<String>> filas, {bool apellidoDelante = false}) {
  var nombre = <int>[], apellido = <int>[], codigo = <int>[];
  var desde = 0;
  for (var f = 0; f < min(filas.length, 10); f++) {
    final titulos = [for (final c in filas[f]) sinAcentos(c)];
    List<int> donde(RegExp r) => [for (final (i, t) in titulos.indexed) if (r.hasMatch(t)) i];
    nombre = donde(_tituloNombre);
    apellido = donde(_tituloApellido);
    codigo = donde(_tituloCodigo);
    if (nombre.isEmpty) {
      // Una sola columna con el nombre completo.
      nombre = apellido;
      apellido = [];
    }
    if (nombre.isNotEmpty) {
      desde = f + 1;
      break;
    }
  }
  final conTitulos = nombre.isNotEmpty;
  var enColumnas = conTitulos && apellido.isNotEmpty;
  final personas = <PersonaLeida>[];
  for (final fila in filas.skip(desde)) {
    String n, a = '', c = '';
    if (conTitulos) {
      String unir(List<int> columnas) =>
          [for (final i in columnas) if (i < fila.length) fila[i].trim()].join(' ').trim();
      n = unir(nombre);
      a = unir(apellido);
      c = unir(codigo);
    } else {
      // Sin títulos: los teléfonos, correos y números de orden no son nombres.
      final celdas = <String>[];
      final unica = fila.where((x) => x.trim().isNotEmpty).length == 1;
      for (final x in fila) {
        final t = x
            .replaceFirst(RegExp(r'^\s*(\d+\s*[.)\-]|[-•*])\s+'), '')
            .replaceFirst(RegExp(r'[\s:,-]*[+(]?\d[\d\s().-]{6,}$'), '') // teléfono al final
            .trim();
        if (c.isEmpty && RegExp(r'^[A-Za-z]\d{1,9}$').hasMatch(t)) {
          c = t;
        } else if (t.isNotEmpty && !RegExp(unica ? '@' : r'[\d@]').hasMatch(t)) {
          celdas.add(t);
        }
      }
      if (celdas.isEmpty) continue;
      n = celdas.first;
      a = celdas.skip(1).join(' ');
      if (a.isNotEmpty) enColumnas = true;
      if (apellidoDelante && a.isNotEmpty) (n, a) = (a, n);
    }
    if (n.isEmpty) (n, a) = (a, '');
    if (!RegExp(r'\p{L}', unicode: true).hasMatch(n)) continue;
    if (a.isEmpty) (n, a) = dividirNombre(n);
    String corto(String s) => s.length > 80 ? s.substring(0, 80).trim() : s;
    personas.add((nombres: corto(n), apellido: corto(a), codigo: corto(c)));
    if (personas.length > maximoPersonas) {
      throw FormatException(
        tr('La lista pasa de {0} nombres. Divídala en partes.', [maximoPersonas]),
      );
    }
  }
  if (personas.isEmpty) throw FormatException(tr('No se encontraron nombres en la lista.'));
  return ListaLeida(personas, enColumnas: enColumnas);
}

/// Celdas de la primera hoja de un .xlsx.
List<List<String>> leerXlsx(List<int> bytes) {
  final danado = FormatException(tr('El archivo está dañado o no es de Excel.'));
  final Map<String, String> partes;
  try {
    partes = _descomprimir(Uint8List.fromList(bytes));
  } on FormatException {
    rethrow;
  } catch (_) {
    throw danado;
  }
  final hojas = partes.keys.where((n) => n.startsWith('xl/worksheets/')).toList()..sort();
  if (hojas.isEmpty) throw danado;
  // La primera hoja del libro no siempre es sheet1.xml.
  var hoja = hojas.first;
  final id = RegExp(r'<(?:\w+:)?sheet\b[^>]*?\br:id="([^"]+)"').firstMatch(partes['xl/workbook.xml'] ?? '')?[1];
  for (final r in RegExp(r'<Relationship\b[^>]*>').allMatches(partes['xl/_rels/workbook.xml.rels'] ?? '')) {
    if (id == null || !r[0]!.contains('Id="$id"')) continue;
    final destino = RegExp(r'Target="([^"]+)"').firstMatch(r[0]!)?[1] ?? '';
    final ruta = destino.startsWith('/') ? destino.substring(1) : 'xl/$destino';
    if (partes.containsKey(ruta)) hoja = ruta;
  }
  String textos(String xml) => [
    // La guía fonética (rPh) no es parte del texto.
    for (final t in RegExp(r'<(?:\w+:)?t(?:\s[^>]*)?>([^<]*)</(?:\w+:)?t>')
        .allMatches(xml.replaceAll(RegExp(r'<(?:\w+:)?rPh\b.*?</(?:\w+:)?rPh>', dotAll: true), '')))
      _sinXml(t[1]!),
  ].join();
  final comunes = [
    for (final s in RegExp(r'<(?:\w+:)?si(?:\s[^>]*)?(?:/>|>(.*?)</(?:\w+:)?si>)', dotAll: true)
        .allMatches(partes['xl/sharedStrings.xml'] ?? ''))
      textos(s[1] ?? ''),
  ];
  final filas = <List<String>>[];
  for (final f in RegExp(r'<(?:\w+:)?row\b(?:[^>]*[^/])?>(.*?)</(?:\w+:)?row>', dotAll: true)
      .allMatches(partes[hoja]!)) {
    final fila = <String>[];
    for (final c in RegExp(r'<(?:\w+:)?c\b([^>]*?)(?:/>|>(.*?)</(?:\w+:)?c>)', dotAll: true)
        .allMatches(f[1]!)) {
      final atributos = c[1]!, dentro = c[2] ?? '';
      final letras = RegExp(r'\br="([A-Z]{1,3})\d+"').firstMatch(atributos)?[1];
      final columna = letras == null
          ? fila.length
          : letras.codeUnits.fold(0, (a, x) => a * 26 + x - 64) - 1;
      if (columna >= 200) continue;
      while (fila.length <= columna) {
        fila.add('');
      }
      final tipo = RegExp(r'\bt="(\w+)"').firstMatch(atributos)?[1];
      final v = RegExp(r'<(?:\w+:)?v>([^<]*)<').firstMatch(dentro)?[1] ?? '';
      final i = int.tryParse(v) ?? -1;
      fila[columna] = switch (tipo) {
        's' => i >= 0 && i < comunes.length ? comunes[i] : '',
        'inlineStr' => textos(dentro),
        _ => _sinXml(v),
      }.trim();
    }
    if (fila.any((x) => x.isNotEmpty)) filas.add(fila);
  }
  return filas;
}

String _sinXml(String s) => s.replaceAllMapped(
  RegExp(r'&(?:#x([0-9A-Fa-f]{1,6})|#(\d{1,7})|(amp|lt|gt|quot|apos));'),
  (m) {
    final n = m[1] != null ? int.parse(m[1]!, radix: 16) : int.tryParse(m[2] ?? '');
    if (n != null) return n <= 0x10FFFF ? String.fromCharCode(n) : '';
    return const {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'"}[m[3]]!;
  },
);

/// Solo las partes de texto que hacen falta, con un límite para no agotar la memoria.
Map<String, String> _descomprimir(Uint8List b) {
  final d = ByteData.sublistView(b);
  int n16(int i) => d.getUint16(i, Endian.little);
  int n32(int i) => d.getUint32(i, Endian.little);
  var fin = b.length - 22;
  while (n32(fin) != 0x06054b50) {
    fin--; // Al llegar a un índice negativo, el archivo no es un ZIP.
  }
  final partes = <String, String>{};
  var i = n32(fin + 16), total = 0;
  for (var n = n16(fin + 10); n > 0; n--) {
    final metodo = n16(i + 10), tamano = n32(i + 20), origen = n32(i + 42);
    final largo = n16(i + 28);
    final nombre = utf8.decode(b.sublist(i + 46, i + 46 + largo), allowMalformed: true);
    i += 46 + largo + n16(i + 30) + n16(i + 32);
    if (!RegExp(r'^xl/(workbook\.xml|_rels/workbook\.xml\.rels|sharedStrings\.xml|worksheets/[^/]+\.xml)$')
        .hasMatch(nombre)) {
      continue;
    }
    final inicio = origen + 30 + n16(origen + 26) + n16(origen + 28);
    final datos = Uint8List.sublistView(b, inicio, inicio + tamano);
    final salida = _Limite(() => total, (v) => total = v);
    if (metodo == 8) {
      // En trozos: el límite actúa antes de descomprimir todo.
      final entrada = ZLibDecoder(raw: true).startChunkedConversion(salida);
      for (var p = 0; p < datos.length; p += 16384) {
        entrada.add(Uint8List.sublistView(datos, p, min(p + 16384, datos.length)));
      }
      entrada.close();
    } else {
      salida.add(datos);
    }
    partes[nombre] = utf8.decode(salida.bytes.takeBytes(), allowMalformed: true);
  }
  return partes;
}

class _Limite implements Sink<List<int>> {
  _Limite(this.total, this.sumar);
  final int Function() total;
  final void Function(int) sumar;
  final bytes = BytesBuilder();
  @override
  void add(List<int> trozo) {
    sumar(total() + trozo.length);
    if (total() > _maximoDescomprimido) {
      throw FormatException(tr('El archivo es demasiado grande. Deje solo la lista de nombres.'));
    }
    bytes.add(trozo);
  }

  @override
  void close() {}
}
