import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/contabilidad.dart';
import 'package:tesoreria_rd/formato.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/ajustes.dart';
import 'package:tesoreria_rd/ui/conteo.dart';
import 'package:tesoreria_rd/ui/editar_programa.dart';
import 'package:tesoreria_rd/ui/formularios.dart';
import 'package:tesoreria_rd/ui/gestion_local.dart';
import 'package:tesoreria_rd/ui/movimientos.dart';
import 'package:tesoreria_rd/ui/iglesia.dart';
import 'package:tesoreria_rd/ui/inicio.dart';

import 'ayuda.dart';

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
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(360, alto);
    addTearDown(t.view.reset);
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

  testWidgets('Sin nombre de iglesia, Inicio lleva a completar los datos', (t) async {
    await telefono(t, const Scaffold(body: PantallaInicio()));
    expect(find.text('Su iglesia'), findsOneWidget);
    await t.tap(find.text('Completar los datos de la iglesia'));
    await t.pumpAndSettle();
    expect(find.byType(FormIglesia), findsOneWidget);

    almacen.datos.iglesia = 'Iglesia de Ejemplo';
    await t.pumpWidget(const SizedBox());
    await telefono(t, const Scaffold(body: PantallaInicio()));
    expect(find.text('Iglesia de Ejemplo'), findsOneWidget);
    expect(find.text('Completar los datos de la iglesia'), findsNothing);
  });

  testWidgets('Inicio empieza por el cuadre y lo que falta por hacer; el análisis va aparte', (t) async {
    await telefono(t, const Scaffold(body: PantallaInicio()));
    double y(Finder f) => t.getTopLeft(f).dy;
    expect(y(find.byType(BarraCuadre)), lessThan(y(find.text('Por hacer'))));
    expect(y(find.text('Por hacer')), lessThan(y(find.text('Hacer un respaldo'))));
    await t.scrollUntilVisible(find.text('Ver análisis del año'), 200);
    await t.pumpAndSettle();
    await t.tap(find.text('Ver análisis del año'));
    await t.pumpAndSettle();
    expect(find.text('Análisis'), findsOneWidget);
    expect(find.textContaining('De cada RD\$ 100'), findsOneWidget);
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

  testWidgets('Cada vista de Movimientos ofrece solo los filtros que le sirven', (t) async {
    await telefono(t, const Scaffold(body: VistaMovimientos()));
    Future<void> abrirPanel() async {
      await t.tap(find.byTooltip('Filtrar'));
      await t.pumpAndSettle();
    }

    await t.tap(find.text('Entró'));
    await t.pumpAndSettle();
    await abrirPanel();
    expect(find.text('Concepto'), findsOneWidget);
    expect(find.text('Categoría'), findsNothing);
    await t.tap(find.byType(DropdownButtonFormField<String>).last);
    await t.pumpAndSettle();
    await t.tap(find.text(l.conceptos[1].nombre).last);
    await t.pumpAndSettle();
    await t.tap(find.text('Ver movimientos'));
    await t.pumpAndSettle();
    expect(find.textContaining('0 movimientos'), findsOneWidget);
    expect(find.textContaining('Nada coincide'), findsOneWidget);
    expect(find.byType(InputChip), findsOneWidget);

    await t.tap(find.text('Salió'));
    await t.pumpAndSettle();
    expect(find.byType(InputChip), findsNothing);
    expect(find.text('−25.00'), findsWidgets);
    await abrirPanel();
    expect(find.text('Concepto'), findsNothing);
    expect(find.text('Categoría'), findsOneWidget);
    await t.tap(find.text('Ver movimientos'));
    await t.pumpAndSettle();

    await t.tap(find.text('Entró'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Quitar filtro'));
    await t.pumpAndSettle();
    expect(find.text('Sobre 0001: diezmo'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Concepto y monto comparten fila y el total sigue visible con el teclado', (t) async {
    await telefono(t, const FormIngreso(), letra: 1.3);
    await t.scrollUntilVisible(campo('Diezmo'), 100, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    expect(
      t.getCenter(campo('Diezmo')).dy,
      closeTo(t.getCenter(find.text('Todo va al campo').first).dy, 24),
    );
    await t.enterText(campo('Diezmo'), '5600');
    t.view.viewInsets = FakeViewPadding(bottom: 300 * t.view.devicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    expect(find.text('5,600.00'), findsOneWidget);
    expect(find.text('Campo 5,600.00'), findsOneWidget);
    expect(t.getBottomLeft(find.text('Guardar sobre')).dy, lessThan(460));
    expect(t.takeException(), isNull);
  });

  testWidgets('Otro concepto se agrega bajo el último y permite elegir departamento', (t) async {
    await telefono(t, const FormIngreso(), alto: 1600);
    final agregar = find.text('Otro concepto o departamento');
    double y(Finder f) => t.getTopLeft(f).dy;
    expect(y(agregar), greaterThan(y(campo('Ofrenda'))));
    // Solo diezmo y ofrenda vienen puestos.
    expect(campo('Diezmo'), findsOneWidget);
    for (final otro in ['Ofrenda de gratitud', 'Pro-templo / Construcción']) {
      expect(campo(otro), findsNothing);
    }
    for (var n = 1; n <= 2; n++) {
      await t.tap(agregar);
      await t.pumpAndSettle();
      expect(campo('Monto'), findsNWidgets(n));
      expect(y(agregar), greaterThan(y(campo('Monto').last)));
      expect(find.text('Departamento'), findsNWidgets(n));
    }
    expect(find.text('Ofrenda de gratitud'), findsOneWidget);
    expect(find.text('Fondo de Inversión'), findsOneWidget);
    await t.tap(find.text('Quitar').first);
    await t.pumpAndSettle();
    expect(campo('Monto'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Un sobre vacío o con un monto ilegible no se guarda', (t) async {
    await telefono(t, const FormIngreso(), alto: 1600);
    await t.tap(find.text('Guardar sobre'));
    await t.pumpAndSettle();
    expect(find.text('Escriba al menos un monto'), findsOneWidget);
    await t.enterText(campo('Diezmo'), '100');
    await t.enterText(campo('Ofrenda'), '5o');
    await t.tap(find.text('Guardar sobre'));
    await t.pumpAndSettle();
    expect(find.text(avisoMonto), findsOneWidget);
    expect(l.ingresos.length, 1);
  });

  testWidgets('Nombres sin código y beneficiarios se autocompletan', (t) async {
    l.ingresos.first.aportante = 'María Gómez';
    l.egresos.first.beneficiario = 'Ferretería Central';
    await telefono(t, const FormIngreso());
    await t.enterText(campo('¿De quién es?'), 'gom');
    await t.pumpAndSettle();
    expect(find.text('Sin código'), findsOneWidget);
    await t.tap(find.text('María Gómez'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(campo('¿De quién es?')).controller!.text, 'María Gómez');
    await telefono(t, const FormEgreso());
    await t.enterText(campo('¿A quién?'), 'ferr');
    await t.pumpAndSettle();
    await t.tap(find.text('Ferretería Central'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(campo('¿A quién?')).controller!.text, 'Ferretería Central');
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
      const FormCalculos(),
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

  testWidgets('Iglesia reúne perfil, configuración, datos y sesión', (t) async {
    await telefono(t, const Scaffold(body: PantallaIglesia()), alto: 1900);
    for (final x in [
      'Responsables',
      'Agregar tesorero y anciano',
      'Perfiles y claves de acceso',
      'Directorio de aportantes',
      'Reglas del libro',
      'Aplicación',
      'Crear un respaldo',
      'Bitácora de cambios',
      'Cerrar sesión',
      'Eliminar todos los datos',
    ]) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    await t.tap(find.text('Reglas del libro'));
    await t.pumpAndSettle();
    for (final x in ['Cuentas', 'Departamentos', 'Conceptos de ingreso', 'Categorías de gasto']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
  });

  test('Cada sección de gestión se abre desde alguna pantalla', () {
    final codigo = [
      for (final f in Directory('lib/ui').listSync().whereType<File>()) f.readAsStringSync(),
    ].join();
    for (final s in Seccion.values) {
      expect(codigo.contains('GestionLocal(Seccion.${s.name})'), isTrue, reason: s.name);
    }
  });
}
