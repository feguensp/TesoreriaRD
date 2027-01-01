import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/contabilidad.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/tema.dart';
import 'package:tesoreria_acd/ui/ajustes.dart';
import 'package:tesoreria_acd/ui/comunes.dart';
import 'package:tesoreria_acd/ui/conteo.dart';
import 'package:tesoreria_acd/ui/editar_programa.dart';
import 'package:tesoreria_acd/ui/formularios.dart';
import 'package:tesoreria_acd/ui/gestion_local.dart';
import 'package:tesoreria_acd/ui/movimientos.dart';
import 'package:tesoreria_acd/ui/tablero.dart';

void main() {
  late Libro l;
  setUp(() {
    almacen.datos = Datos.inicial();
    almacen.listo = true;
    almacen.mes = 1;
    l = almacen.libro;
    l.ingresos.add(
      Ingreso(
        id: 'i',
        sobreId: 'i',
        recibo: '0001',
        fecha: DateTime(l.anio, 1, 2),
        conceptoId: idDiezmo,
        cuentaId: 'caja',
        monto: 100000,
      ),
    );
    l.egresos.add(
      Egreso(
        id: 'e',
        fecha: DateTime(l.anio, 1, 3),
        cuentaId: 'caja',
        categoriaId: l.categorias.firstWhere((c) => c.id != idRemesa).id,
        monto: 2500,
      ),
    );
  });

  Future<void> telefono(WidgetTester t, Widget pantalla, {double alto = 760, double letra = 1}) async {
    await t.binding.setSurfaceSize(Size(360, alto));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: temaTesoreria(Brightness.light),
        builder: (c, hijo) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)),
          child: hijo!,
        ),
        home: pantalla,
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('El tablero empieza por el cuadre y los pendientes; las tarjetas están en análisis', (
    t,
  ) async {
    await telefono(t, const PantallaTablero());
    double y(Finder f) => t.getTopLeft(f).dy;
    expect(find.byType(Dato), findsNothing);
    expect(y(find.byType(BarraCuadre)), lessThan(y(find.text('Pendiente de hacer'))));
    expect(y(find.text('Pendiente de hacer')), lessThan(y(find.text('Hacer un respaldo'))));
    await t.scrollUntilVisible(find.text('Ver análisis'), 200);
    await t.pumpAndSettle();
    await t.tap(find.text('Ver análisis'));
    await t.pumpAndSettle();
    expect(find.text('Análisis'), findsOneWidget);
    expect(find.byType(Dato), findsNWidgets(14));
    expect(t.takeException(), isNull);
  });

  testWidgets('La barra soporta ceros, negativos, descuadre y letra grande', (t) async {
    for (final (dinero, fondos, pendiente) in [
      (0, 0, 0),
      (12345678900, 9345678900, 3000000000),
      (-500, -1500, 1000),
      (5000, 3000, 1000),
    ]) {
      final r = Resumen()
        ..dinero = dinero
        ..fondos = fondos
        ..pendiente = pendiente;
      await telefono(t, Scaffold(body: SingleChildScrollView(child: BarraCuadre(r))), letra: 2);
      expect(find.text('Cuadrado'), r.cuadrado ? findsOneWidget : findsNothing);
      expect(find.textContaining('Descuadrado'), r.cuadrado ? findsNothing : findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('Cada pestaña de Registros ofrece solo los filtros que le sirven', (t) async {
    await telefono(t, const PantallaMovimientos());
    Future<void> abrirPanel() async {
      await t.tap(find.text('Filtrar'));
      await t.pumpAndSettle();
    }

    await abrirPanel();
    expect(find.text('Concepto'), findsOneWidget);
    expect(find.text('Categoría'), findsNothing);
    await t.tap(find.byType(DropdownButtonFormField<String>).last);
    await t.pumpAndSettle();
    await t.tap(find.text(l.conceptos[1].nombre).last);
    await t.pumpAndSettle();
    await t.tap(find.text('Ver registros'));
    await t.pumpAndSettle();
    expect(find.textContaining('0 registros'), findsOneWidget);
    expect(find.textContaining('Nada coincide'), findsOneWidget);
    expect(find.byType(InputChip), findsOneWidget);

    await t.tap(find.text('Egresos'));
    await t.pumpAndSettle();
    expect(find.byType(InputChip), findsNothing);
    expect(find.textContaining('1 registros'), findsOneWidget);
    await abrirPanel();
    expect(find.text('Concepto'), findsNothing);
    expect(find.text('Categoría'), findsOneWidget);
    await t.tap(find.text('Ver registros'));
    await t.pumpAndSettle();

    await t.tap(find.text('Ingresos'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Quitar filtro'));
    await t.pumpAndSettle();
    expect(find.textContaining('1 registros'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Concepto y monto comparten fila y el total sigue visible con el teclado', (t) async {
    await telefono(t, const FormIngreso(), letra: 1.3);
    await t.scrollUntilVisible(
      find.text('Monto'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(
      t.getTopLeft(find.ancestor(of: find.text('Monto'), matching: find.byType(TextField))).dy,
      t.getTopLeft(find.byType(DropdownButtonFormField<String>).first).dy,
    );
    await t.enterText(find.ancestor(of: find.text('Monto'), matching: find.byType(TextField)), '5600');
    t.view.viewInsets = FakeViewPadding(bottom: 300 * t.view.devicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    expect(find.textContaining('5,600.00'), findsOneWidget);
    expect(t.getBottomLeft(find.text('Guardar sobre')).dy, lessThan(460));
    expect(t.takeException(), isNull);
  });

  testWidgets('Agregar otro concepto va bajo el último concepto y antes de designar', (t) async {
    await telefono(t, const FormIngreso(), alto: 1400);
    final agregar = find.text('Agregar otro concepto');
    final designar = find.text('Designar a un departamento');
    double y(Finder f) => t.getTopLeft(f).dy;
    expect(y(agregar), greaterThan(y(find.text('Monto'))));
    expect(y(agregar), lessThan(y(designar)));
    await t.tap(agregar);
    await t.pumpAndSettle();
    expect(find.text('Monto'), findsNWidgets(2));
    expect(agregar, findsOneWidget);
    expect(y(agregar), greaterThan(y(find.text('Monto').last)));
    await t.tap(designar.last);
    await t.pumpAndSettle();
    expect(agregar, findsOneWidget);
    expect(y(agregar), greaterThan(y(find.text('Departamento designado (opcional)'))));
    expect(t.takeException(), isNull);
  });

  testWidgets('Nombres sin código y beneficiarios se autocompletan', (t) async {
    l.ingresos.first.aportante = 'María Gómez';
    l.egresos.first.beneficiario = 'Ferretería Central';
    await telefono(t, const FormIngreso());
    Finder campo(String e) =>
        find.ancestor(of: find.text(e), matching: find.byType(TextField));
    await t.enterText(campo('Aportante'), 'gom');
    await t.pumpAndSettle();
    expect(find.text('Sin código'), findsOneWidget);
    await t.tap(find.text('María Gómez'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(campo('Aportante')).controller!.text, 'María Gómez');
    await telefono(t, const FormEgreso());
    await t.enterText(campo('Beneficiario'), 'ferr');
    await t.pumpAndSettle();
    await t.tap(find.text('Ferretería Central'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(campo('Beneficiario')).controller!.text, 'Ferretería Central');
    expect(t.takeException(), isNull);
  });

  testWidgets('Salir con cambios pide confirmación en todos los formularios', (t) async {
    final formularios = <Widget>[
      const FormIngreso(),
      const FormEgreso(),
      const FormTrasladoDepto(),
      const FormTrasladoCuenta(),
      const FormConteo(),
      const FormIglesia(),
      const FormConfig(Tipo.departamentos),
      const EditarPrograma(clase: 'Egreso'),
    ];
    for (final f in formularios) {
      await telefono(
        t,
        Builder(
          key: UniqueKey(),
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => f)),
              child: const Text('Abrir'),
            ),
          ),
        ),
        alto: 2600,
      );
      Future<void> abrirForma() async {
        await t.tap(find.text('Abrir'));
        await t.pumpAndSettle();
      }

      // Sin cambios no estorba.
      await abrirForma();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Abrir'), findsOneWidget, reason: '$f sin cambios');

      await abrirForma();
      await t.enterText(find.byType(TextField).last, '7');
      await t.pump();
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.text('¿Salir sin guardar?'), findsOneWidget, reason: '$f');
      await t.tap(find.text('Seguir editando'));
      await t.pumpAndSettle();
      expect(find.text('7'), findsOneWidget, reason: '$f conserva lo escrito');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.tap(find.text('Salir sin guardar'));
      await t.pumpAndSettle();
      expect(find.text('Abrir'), findsOneWidget, reason: '$f sale');
    }
  });

  testWidgets('«Más» agrupa todas las secciones', (t) async {
    await telefono(t, const PantallaAjustes(), alto: 1900);
    for (final grupo in ['Operación', 'Control', 'Configuración']) {
      expect(find.text(grupo), findsOneWidget);
    }
    for (final s in Seccion.values) {
      expect(find.text(s.titulo), findsOneWidget);
    }
    expect(find.byType(ListTile), findsNWidgets(21));
  });
}
