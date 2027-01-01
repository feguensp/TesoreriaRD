// Archivo propio: la cola global de Almacen queda ligada a la zona de cada testWidgets.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/ui/formularios.dart';

import 'ayuda.dart';

void main() {
  testWidgets('Si falla la escritura, el egreso sigue en pantalla para reintentar', (t) async {
    // Sin cargar(): no hay carpeta de datos y la escritura falla.
    almacen.datos = Datos.inicial();
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(600, 2000);
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: FormEgreso()));
    await t.enterText(campo('¿Cuánto se pagó?'), '100');
    for (var intento = 0; intento < 2; intento++) {
      await t.tap(find.text('Guardar gasto'));
      await t.pumpAndSettle();
      expect(find.text('Guardar gasto'), findsOneWidget);
      expect(find.textContaining('No se guardó'), findsOneWidget);
      expect(almacen.libro.egresos, isEmpty);
    }
  });
}
