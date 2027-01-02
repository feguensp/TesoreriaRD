import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/gestion.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/ui/conteo.dart';
import 'package:tesoreria_rd/ui/cultos.dart';
import 'package:tesoreria_rd/ui/gestion_local.dart';

void main() {
  setUp(() {
    almacen.datos = Datos.inicial();
    almacen.mes = 1;
    final l = almacen.libro;
    final fecha = DateTime(l.anio, 1, 2);
    for (final id in ['uno', 'dos']) {
      l.ingresos.add(
        Ingreso(
          id: id,
          fecha: fecha,
          sobreId: id,
          aportante: 'Privado',
          personaId: id,
          cuentaId: 'caja',
          conceptoId: idDiezmo,
          monto: 10000,
        ),
      );
      l.conteos.add(Conteo(id: id, fecha: fecha, cantidades: {100: 1}));
    }
    almacen.datos.confirmarLote('T', l.conteos.first, 'Mañana', 'A', 'B', {'uno'});
  });
  testWidgets('Pantallas de gestión en teléfono estrecho', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 720);
    addTearDown(t.view.reset);
    for (final s in Seccion.values) {
      await t.pumpWidget(MaterialApp(home: GestionLocal(s, key: ValueKey(s))));
      await t.pump();
      expect(find.text(s.titulo), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });
  testWidgets('Solo se ofrecen sobres pendientes del segundo culto', (t) async {
    final fecha = almacen.libro.conteos.first.fecha;
    expect(totalSobres(fecha, conteo: 'uno'), 10000);
    expect(totalSobres(fecha), 10000);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: VistaCultos())));
    await t.tap(find.text('Cuadrar'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(CheckboxListTile), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(almacen.datos.tipo('Lote').length, 1);
  });
  testWidgets('El conteo auxiliar oculta sobres y exportación', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(420, 2200);
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: FormConteo(auxiliar: true)));
    expect(find.text('Culto'), findsOneWidget);
    expect(find.textContaining('En sobres'), findsNothing);
    expect(find.byTooltip('Informe en PDF'), findsNothing);
    expect(find.textContaining('Privado'), findsNothing);
  });
  testWidgets('Revisar destinatario y cancelar sin exportar', (t) async {
    await t.pumpWidget(const MaterialApp(home: GestionLocal(Seccion.aportes)));
    await t.tap(find.text('Elegir a la persona'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'UNO');
    await t.pumpAndSettle();
    expect(find.text('dos'), findsNothing);
    await t.tap(find.text('uno'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    expect(find.text('Verifique el destinatario'), findsOneWidget);
    for (final x in ['Privado', 'uno', '1 sobre', 'Es para Privado']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    expect(find.text('dos'), findsNothing);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
  });
}
