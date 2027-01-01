// Archivo propio: la cola global de Almacen queda ligada a la zona de cada testWidgets.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/ui/ajustes.dart';

void main() {
  testWidgets('Un porcentaje ilegible se rechaza en vez de guardarse como cero', (t) async {
    almacen.datos = Datos.inicial();
    await t.binding.setSurfaceSize(const Size(600, 1800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(home: FormConfig(Tipo.conceptos, id: idDiezmo)));
    await t.enterText(find.widgetWithText(TextField, '% Asociación / Misión'), '1oo');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(find.textContaining('Porcentaje no válido: 1oo'), findsOneWidget);
    expect(almacen.libro.conceptos.firstWhere((c) => c.id == idDiezmo).campo, 1);
  });
}
