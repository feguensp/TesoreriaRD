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
  final x = v * 100;
  return x == x.roundToDouble() ? '${x.round()}%' : '${x.toStringAsFixed(2)}%';
}

/// Acepta "1,250.50", "1250.5" o "RD$ 1,250". Devuelve centavos.
int? leerMonto(String texto) {
  final limpio = texto.replaceAll('RD', '').replaceAll('\$', '').replaceAll(',', '').replaceAll(' ', '');
  if (limpio.isEmpty) return null;
  final v = double.tryParse(limpio);
  if (v == null || !v.isFinite) return null;
  return (v * 100).round();
}

String montoEditable(int centavos) => (centavos / 100).toStringAsFixed(2);

String periodo(int mes, int anio) => '${meses[mes - 1]} $anio';
