import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/ui/formularios.dart';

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
    await tester.binding.setSurfaceSize(const Size(600, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: FormIngreso(original: l.ingresos.last)));
    expect(find.text('Monto'), findsNWidgets(2));
    expect(find.textContaining('Total del sobre'), findsOneWidget);
    await tester.tap(find.byTooltip('Anular sobre completo (2 líneas)'));
    await tester.pumpAndSettle();
    expect(find.text('Anular sobre completo (2 líneas)'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(l.ingresos.length, 2);
  });
}
