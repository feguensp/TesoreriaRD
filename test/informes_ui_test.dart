import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/contabilidad.dart';
import 'package:tesoreria_rd/gestion.dart';
import 'package:tesoreria_rd/logo.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/pdf.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/acceso.dart';
import 'package:tesoreria_rd/ui/analisis.dart';
import 'package:tesoreria_rd/ui/cierre.dart';
import 'package:tesoreria_rd/ui/iglesia.dart';
import 'package:tesoreria_rd/ui/informes.dart';
import 'package:tesoreria_rd/ui/inicio.dart';
import 'package:tesoreria_rd/ui/libro.dart';
import 'package:tesoreria_rd/ui/navegacion.dart';
import 'package:tesoreria_rd/ui/registrar.dart';
import 'package:tesoreria_rd/ui/vista_informe.dart';

import 'ayuda.dart';

Future<Uint8List> _imagen(int ancho, int alto) async {
  final g = ui.PictureRecorder();
  ui.Canvas(g).drawPaint(ui.Paint()..color = const ui.Color(0xFF2266AA));
  final imagen = await g.endRecording().toImage(ancho, alto);
  return (await imagen.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Libro l;
  setUp(() {
    almacen.datos = Datos.inicial()
      ..iglesia = 'Iglesia de Prueba'
      ..tesorero = 'Persona Uno'
      ..anciano = 'Persona Dos'
      ..mayordomia = 'Persona Tres'
      ..diacono = 'Persona Cuatro';
    almacen.listo = true;
    almacen.mes = 3;
    l = almacen.libro;
    for (var m = 1; m <= 3; m++) {
      for (final (n, c, monto) in [(1, idDiezmo, 8230000), (2, 'ofrenda', 3100000), (3, 'protemplo', 1820000)]) {
        l.ingresos.add(
          Ingreso(
            id: '$m$n',
            sobreId: 's$m$n',
            fecha: DateTime(l.anio, m, 6 + n),
            conceptoId: c,
            cuentaId: 'caja',
            monto: monto + m * 1000,
          ),
        );
      }
      l.egresos.add(
        Egreso(
          id: 'e$m',
          fecha: DateTime(l.anio, m, 10),
          cuentaId: 'caja',
          categoriaId: l.categorias.firstWhere((c) => c.id != idRemesa).id,
          monto: 2000000 * m,
        ),
      );
    }
  });

  Future<void> telefono(
    WidgetTester t,
    Widget pantalla, {
    double letra = 1,
    Brightness brillo = Brightness.light,
    double alto = 760,
  }) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(360, alto);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: temaTesoreria(brillo),
        builder: (c, hijo) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)),
          child: hijo!,
        ),
        home: pantalla,
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('Las páginas caben en un teléfono estrecho con letra grande y en oscuro', (t) async {
    for (final brillo in Brightness.values) {
      for (final pagina in <Widget>[
        const Scaffold(body: PantallaInicio(), bottomNavigationBar: BarraPrincipal()),
        const Scaffold(body: PantallaInformes()),
        const Scaffold(body: PantallaIglesia()),
        const PantallaCierre(),
        const PantallaAnalisis(),
        const PantallaEliminar(),
        const FormIglesia(),
        const Acceso(),
        VistaInforme.mensual(3),
        VistaInforme.anual(),
      ]) {
        await telefono(t, pagina, letra: 1.6, brillo: brillo, alto: 3200);
        expect(t.takeException(), isNull, reason: '$pagina $brillo');
      }
      for (final v in VistaLibro.values) {
        navegacion.ir(Navegacion.libro, v);
        await telefono(t, const Scaffold(body: PantallaLibro()), letra: 1.6, brillo: brillo);
        expect(t.takeException(), isNull, reason: '$v $brillo');
      }
    }
  });

  testWidgets('Tesorero y anciano firman siempre; las otras firmas se agregan', (t) async {
    await telefono(t, VistaInforme.mensual(3), alto: 1600);
    expect(find.text('Persona Uno'), findsOneWidget);
    expect(find.text('Persona Dos'), findsOneWidget);
    // Solo en el interruptor, no en la hoja.
    expect(find.text('Persona Tres'), findsOneWidget);
    await t.tap(find.text('Mayordomía'));
    await t.pumpAndSettle();
    expect(find.text('Persona Tres'), findsNWidgets(2));
    expect(find.text('Dir. de Mayordomía'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNWidgets(2));
    final d = almacen.datos;
    expect(const Firmas().de(d).map((f) => f.$1), ['Persona Uno', 'Persona Dos']);
    expect(const Firmas(mayordomia: true, diacono: true).de(d).length, 4);
  });

  testWidgets('Si falta el anciano se avisa antes de generar', (t) async {
    almacen.datos.anciano = '';
    await telefono(t, VistaInforme.mensual(3), alto: 1600);
    expect(find.textContaining('Falta el nombre de quien firma como primer anciano'), findsOneWidget);
  });

  testWidgets('El análisis dice la conclusión y cambia al tocar un mes', (t) async {
    await telefono(t, const PantallaAnalisis(), alto: 2400);
    final calc = Calculo(l);
    expect(find.text('En marzo se gastó más de lo que quedó'), findsOneWidget);
    final enero = calc.repartoDelMes(1);
    expect(enero.iglesia + enero.campo, calc.ingresosDelMes(1));
    await t.tap(find.text('Enero').first);
    await t.pumpAndSettle();
    expect(find.textContaining('En enero se gastó'), findsOneWidget);
    await t.tap(find.text('Ingresos'));
    await t.pumpAndSettle();
    expect(find.textContaining('Diezmo es el 63%'), findsOneWidget);
    await t.tap(find.text('Gastos'));
    await t.pumpAndSettle();
    expect(find.textContaining('usa el 100% del gasto'), findsOneWidget);
  });

  test('El eje y las etiquetas cortas usan números redondos', () {
    expect(pasoDeEje(14350000), 5000000);
    expect(pasoDeEje(0), 100);
    for (final mayor in [1, 99, 12345, 7674900, 99999999999]) {
      expect(mayor / pasoDeEje(mayor), lessThanOrEqualTo(4), reason: '$mayor');
    }
    expect(montoCorto(15000000), '150 mil');
    expect(montoCorto(-250000), '−2.5 mil');
    expect(montoCorto(120000000), '1.2 M');
    expect(montoCorto(5000), '50');
  });

  test('Los pasos del cierre siguen el estado del libro', () {
    final d = almacen.datos;
    final hoy = DateTime(l.anio, 3, 31);
    final dias = sabados(l.anio, 3, hoy);
    expect(dias.every((f) => f.weekday == DateTime.saturday), isTrue);
    expect(sabados(l.anio, 3, dias.first), [dias.first]);
    var pasos = pasosDelCierre(d, 3, hoy: hoy);
    // Los bancos están en cero y sin partidas: no hay nada que conciliar.
    expect(pasos.map((p) => p.hecho), [false, true, false, false, false]);
    for (final f in dias) {
      l.conteos.add(Conteo(id: fechaIso(f), fecha: f));
    }
    pasos = pasosDelCierre(d, 3, hoy: hoy);
    expect(pasos.first.hecho, isFalse);
    expect(pasos.first.nota, contains('sin cuadrar'));
    for (final c in l.conteos) {
      d.registrar('Lote', 'T', {'anio': l.anio, 'conteo': c.id, 'lineas': <String>[], 'cajas': {}});
    }
    d.registrar('Cierre', 'T', {'periodo': periodoId(l.anio, 3), 'cerrado': true, 'informe': 'x'});
    pasos = pasosDelCierre(d, 3, hoy: hoy);
    expect(pasos.first.hecho, isTrue);
    expect(pasos.last.hecho, isTrue);
  });

  testWidgets('Eliminar exige escribir el nombre de la iglesia', (t) async {
    await telefono(t, const PantallaEliminar(), alto: 1200);
    FilledButton boton() => t.widget<FilledButton>(find.byType(FilledButton));
    expect(boton().onPressed, isNull);
    await t.enterText(campo('Escriba «Iglesia de Prueba» para confirmar'), 'iglesia');
    await t.pump();
    expect(boton().onPressed, isNull);
    await t.enterText(campo('Escriba «Iglesia de Prueba» para confirmar'), 'Iglesia de Prueba');
    await t.pump();
    expect(boton().onPressed, isNotNull);
  });

  testWidgets('La zona solo admite del 1 al 99 y el membrete se ve al escribir', (t) async {
    await telefono(t, const FormIglesia(), alto: 2600);
    await t.enterText(campo('Distrito'), 'Norte');
    await t.enterText(campo('Zona'), '7');
    await t.enterText(campo('Teléfono'), '809-555-0100');
    await t.pumpAndSettle();
    expect(find.textContaining('Distrito Norte, Zona 7'), findsOneWidget);
    expect(find.textContaining('['), findsNothing);
    await t.enterText(campo('Zona'), '100');
    await t.tap(find.text('Guardar cambios'));
    await t.pumpAndSettle();
    expect(find.text('La zona es un número del 1 al 99'), findsOneWidget);
    expect(almacen.datos.distrito, isNot('Norte'));
  });

  testWidgets('El logo queda cuadrado y se rechaza si es menor de 400 píxeles', (t) async {
    await t.runAsync(() async {
      await expectLater(abrirLogo(await _imagen(399, 900)), throwsStateError);
      await expectLater(abrirLogo(Uint8List.fromList([1, 2, 3])), throwsStateError);
      Future<(int, int)> recorte(int ancho, int alto, Rect zona) async {
        final imagen = await abrirLogo(await _imagen(ancho, alto));
        final cuadrado = await abrirLogo(await recortarLogo(imagen, zona));
        return (cuadrado.width, cuadrado.height);
      }

      expect(await recorte(1200, 800, const Rect.fromLTWH(200, 0, 800, 800)), (600, 600));
      expect(await recorte(400, 400, const Rect.fromLTWH(0, 0, 400, 400)), (400, 400));
      // Una zona pequeña o fuera de la imagen se ajusta en vez de perder calidad.
      expect(await recorte(1200, 800, const Rect.fromLTWH(1190, 790, 50, 50)), (400, 400));
      final grande = await abrirLogo(await _imagen(5200, 2600));
      expect((grande.width, grande.height), (2600, 1300));
    });
  });

  testWidgets('Los PDF se generan con logo, sin logo y con un logo dañado', (t) async {
    await t.runAsync(() async {
      final d = almacen.datos;
      final logo = await _imagen(400, 400);
      final con = await pdfInformeMensual(d, 3, logo: logo);
      final sin = await pdfInformeMensual(d, 3);
      final malo = await pdfInformeMensual(d, 3, logo: Uint8List.fromList([1, 2, 3, 4]));
      expect(con.length, greaterThan(sin.length));
      for (final b in [
        con,
        sin,
        malo,
        await pdfResumenAnual(Datos.inicial()),
        await pdfConteo(d, Conteo(id: 'c', fecha: DateTime(l.anio, 3, 6), cantidades: {100: 2}), 0),
      ]) {
        expect(String.fromCharCodes(b.take(4)), '%PDF');
      }
    });
  });
}
