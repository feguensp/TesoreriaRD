import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/ui/formularios.dart';

import 'ayuda.dart';

void main() {
  testWidgets('Editar desde la segunda línea muestra el sobre completo', (tester) async {
    almacen.datos = Datos.inicial();
    final l = almacen.libro;
    Ingreso linea(String id, String tipo) => Ingreso(
      id: id,
      sobreId: 'sobre',
      conceptoId: tipo,
      cuentaId: 'caja',
      fecha: DateTime(l.anio),
      monto: 10000,
    );
    l.ingresos.addAll([linea('1', idDiezmo), linea('2', 'ofrenda')]);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(600, 1800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: FormIngreso(original: l.ingresos.last)));
    expect(campo('Monto'), findsNWidgets(2));
    expect(find.text('200.00'), findsOneWidget);
    await tester.tap(find.byTooltip('Anular sobre completo (2 líneas)'));
    await tester.pumpAndSettle();
    expect(find.text('Anular sobre completo (2 líneas)'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(l.ingresos.length, 2);
  });
}
