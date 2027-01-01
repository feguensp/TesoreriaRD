import 'modelos.dart';

String rd(int centavos) {
  final signo = centavos < 0 ? '-' : '';
  final v = centavos.abs();
  final entero = (v ~/ 100).toString();
  final b = StringBuffer();
  for (var i = 0; i < entero.length; i++) {
    if (i > 0 && (entero.length - i) % 3 == 0) b.write(',');
    b.write(entero[i]);
  }
  return '${signo}RD\$ $b.${(v % 100).toString().padLeft(2, '0')}';
}

String fechaCorta(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}';

String pct(double v) {
  // 0.57 * 100 da 56.99999999999999.
  final x = (v * 10000).round() / 100;
  return x == x.roundToDouble() ? '${x.round()}%' : '${x.toStringAsFixed(2)}%';
}

/// Acepta "1,250.50", "1250.5", "250,50" (coma decimal) y "RD$ 1,250".
/// Devuelve centavos, o null si el texto es dudoso (por ejemplo "1.250,50").
int? leerMonto(String texto) {
  var s = texto.replaceAll('RD', '').replaceAll('\$', '').replaceAll(' ', '');
  final negativo = s.startsWith('-');
  if (negativo) s = s.substring(1);
  if (RegExp(r'^\d{1,3}(,\d{3})+(\.\d{0,2})?$').hasMatch(s)) {
    s = s.replaceAll(',', ''); // comas de miles
  } else if (RegExp(r'^\d+,\d{1,2}$').hasMatch(s)) {
    s = s.replaceAll(',', '.'); // coma decimal
  }
  if (!RegExp(r'^(\d+(\.\d{0,2})?|\.\d{1,2})$').hasMatch(s)) return null;
  final partes = s.split('.');
  final entero = partes[0].isEmpty ? '0' : partes[0];
  if (entero.length > 12) return null;
  final decimales = (partes.length > 1 ? partes[1] : '').padRight(2, '0');
  final centavos = int.parse(entero) * 100 + int.parse(decimales);
  return negativo ? -centavos : centavos;
}

/// Un campo opcional es válido si está vacío o si se entiende como monto.
bool montoValido(String texto) => texto.trim().isEmpty || leerMonto(texto) != null;

const String avisoMonto = 'Monto no válido. Ejemplo: 1,250.50';

String montoEditable(int centavos) => (centavos / 100).toStringAsFixed(2);

String periodo(int mes, int anio) => '${meses[mes - 1]} $anio';

/// Monto sin la moneda: 12,480.00 o −3,327.10.
String cifra(int centavos) =>
    rd(centavos).replaceFirst('RD\$ ', '').replaceFirst('-', '−');

const _dias = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

String mesCorto(int mes) => meses[mes - 1].substring(0, 3).toLowerCase();

/// «Sábado 27 de marzo».
String fechaLarga(DateTime f) =>
    '${_dias[f.weekday - 1]} ${f.day} de ${meses[f.month - 1].toLowerCase()}';

/// «Sáb. 27 mar.»
String fechaBreve(DateTime f) =>
    '${_dias[f.weekday - 1].substring(0, 3)}. ${f.day} ${mesCorto(f.month)}.';

/// «20 de marzo».
String diaDelMes(DateTime f) => '${f.day} de ${meses[f.month - 1].toLowerCase()}';

/// «uno, dos y tres». Usa «e» delante del sonido i.
String enumerar(Iterable<String> partes) {
  final l = partes.toList();
  if (l.length < 2) return l.join();
  final y = RegExp(r'^h?[ií]', caseSensitive: false).hasMatch(l.last) ? 'e' : 'y';
  return '${l.take(l.length - 1).join(', ')} $y ${l.last}';
}
