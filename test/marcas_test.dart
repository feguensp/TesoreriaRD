import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/contabilidad.dart';
import 'package:tesoreria_rd/gestion.dart';
import 'package:tesoreria_rd/idioma.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/ajustes.dart';
import 'package:tesoreria_rd/ui/analisis.dart';
import 'package:tesoreria_rd/ui/comunes.dart';
import 'package:tesoreria_rd/ui/iconos.dart';
import 'package:tesoreria_rd/ui/libro.dart';
import 'package:tesoreria_rd/ui/marcas.dart';

import 'ayuda.dart';

Libro copia(Libro l) => Libro.fromJson(jsonDecode(jsonEncode(l.toJson())) as Map<String, dynamic>);

void main() {
  tearDown(() => idioma = Idioma.es);

  group('Tipos de cuenta', () {
    test('Solo el efectivo deja de funcionar como banco', () {
      Cuenta c(String tipo) => Cuenta(id: 'x', nombre: 'X', tipo: tipo);
      expect([for (final x in tiposCuenta) c(x).esBanco], [false, true, true, true]);
      expect([c('Banco').esBanco, c('Banco').sinTipo, c('').esBanco], [true, true, false]);
      expect(tiposCuenta.any((x) => c(x).sinTipo), isFalse);
      expect(Datos.inicial().libro.cuentas.any((x) => x.sinTipo), isFalse);
    });

    test('Una cuenta «Banco» de la 1.0.0 da las mismas cifras con cualquier tipo de banco', () {
      datosDePrueba();
      final l = almacen.libro;
      final cuenta = l.cuentas.firstWhere((c) => c.id == 'popular')..tipo = 'Banco';
      String cifras(Libro x) {
        final c = Calculo(x), k = c.conciliacion('popular', 3);
        return '${c.saldoCuenta('popular', 3)} ${k.estado} ${k.partidas.length} '
            '${[for (final e in x.egresos) c.total(e)]}';
      }

      final antes = cifras(l);
      expect(Calculo(l).conciliacion('popular', 3).partidas, isNotEmpty);
      expect(copia(l).cuentas.firstWhere((c) => c.id == 'popular').tipo, 'Banco');
      for (final x in tiposBanco) {
        cuenta.tipo = x;
        expect(cifras(copia(l)), antes, reason: x);
      }
    });

    testWidgets('La cuenta antigua pide su tipo sin suponerlo', (t) async {
      datosDePrueba();
      almacen.libro.cuentas.firstWhere((c) => c.id == 'popular').tipo = 'Banco';
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: VistaCuentas())));
      await t.pumpAndSettle();
      await t.tap(find.text('Falta elegir el tipo'));
      await t.pumpAndSettle();
      expect(find.byType(ListaConfig), findsOneWidget);
      expect(find.textContaining('Falta elegir el tipo'), findsOneWidget);
      await t.tap(find.text('Banco Popular'));
      await t.pumpAndSettle();
      final selector = t.widget<Selector>(find.byType(Selector));
      expect(selector.valor, 'Banco');
      expect(selector.opciones.keys, ['Banco', ...tiposCuenta]);
      selector.alCambiar!('Cuenta de ahorro');
      await t.pumpAndSettle();
      expect(t.widget<Selector>(find.byType(Selector)).opciones.keys, tiposCuenta);
    });

    testWidgets('Con todos los tipos elegidos no aparece el aviso', (t) async {
      datosDePrueba();
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: VistaCuentas())));
      await t.pumpAndSettle();
      expect(find.text('Falta elegir el tipo'), findsNothing);
    });
  });

  group('Mes cerrado', () {
    (Datos, Datos) cerrados() {
      datosDePrueba();
      final antes = almacen.datos;
      antes.libro.cuentas.firstWhere((c) => c.id == 'popular').tipo = 'Banco';
      antes.registrar('Cierre', 'Ana', {
        'periodo': periodoId(antes.libro.anio, 2),
        'cerrado': true,
      });
      final despues = Datos.fromJson(
        jsonDecode(jsonEncode(antes.toJson())) as Map<String, dynamic>,
      );
      expect(antes.cerrado(periodoId(antes.libro.anio, 2)), isTrue);
      return (antes, despues);
    }

    void cambia(void Function(Libro) cambio, Matcher resultado, String que) {
      final (antes, despues) = cerrados();
      cambio(despues.libro);
      expect(() => verificarCambios(antes, despues, 'Ana', ''), resultado, reason: que);
    }

    test('Icono, color y clase de banco se cambian sin reabrir', () {
      cambia((l) => l.categorias[1].color = 'rojo', returnsNormally, 'color de categoría');
      cambia((l) => l.categorias[1].icono = 'musica', returnsNormally, 'icono');
      cambia((l) => l.conceptos[1].color = 'rojo', returnsNormally, 'color de concepto');
      for (final x in tiposBanco) {
        cambia((l) => l.cuentas.last.tipo = x, returnsNormally, x);
      }
    });

    test('Saldo, nombre, porcentaje y paso a efectivo piden reabrir', () {
      cambia((l) => l.cuentas.last.inicial = 1, throwsStateError, 'saldo');
      cambia((l) => l.cuentas.last.tipo = 'Efectivo', throwsStateError, 'de banco a efectivo');
      cambia((l) => l.cuentas.first.tipo = tiposBanco.first, throwsStateError, 'de efectivo a banco');
      cambia((l) => l.categorias[1].nombre = 'Otra', throwsStateError, 'nombre');
      cambia((l) => l.conceptos[1].radio = 0.1, throwsStateError, 'porcentaje');
    });
  });

  group('Iconos y colores', () {
    test('Se conservan al guardar y solo se escriben si se eligieron', () {
      final l = Datos.inicial().libro;
      expect(l.categorias[1].toJson().keys, ['id', 'nombre']);
      expect(l.conceptos[1].toJson().containsKey('color'), isFalse);
      l.categorias[1]
        ..icono = 'musica'
        ..color = 'rojo';
      l.conceptos[1].color = 'verde';
      final c = copia(l);
      expect([c.categorias[1].icono, c.categorias[1].color], ['musica', 'rojo']);
      expect(c.conceptos[1].color, 'verde');
      final siguiente = Calculo(l).libroSiguiente();
      expect(siguiente.categorias[1].icono, 'musica');
      expect(siguiente.conceptos[1].color, 'verde');
    });

    test('Hay variedad para categorías nuevas, sin dibujos ni nombres repetidos', () {
      for (final i in Idioma.values) {
        idioma = i;
        final iconos = iconosDeCategoria().values;
        final colores = nombresDeColor();
        expect(iconos.length, greaterThanOrEqualTo(30));
        expect(colores.length, greaterThanOrEqualTo(12));
        expect({for (final (d, _) in iconos) d.trazo}, hasLength(iconos.length));
        expect({for (final (_, n) in iconos) n}, hasLength(iconos.length), reason: i.name);
        expect(colores.values.toSet(), hasLength(colores.length), reason: i.name);
      }
    });

    testWidgets('Cada nombre de color tiene su propio tono', (t) async {
      for (final b in Brightness.values) {
        await t.pumpWidget(MaterialApp(key: ValueKey(b), theme: temaTesoreria(b), home: const SizedBox()));
        final c = t.element(find.byType(SizedBox).first);
        final claves = nombresDeColor().keys;
        expect({for (final k in claves) tono(c, k)}, hasLength(claves.length));
      }
    });

    test('Ofrendas para invitados y Honorarios van separadas; el nombre anterior se conserva', () {
      final nombres = [for (final c in Datos.inicial().libro.categorias) c.nombre];
      expect(nombres, containsAll(['Ofrendas para invitados', 'Honorarios']));
      const anterior = 'Ofrendas de predicadores / honorarios';
      expect(nombres, isNot(contains(anterior)));
      final vieja = Categoria(id: 'cat13', nombre: anterior);
      expect(vieja.rotulo, anterior);
      idioma = Idioma.en;
      expect(vieja.rotulo, 'Speaker offerings / fees');
    });

    test('Cada categoría de fábrica tiene su icono y las claves desconocidas no fallan', () {
      final l = Datos.inicial().libro;
      final iconos = [for (final c in l.categorias) claveIcono(c)];
      expect(iconos.toSet(), hasLength(iconos.length));
      for (final c in l.categorias) {
        expect(iconosDeCategoria().keys, contains(claveIcono(c)));
        expect(nombresDeColor().keys, contains(claveColor(c)));
      }
      // Los ocho primeros conceptos no repiten color.
      expect({for (final c in l.conceptos.take(8)) claveColorConcepto(c)}, hasLength(8));
      final rara = Categoria(id: 'mia', nombre: 'Mía', icono: 'zzz', color: 'zzz');
      expect(claveIcono(rara), 'etiqueta');
      expect(nombresDeColor().keys, contains(claveColor(rara)));
      expect(claveColor(rara), claveColor(Categoria(id: 'mia', nombre: 'Otra')));
    });

    for (final brillo in Brightness.values) {
      testWidgets('El trazo de los iconos se distingue de la tarjeta (${brillo.name})', (t) async {
        late BuildContext c;
        await t.pumpWidget(
          MaterialApp(
            theme: temaTesoreria(brillo),
            home: Builder(builder: (x) {
              c = x;
              return const SizedBox();
            }),
          ),
        );
        final fondo = Theme.of(c).cardTheme.color!.computeLuminance();
        for (final clave in nombresDeColor().keys) {
          final l = trazo(c, clave).computeLuminance();
          final (mayor, menor) = l > fondo ? (l, fondo) : (fondo, l);
          expect((mayor + 0.05) / (menor + 0.05), greaterThan(3), reason: clave);
        }
      });
    }

    testWidgets('El formulario guarda el icono y el color elegidos', (t) async {
      final dir = Directory.systemTemp.createTempSync('marcas');
      addTearDown(() => dir.deleteSync(recursive: true));
      const canal = MethodChannel('plugins.flutter.io/path_provider');
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (_) async => dir.path);
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
      await t.runAsync(almacen.cargar);
      datosDePrueba();
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 1200);
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        theme: temaTesoreria(Brightness.light),
        home: const FormConfig(Tipo.categorias, id: 'cat0'),
      ));
      await t.pumpAndSettle();
      final semantica = t.ensureSemantics();
      Matcher elegido(bool si) => isSemantics(isButton: true, isSelected: si);
      expect(t.getSemantics(find.bySemanticsLabel('Electricidad')), elegido(true));
      await t.tap(find.bySemanticsLabel('Música'));
      await t.tap(find.bySemanticsLabel('Rojo'));
      await t.pumpAndSettle();
      expect(t.getSemantics(find.bySemanticsLabel('Música')), elegido(true));
      expect(t.getSemantics(find.bySemanticsLabel('Rojo')), elegido(true));
      expect(t.getSemantics(find.bySemanticsLabel('Amarillo')), elegido(false));
      semantica.dispose();
      Categoria luz() => almacen.libro.categorias.firstWhere((c) => c.id == 'cat0');
      await t.tap(find.text('Guardar'));
      // Da tiempo real a escribir el archivo.
      for (var i = 0; i < 100 && luz().icono.isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(find.byType(SnackBar), findsNothing);
      expect([luz().nombre, luz().icono, luz().color], ['Energía eléctrica', 'musica', 'rojo']);
      for (var i = 0; i < 20; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      final guardado = Almacen.leerRespaldo(File('${dir.path}/tesoreria.json').readAsBytesSync());
      expect(
        guardado.libro.categorias.firstWhere((c) => c.id == 'cat0').toJson(),
        {'id': 'cat0', 'nombre': 'Energía eléctrica', 'icono': 'musica', 'color': 'rojo'},
      );
    });

    testWidgets('Cada barra lleva nombre, y su color es el de la categoría', (t) async {
      datosDePrueba();
      final l = almacen.libro;
      l.categorias.firstWhere((c) => c.id == 'cat0').color = 'rojo';
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 2000);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(theme: temaTesoreria(Brightness.light), home: const PantallaAnalisis()),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Gastos'));
      await t.pumpAndSettle();
      expect(find.text('Energía eléctrica'), findsOneWidget);
      Finder barra(Color c) => find.byWidgetPredicate(
        (w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).color == c,
      );
      final contexto = t.element(find.byType(PantallaAnalisis));
      expect(barra(tono(contexto, 'rojo')), findsOneWidget);
      await t.tap(find.text('Ingresos'));
      await t.pumpAndSettle();
      expect(find.text('Diezmo'), findsOneWidget);
      expect(barra(tono(contexto, 'azul')), findsWidgets);
    });

    testWidgets('Las listas de reglas y los movimientos muestran el icono', (t) async {
      datosDePrueba();
      await t.pumpWidget(const MaterialApp(home: ListaConfig(Tipo.categorias)));
      await t.pumpAndSettle();
      expect(
        find.byWidgetPredicate((w) => w is Icono && w.dibujo == Iconos.rayo),
        findsOneWidget,
      );
      await t.pumpWidget(const MaterialApp(home: ListaConfig(Tipo.conceptos)));
      await t.pumpAndSettle();
      expect(find.byType(Muestra), findsWidgets);
    });
  });
}
