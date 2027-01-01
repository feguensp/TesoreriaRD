// Archivo propio: la cola global de Almacen queda ligada a la zona de cada testWidgets.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/ui/formularios.dart';

void main() {
  testWidgets('Si falla la escritura, el egreso sigue en pantalla para reintentar', (t) async {
    // Sin cargar(): no hay carpeta de datos y la escritura falla.
    almacen.datos = Datos.inicial();
    await t.binding.setSurfaceSize(const Size(600, 2000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(home: FormEgreso()));
    await t.enterText(find.widgetWithText(TextField, 'Monto'), '100');
    for (var intento = 0; intento < 2; intento++) {
      await t.tap(find.text('Guardar'));
      await t.pumpAndSettle();
      expect(find.text('Nuevo egreso'), findsOneWidget);
      expect(find.textContaining('No se guardó'), findsOneWidget);
      expect(almacen.libro.egresos, isEmpty);
    }
  });
}
