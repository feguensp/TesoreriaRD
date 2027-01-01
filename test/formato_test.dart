import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/formato.dart';

void main() {
  test('entiende punto decimal, coma decimal y miles', () {
    expect(leerMonto('250.50'), 25050);
    expect(leerMonto('250,50'), 25050);
    expect(leerMonto('250,5'), 25050);
    expect(leerMonto('1,250.50'), 125050);
    expect(leerMonto('1,250'), 125000);
    expect(leerMonto(r'RD$ 1,250,000.00'), 125000000);
    expect(leerMonto('.5'), 50);
    expect(leerMonto('-12.30'), -1230);
  });

  test('rechaza lo dudoso en vez de adivinar', () {
    for (final texto in ['', 'abc', '1.250,50', '1,25,0', '250.555', '12-3', '1,2500']) {
      expect(leerMonto(texto), isNull, reason: texto);
    }
  });

  test('un campo opcional admite vacío, no basura', () {
    expect(montoValido(''), isTrue);
    expect(montoValido('1.250,50'), isFalse);
  });

  test('lo que se muestra para editar se vuelve a leer igual', () {
    for (final c in [0, 5, 100, 123456789, -250]) {
      expect(leerMonto(montoEditable(c)), c);
    }
  });
}
