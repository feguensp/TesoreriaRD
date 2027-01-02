import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/contabilidad.dart';
import 'package:tesoreria_rd/formato.dart';
import 'package:tesoreria_rd/idioma.dart';
import 'package:tesoreria_rd/idioma_fr.dart';
import 'package:tesoreria_rd/main.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/ui/ajustes.dart';
import 'package:tesoreria_rd/ui/bienvenida.dart';
import 'package:tesoreria_rd/ui/comunes.dart';
import 'package:tesoreria_rd/ui/inicio.dart';

import 'ayuda.dart';

void main() {
  late Directory dir;

  setUp(() => idioma = Idioma.es);
  tearDown(() {
    idioma = Idioma.es;
    almacen.nuevo = false;
  });

  group('Almacén', () {
    setUp(() async => dir = await Directory.systemTemp.createTemp('bienvenida-acd'));
    tearDown(() => dir.delete(recursive: true));

    test('La guía sale solo hasta que se guarda el primer libro', () async {
      final a = Almacen(directorio: dir);
      await a.cargar();
      expect(a.nuevo, isTrue);
      // Cerrar la app a medias no la da por vista.
      final b = Almacen(directorio: dir);
      await b.cargar();
      expect(b.nuevo, isTrue);
      await b.empezar((d) => d.iglesia = 'Central');
      expect(b.nuevo, isFalse);
      final c = Almacen(directorio: dir);
      await c.cargar();
      expect([c.nuevo, c.datos.iglesia], [false, 'Central']);
    });

    test('Saltar conserva el libro de fábrica y no vuelve a preguntar', () async {
      final a = Almacen(directorio: dir);
      await a.cargar();
      await a.empezar((_) {});
      final b = Almacen(directorio: dir);
      await b.cargar();
      expect(b.nuevo, isFalse);
      final fabrica = Datos.inicial(anio: b.libro.anio).libro.toJson();
      expect('${b.libro.toJson()}', '$fabrica');
    });

    test('Importar un respaldo termina la guía; eliminar todo la vuelve a mostrar', () async {
      final a = Almacen(directorio: dir);
      await a.cargar();
      await a.restaurar(Datos.inicial()..iglesia = 'Norte');
      expect([a.nuevo, a.datos.iglesia], [false, 'Norte']);
      await a.eliminarTodo();
      expect(a.nuevo, isTrue);
    });
  });

  group('Pantalla', () {
    Future<void> abrirApp(WidgetTester t, {double alto = 2400}) async {
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(360, alto);
      addTearDown(t.view.reset);
      datosDePrueba();
      almacen
        ..datos = Datos.inicial()
        ..nuevo = true;
      await t.pumpWidget(TesoreriaApp(tema: TemaEnMemoria()));
      await t.pumpAndSettle();
    }

    Finder fila(String nombre) => find.descendant(
      of: find.byWidgetPredicate((w) => w is CampoMonto && w.etiqueta == nombre),
      matching: find.byType(TextField),
    );

    Future<void> continuar(WidgetTester t) async {
      await t.tap(find.widgetWithText(FilledButton, tr('Continuar')));
      await t.pumpAndSettle();
    }

    testWidgets('No se avanza con datos mal escritos y «atrás» conserva lo escrito', (t) async {
      await abrirApp(t);
      expect(find.byType(PantallaBienvenida), findsOneWidget);
      await t.tap(find.text('Configurar mi iglesia'));
      await t.pumpAndSettle();
      await continuar(t);
      expect(find.text('Escriba el nombre de la iglesia'), findsOneWidget);
      await t.enterText(campo('Nombre de la iglesia local'), 'Central');
      await t.enterText(campo('Zona'), '120');
      await continuar(t);
      expect(find.text('La zona es un número del 1 al 99'), findsOneWidget);
      await t.enterText(campo('Zona'), '4');
      await continuar(t);
      expect(find.text('Quiénes firman'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(t.widget<TextField>(campo('Nombre de la iglesia local')).controller!.text, 'Central');
      await continuar(t);
      await continuar(t);
      await t.enterText(fila('% Misión Mundial'), '90');
      await t.pump();
      expect(find.text(pct(-0.10)), findsOneWidget);
      await continuar(t);
      expect(find.text('La suma de los porcentajes no puede pasar de 100%'), findsOneWidget);
    });

    testWidgets('La guía completa deja el libro configurado y cuadrado', (t) async {
      dir = Directory.systemTemp.createTempSync('bienvenida-acd');
      addTearDown(() => dir.deleteSync(recursive: true));
      const canal = MethodChannel('plugins.flutter.io/path_provider');
      final mensajes = t.binding.defaultBinaryMessenger;
      mensajes.setMockMethodCallHandler(canal, (_) async => dir.path);
      addTearDown(() => mensajes.setMockMethodCallHandler(canal, null));
      await t.runAsync(almacen.cargar);
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 2400);
      addTearDown(t.view.reset);
      await t.pumpWidget(TesoreriaApp(tema: TemaEnMemoria()));
      await t.pumpAndSettle();

      await t.tap(find.text('Configurar mi iglesia'));
      await t.pumpAndSettle();
      await t.enterText(campo('Nombre de la iglesia local'), 'Central');
      await continuar(t);
      await t.enterText(campo('Primer anciano'), 'Ana Ruiz');
      await continuar(t);
      await t.enterText(fila('% Radio Amanecer'), '5');
      await continuar(t);
      await t.enterText(fila('Multimedia / Sonido'), '10');
      await continuar(t);
      await t.enterText(fila('Caja General'), '1,000.00');
      await t.enterText(fila('Banco Popular'), '500');
      final anterior = almacen.libro.anio - 1;
      await t.enterText(fila('Por remitir de $anterior'), '2000');
      await t.tap(find.text('Terminar'));
      await t.pumpAndSettle();
      expect(find.textContaining('no puede ser mayor que el dinero'), findsOneWidget);
      await t.enterText(fila('Por remitir de $anterior'), '300');
      await t.pump();
      expect(find.text('1,200.00'), findsOneWidget);
      await t.runAsync(() async {
        await t.tap(find.text('Terminar'));
        for (var i = 0; i < 100 && almacen.nuevo; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await t.pumpAndSettle();

      expect(find.byType(PantallaInicio), findsOneWidget);
      final d = almacen.datos, l = d.libro;
      expect([d.iglesia, d.anciano], ['Central', 'Ana Ruiz']);
      final o = l.conceptos.firstWhere((c) => c.id == 'ofrenda');
      expect([o.campo, o.mundial, o.radio], [0.2, 0.2, 0.05]);
      // Lo que no se tocó queda exactamente igual.
      final fabrica = Datos.inicial(anio: l.anio).libro;
      expect(l.tasaImpuesto, fabrica.tasaImpuesto);
      for (final (i, x) in l.departamentos.indexed) {
        expect(x.porcentaje, x.id == 'multimedia' ? 0.1 : fabrica.departamentos[i].porcentaje);
      }
      final r = Calculo(l).resumen(1);
      expect([r.cuadrado, r.dinero, r.pendiente], [true, 150000, 30000]);
    });

    testWidgets('Agrega, cambia y quita cuentas y departamentos, y el respaldo los conserva', (t) async {
      dir = Directory.systemTemp.createTempSync('bienvenida-acd');
      addTearDown(() => dir.deleteSync(recursive: true));
      const canal = MethodChannel('plugins.flutter.io/path_provider');
      final mensajes = t.binding.defaultBinaryMessenger;
      mensajes.setMockMethodCallHandler(canal, (_) async => dir.path);
      addTearDown(() => mensajes.setMockMethodCallHandler(canal, null));
      idioma = Idioma.en;
      await t.runAsync(almacen.cargar);
      // Cargar puede traer el idioma guardado.
      idioma = Idioma.en;
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 2400);
      addTearDown(t.view.reset);
      await t.pumpWidget(TesoreriaApp(tema: TemaEnMemoria()));
      await t.pumpAndSettle();

      final dialogo = find.byType(AlertDialog);
      Future<void> tocar(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> nombrar(String nombre) async {
        await t.enterText(
          find.descendant(of: dialogo, matching: find.byType(TextField)).first,
          nombre,
        );
        await t.pumpAndSettle();
      }

      final guardar = find.widgetWithText(FilledButton, tr('Guardar'));
      await tocar(find.text(tr('Configurar mi iglesia')));
      await t.enterText(campo(tr('Nombre de la iglesia local')), 'Central');
      for (var n = 0; n < 3; n++) {
        await continuar(t);
      }

      // Un nombre repetido no se acepta; uno propio queda como se escribió.
      await tocar(find.text(tr('Agregar departamento')));
      await nombrar('health and temperance');
      expect(find.text(tr('Nombre ya registrado')), findsOneWidget);
      expect(t.widget<FilledButton>(guardar).onPressed, isNull);
      await nombrar('Música');
      await tocar(guardar);
      await t.enterText(fila('Música'), '3');
      await tocar(find.text('Education'));
      await nombrar('Escuela');
      await tocar(guardar);
      await tocar(find.text('Health and Temperance'));
      await tocar(guardar); // Sin cambios sigue siendo el de fábrica.
      await tocar(find.text(tr('Otros ministerios')));
      await tocar(find.text(tr('Quitar')));
      // Un concepto de ingreso depende de este departamento.
      await tocar(find.text('Dorcas'));
      expect(find.text(tr('Quitar')), findsNothing);
      await tocar(find.text(tr('Cancelar')));
      // El fondo de Construcción es temporal: se abre y se quita.
      final fondo = find.text(tr('Abrir un fondo de Construcción'));
      await tocar(fondo);
      expect(fondo, findsNothing);
      await tocar(find.text(tr('Construcción')));
      await tocar(find.text(tr('Quitar')));
      await tocar(fondo);
      await continuar(t);

      for (final (_, nombre) in cuentasSugeridas) {
        await tocar(find.text(tr('Agregar {0}', [nombre])));
        expect(find.text(tr('Agregar {0}', [nombre])), findsNothing);
      }
      await t.enterText(fila('Banreservas'), '700');
      await tocar(find.text('Banco Popular'));
      await tocar(find.text(tr('Quitar')));
      await tocar(find.text(tr('Agregar otra cuenta o caja')));
      await nombrar('Caja del kiosco');
      await tocar(guardar);
      await t.runAsync(() async {
        await t.tap(find.text(tr('Terminar')));
        for (var i = 0; i < 100 && almacen.nuevo; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await t.pumpAndSettle();
      expect(almacen.nuevo, isFalse);

      final copia = Almacen.leerRespaldo((await t.runAsync(almacen.bytesRespaldo))!).libro;
      for (final l in [almacen.libro, copia]) {
        expect(
          [for (final c in l.cuentas) c.nombre],
          ['Caja General', 'Caja Chica', for (final (_, n) in cuentasSugeridas) n, 'Caja del kiosco'],
        );
        expect(l.cuentas[2].inicial, 70000);
        final nombres = [for (final x in l.departamentos) x.nombre];
        expect(nombres, containsAll(['Escuela', 'Salud y Temperancia', 'Música']));
        expect(nombres, isNot(contains('Educación')));
        expect(nombres, isNot(contains('Otros ministerios')));
        expect(l.departamentos.firstWhere((x) => x.nombre == 'Música').porcentaje, 0.03);
        expect(l.departamentos.last.id, idConstruccion);
        expect(l.conceptos.firstWhere((c) => c.id == idProTemplo).deptoId, idConstruccion);
        expect(Calculo(l).resumen(1).cuadrado, isTrue);
      }
    });

    testWidgets('La radio sale siempre: 3 % en la Central Dominicana y 0 % en los demás', (t) async {
      await abrirApp(t);
      await t.tap(find.text('Configurar mi iglesia'));
      await t.pumpAndSettle();
      await t.enterText(campo('Nombre de la iglesia local'), 'Central');
      Future<void> elegir(String nombre) async {
        await t.tap(find.byType(DropdownButtonFormField<String>));
        await t.pumpAndSettle();
        await t.tap(find.text(nombre).last);
        await t.pumpAndSettle();
      }

      Future<void> comprobarRadio(String valor, double local) async {
        await continuar(t);
        await continuar(t);
        expect(t.widget<TextField>(fila('% Radio Amanecer')).controller!.text, valor);
        expect(find.text(pct(local)), findsOneWidget);
      }

      Future<void> volver() async {
        for (var i = 0; i < 2; i++) {
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
        }
      }

      await comprobarRadio('0', 0.6);
      await volver();
      await elegir('Asociación Central Dominicana');
      await comprobarRadio('3', 0.57);
      await volver();
      await elegir('Asociación Dominicana del Sureste');
      await comprobarRadio('0', 0.6);
      // Lo que escribe la persona no se cambia solo.
      await t.enterText(fila('% Radio Amanecer'), '2');
      await volver();
      await elegir('Otro');
      await t.enterText(campo('Nombre del campo'), 'Misión del Caribe');
      await comprobarRadio('2', 0.58);

      await t.tap(find.text('Agregar otro destino'));
      await t.pumpAndSettle();
      final nombre = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
      await t.enterText(nombre, 'radio amanecer');
      await t.pumpAndSettle();
      expect(find.text('Nombre ya registrado'), findsOneWidget);
      await t.enterText(nombre, 'Colegio del distrito');
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await t.pumpAndSettle();
      await t.enterText(fila('Colegio del distrito'), '8');
      await t.pump();
      expect(find.text(pct(0.5)), findsOneWidget);
    });

    testWidgets('El idioma se cambia con el globo', (t) async {
      await abrirApp(t, alto: 720);
      await t.tap(find.byTooltip('Idioma'));
      await t.pumpAndSettle();
      await t.tap(find.text('Français'));
      await t.pumpAndSettle();
      expect(find.text('FR'), findsOneWidget);
      expect(find.text(frances['Configurar mi iglesia']!), findsOneWidget);
      // «Saltar» queda centrado en la parte baja.
      final saltar = t.getCenter(find.text(tr('Saltar y configurar después')));
      expect(saltar.dx, closeTo(180, 1));
      expect(saltar.dy, greaterThan(640));
    });

    testWidgets('Saltar a mitad guarda lo escrito y abre Inicio', (t) async {
      dir = Directory.systemTemp.createTempSync('bienvenida-acd');
      addTearDown(() => dir.deleteSync(recursive: true));
      const canal = MethodChannel('plugins.flutter.io/path_provider');
      final mensajes = t.binding.defaultBinaryMessenger;
      mensajes.setMockMethodCallHandler(canal, (_) async => dir.path);
      addTearDown(() => mensajes.setMockMethodCallHandler(canal, null));
      await t.runAsync(almacen.cargar);
      await t.pumpWidget(TesoreriaApp(tema: TemaEnMemoria()));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Configurar mi iglesia'));
      await t.tap(find.text('Configurar mi iglesia'));
      await t.pumpAndSettle();
      await t.enterText(campo('Nombre de la iglesia local'), 'Central');
      await t.runAsync(() async {
        await t.tap(find.text('Saltar'));
        for (var i = 0; i < 100 && almacen.nuevo; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await t.pumpAndSettle();
      expect(find.byType(PantallaInicio), findsOneWidget);
      expect([almacen.datos.iglesia, almacen.datos.tesorero], ['Central', '']);
    });

    testWidgets('Reglas del libro ofrece las cuentas frecuentes', (t) async {
      datosDePrueba();
      almacen.datos = Datos.inicial();
      await t.pumpWidget(const MaterialApp(home: FormConfig(Tipo.cuentas)));
      await t.tap(find.text('Banreservas'));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(campo('Nombre')).controller!.text, 'Banreservas');
      expect(find.text('Cuenta corriente'), findsOneWidget);
      almacen.datos.libro.cuentas.add(Cuenta(id: 'x', nombre: 'BANRESERVAS', tipo: 'Banco'));
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(const MaterialApp(home: FormConfig(Tipo.cuentas)));
      expect(find.text('Banreservas'), findsNothing);
    });

    for (final i in Idioma.values) {
      testWidgets('${i.nombre}: los seis pasos caben en un teléfono pequeño', (t) async {
        idioma = i;
        await abrirApp(t, alto: 640);
        await t.ensureVisible(find.text(tr('Configurar mi iglesia')));
        await t.pumpAndSettle();
        await t.tap(find.text(tr('Configurar mi iglesia')));
        await t.pumpAndSettle();
        await t.enterText(campo(tr('Nombre de la iglesia local')), 'Central');
        for (var n = 1; n < 5; n++) {
          expect(find.text(tr('Paso {0} de {1}', [n, 5])), findsOneWidget);
          await continuar(t);
        }
        expect(find.text(tr('Terminar')), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  });
}
