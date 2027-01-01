import 'idioma.dart';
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

/// «27/03/2027». En inglés lleva el nombre del mes: allí 03/04 se lee como 4 de marzo.
String fechaCorta(DateTime f) => segun(
  es: '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}',
  en: '${mesCorto(f.month)} ${f.day}, ${f.year}',
);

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

String get avisoMonto => tr('Monto no válido. Ejemplo: 1,250.50');

String montoEditable(int centavos) => (centavos / 100).toStringAsFixed(2);

/// «Marzo 2027», para títulos y selectores.
String periodo(int mes, int anio) => '${meses[mes - 1]} $anio';

/// «marzo 2027».
String periodoEnFrase(int mes, int anio) => '${mesEnFrase(mes)} $anio';

/// Mes dentro de una frase: «marzo», «March».
String mesEnFrase(int mes) => segun(es: meses[mes - 1].toLowerCase(), en: meses[mes - 1]);

/// «marzo de 2027».
String mesAnio(int mes, int anio) =>
    segun(es: '${mesEnFrase(mes)} de $anio', en: '${meses[mes - 1]} $anio');

/// «Marzo de 2027», al comienzo de una línea.
String mesAnioInicial(int mes, int anio) =>
    segun(es: '${meses[mes - 1]} de $anio', en: '${meses[mes - 1]} $anio');

/// Monto sin la moneda: 12,480.00 o −3,327.10.
String cifra(int centavos) =>
    rd(centavos).replaceFirst('RD\$ ', '').replaceFirst('-', '−');

List<String> get diasSemana => segun(
  es: const ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'],
  en: const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
);

/// «mar», «Mar».
String mesCorto(int mes) => mesEnFrase(mes).substring(0, 3);

/// «Sábado 27 de marzo».
String fechaLarga(DateTime f) => segun(
  es: '${diasSemana[f.weekday - 1]} ${diaDelMes(f)}',
  en: '${diasSemana[f.weekday - 1]}, ${diaDelMes(f)}',
);

/// «Sáb. 27 mar.»
String fechaBreve(DateTime f) {
  final dia = diasSemana[f.weekday - 1].substring(0, 3);
  return segun(es: '$dia. ${diaCorto(f)}', en: '$dia, ${diaCorto(f)}');
}

/// «27 mar.»
String diaCorto(DateTime f) =>
    segun(es: '${f.day} ${mesCorto(f.month)}.', en: '${mesCorto(f.month)} ${f.day}');

/// «20 de marzo».
String diaDelMes(DateTime f) => segun(
  es: '${f.day} de ${mesEnFrase(f.month)}',
  en: '${mesEnFrase(f.month)} ${f.day}',
);

/// Agrega el año a [diaDelMes] o [fechaLarga]: «20 de marzo de 2027».
String conAnio(String fecha, int anio) => segun(es: '$fecha de $anio', en: '$fecha, $anio');

/// «uno, dos y tres». Usa «e» delante del sonido i.
String enumerar(Iterable<String> partes) {
  final l = partes.toList();
  if (l.length < 2) return l.join();
  final e = RegExp(r'^h?[ií]', caseSensitive: false).hasMatch(l.last);
  final y = segun(es: e ? 'e' : 'y', en: 'and');
  return '${l.take(l.length - 1).join(', ')} $y ${l.last}';
}
