import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/ui/ajustes.dart';
import 'package:tesoreria_rd/ui/conteo.dart';
import 'package:tesoreria_rd/ui/formularios.dart';
import 'package:tesoreria_rd/ui/iglesia.dart';

import 'ayuda.dart';

void main() {
  setUp(datosDePrueba);

  Future<void> abrir(WidgetTester t, Widget pantalla) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 4000);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: pantalla));
    await t.pumpAndSettle();
  }

  /// El teclado que recibe Android al tocar el campo.
  Future<String> teclado(WidgetTester t, Finder f) async {
    await t.showKeyboard(f);
    return (t.testTextInput.setClientArgs!['inputType'] as Map)['name'] as String;
  }

  const numero = 'TextInputType.number';

  testWidgets('Los campos de números abren el teclado numérico', (t) async {
    for (final (pantalla, campos) in [
      (const FormIngreso(), ['Diezmo', 'Ofrenda']),
      (const FormEgreso(), ['¿Cuánto se pagó?']),
      (const FormTrasladoDepto(), ['Monto']),
      (const FormTrasladoCuenta(), ['Monto']),
      (const FormConteo(), ['Transferencias', 'Cheques']),
      (const FormIglesia(), ['Zona']),
      (const FormConfig(Tipo.cuentas), ['Saldo inicial al 1 de enero']),
      (const FormConfig(Tipo.conceptos), ['% Misión Mundial']),
    ]) {
      await abrir(t, pantalla);
      for (final c in campos) {
        expect(await teclado(t, campo(c)), numero, reason: '$pantalla, $c');
      }
    }
  });

  testWidgets('El teléfono abre el suyo y el número de cheque, el numérico', (t) async {
    await abrir(t, const FormIglesia());
    expect(await teclado(t, campo('Teléfono')), 'TextInputType.phone');
    expect(await teclado(t, campo('Nombre de la iglesia local')), 'TextInputType.text');
    await abrir(t, FormEgreso(original: almacen.libro.egresos.first));
    expect(await teclado(t, campo('Cheque No.')), numero);
  });
}
