import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/agenda.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/extracto_banco.dart';
import 'package:tesoreria_rd/formato.dart';
import 'package:tesoreria_rd/idioma.dart';
import 'package:tesoreria_rd/idioma_en.dart';
import 'package:tesoreria_rd/idioma_fr.dart';
import 'package:tesoreria_rd/main.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/pdf.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/ajustes.dart';
import 'package:tesoreria_rd/ui/configuracion.dart';
import 'package:tesoreria_rd/ui/gestion_local.dart';
import 'package:tesoreria_rd/ui/inicio.dart';
import 'package:tesoreria_rd/ui/navegacion.dart';

import 'ayuda.dart';

/// Textos pasados a tr() en el código, con las piezas contiguas unidas.
/// Con [todos], cualquier texto entre comillas.
Set<String> clavesDelCodigo({bool todos = false, String carpeta = 'lib'}) {
  const pieza = r"'(?:[^'\\]|\\.)*'";
  final llamada = RegExp('${todos ? '' : r'\btr\(\s*'}($pieza(?:\\s*$pieza)*)');
  const escapes = {r'\n': '\n', r'\$': r'$', r"\'": "'"};
  return {
    for (final f in Directory(carpeta).listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.dart') && !f.path.contains('idioma'))
        for (final m in llamada.allMatches(f.readAsStringSync()))
          RegExp(pieza)
              .allMatches(m[1]!)
              .map((p) => p[0]!.substring(1, p[0]!.length - 1))
              .join()
              .replaceAllMapped(RegExp(r'\\.'), (e) => escapes[e[0]] ?? e[0]!),
  };
}

/// Valores que se guardan en español y se muestran con trDato().
Set<String> datosDeFabrica() {
  final l = Datos.inicial().libro;
  return {
    nombreOficial,
    alertaRespaldo,
    ...metodosPago,
    ...tiposCuenta,
    ...frecuencias.keys,
    ...reglas,
    ...plantillas.keys,
    for (final s in Seccion.values) s.titulo,
    for (final c in Columna.values) c.titulo,
    for (final c in l.conceptos) c.nombre,
    for (final d in l.departamentos) d.nombre,
    for (final c in l.categorias) c.nombre,
    // Siguen en los libros anteriores.
    'Tesorería / Mayordomía',
    'Banco (otro)',
    'Ofrendas de predicadores / honorarios',
  };
}

const diccionarios = {Idioma.en: ingles, Idioma.fr: frances};

/// Señales de español que no aparecen en cada idioma.
final _espanol = {
  Idioma.es: RegExp('^(Por hacer|Cuadrado)\$'),
  Idioma.en: RegExp(
    r'[áéíóúñ¿¡«]|\b(de|del|el|la|los|las|para|con|sin|por|que|en|un|una|y|su|al)\b',
    caseSensitive: false,
  ),
  Idioma.fr: RegExp(
    r'[áíóúñ¿¡]|(?<![\wà-ÿ])(del|el|los|las|para|con|sin|por|una|al|está)(?![\wà-ÿ])',
    caseSensitive: false,
  ),
};

/// Nombres propios: los bancos, la emisora, el idioma y la app.
final _propios = RegExp('Banco Popular|Banreservas|Asociación Fiduciaria Dominicana de los Adventistas|Asociación Central Dominicana|Asociación Dominicana del [A-Z][a-z]+|Radio Amanecer|Español|Tesorería( RD)?');

void main() {
  setUp(() => idioma = Idioma.es);

  test('Solo se traducen los nombres de fábrica; los propios quedan como se escribieron', () {
    final l = Datos.inicial().libro;
    String depto(String id, String nombre) => Departamento(id: id, nombre: nombre).rotulo;
    final textos = [
      for (final i in Idioma.values)
        () {
          idioma = i;
          return [
            l.nombreDepto('educacion'),
            l.nombreDepto('salud'),
            depto('tesoreria', 'Tesorería / Mayordomía'), // De un libro anterior
            depto('propio', 'Educación'),
            depto('educacion', 'Salud y Temperancia'),
            Cuenta(id: 'propia', nombre: 'Caja Chica', tipo: 'Efectivo').rotulo,
          ];
        }(),
    ];
    for (final i in [0, 1, 2]) {
      expect({for (final t in textos) t[i]}, hasLength(3));
    }
    for (final t in textos) {
      expect(t.skip(3), ['Educación', 'Salud y Temperancia', 'Caja Chica']);
    }
  });
  tearDown(() => idioma = Idioma.es);

  test('Todos los idiomas tienen diccionario', () {
    expect(diccionarios.keys, Idioma.values.where((i) => i != Idioma.es));
  });

  for (final MapEntry(key: i, value: textos) in diccionarios.entries) {
    group(i.nombre, () {
      test('Cada texto del código y cada dato de fábrica tiene traducción', () {
        final claves = clavesDelCodigo();
        expect(claves.length, greaterThan(900), reason: 'La búsqueda de tr() dejó de funcionar');
        final faltan = {...claves, ...datosDeFabrica()}.where((c) => !textos.containsKey(c));
        expect(faltan, isEmpty);
      });

      test('No sobran traducciones de textos que ya no están en el código', () {
        final usados = {...clavesDelCodigo(), ...clavesDelCodigo(todos: true), ...datosDeFabrica()};
        expect(textos.keys.where((c) => !usados.contains(c)), isEmpty);
      });

      test('Cada traducción conserva los huecos {0}, {1}…', () {
        List<String> huecos(String t) =>
            RegExp(r'\{\d+\}').allMatches(t).map((m) => m[0]!).toList()..sort();
        for (final e in textos.entries) {
          expect(huecos(e.value), huecos(e.key), reason: e.key);
          expect(e.value.trim(), isNotEmpty, reason: e.key);
        }
      });

      test('Ninguna traducción quedó en español ni sin terminar', () {
        final pendiente = RegExp(r'\b(TODO|FIXME|XXX)\b');
        expect({
          for (final e in textos.entries)
            if (_espanol[i]!.hasMatch(e.value.replaceAll(_propios, '')) ||
                pendiente.hasMatch(e.value))
              e.key: e.value,
        }, isEmpty);
      });

      test('Cada traducción conserva los saltos de línea y los espacios de los extremos', () {
        (int, bool, bool) forma(String t) =>
            ('\n'.allMatches(t).length, t.startsWith(' '), t.endsWith(' '));
        expect({
          for (final e in textos.entries)
            if (forma(e.key) != forma(e.value)) e.key: e.value,
        }, isEmpty);
      });
    });
  }

  test('En francés hay un espacio que no se parte antes de : ; ? ! y dentro de « »', () {
    final mal = RegExp('[^\u00a0\u202f][:;?!»](?!\\d)|«(?![\u00a0\u202f])');
    expect({for (final t in frances.values) if (mal.hasMatch(t)) t}, isEmpty);
  });

  test('Ninguna pantalla tiene un texto en español fuera de tr()', () {
    final espanol = RegExp(
      r'[áéíóúñ¿¡«]|\b(de|del|el|la|los|las|para|con|sin|por|que|en|un|una|su|al)\b',
      caseSensitive: false,
    );
    // No son español: una forma francesa de segun() y el filtro de nombres de archivo.
    const permitidos = {'Début', '[^A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ_.-]'};
    expect(
      clavesDelCodigo(todos: true, carpeta: 'lib/ui').where(
        (c) => espanol.hasMatch(c) && !ingles.containsKey(c) && !permitidos.contains(c),
      ),
      isEmpty,
    );
  });

  test('El español es el idioma de fábrica y la elección se conserva', () async {
    final dir = await Directory.systemTemp.createTemp('idioma-acd');
    addTearDown(() => dir.delete(recursive: true));
    TestWidgetsFlutterBinding.ensureInitialized();
    final tema = PreferenciaTema(directorio: dir);
    await tema.cargar();
    expect(idioma, Idioma.es);
    await tema.elegirIdioma(Idioma.en);
    idioma = Idioma.es;
    await PreferenciaTema(directorio: dir).cargar();
    expect(idioma, Idioma.en);
    await File('${dir.path}/idioma.txt').writeAsString('xx');
    await tema.cargar();
    expect(idioma, Idioma.es);
  });

  test('Fechas y listas en cada idioma', () {
    final f = DateTime(2027, 3, 27);
    expect(
      [fechaCorta(f), fechaBreve(f), fechaLarga(f), conAnio(diaDelMes(f), 2027), mesAnio(3, 2027)],
      ['27/03/2027', 'Sáb. 27 mar.', 'Sábado 27 de marzo', '27 de marzo de 2027', 'marzo de 2027'],
    );
    expect(enumerar(['uno', 'dos', 'iglesia']), 'uno, dos e iglesia');
    idioma = Idioma.en;
    expect(
      [fechaCorta(f), fechaBreve(f), fechaLarga(f), conAnio(diaDelMes(f), 2027), mesAnio(3, 2027)],
      ['Mar 27, 2027', 'Sat, Mar 27', 'Saturday, March 27', 'March 27, 2027', 'March 2027'],
    );
    expect(enumerar(['one', 'two', 'income']), 'one, two and income');
    idioma = Idioma.fr;
    expect(
      [fechaCorta(f), fechaBreve(f), fechaLarga(f), conAnio(diaDelMes(f), 2027), mesAnio(3, 2027)],
      ['27/03/2027', 'Sam. 27 mars', 'Samedi 27 mars', '27 mars 2027', 'mars 2027'],
    );
    expect(diaDelMes(DateTime(2027, 8, 1)), '1er août');
    expect({for (var m = 1; m <= 12; m++) mesCorto(m)}, hasLength(12));
    expect(enumerar(['un', 'deux', 'iris']), 'un, deux et iris');
  });

  test('En francés «de» se une a la vocal del valor', () {
    idioma = Idioma.fr;
    expect(tr('Cierre de {0}', ['avril']), 'Clôture d’avril');
    expect(tr('Cierre de {0}', ['mars']), 'Clôture de mars');
    expect(tr('De {0} a {1}', ['août', 'octobre']), 'D’août à octobre');
  });

  test('Cambiar de idioma no altera el libro ni lo que escribió la persona', () {
    final d = Datos.inicial();
    d.libro.conceptos.first.nombre = 'Mi concepto';
    final antes = '${d.toJson()}';
    idioma = Idioma.en;
    expect('${d.toJson()}', antes);
    expect('${Datos.inicial().libro.toJson()}', contains('Ofrenda de gratitud'));
    expect(d.libro.nombreConcepto(idDiezmo), 'Mi concepto');
    expect(d.libro.nombreConcepto('ofrenda'), 'Offering');
    idioma = Idioma.fr;
    expect('${d.toJson()}', antes);
    expect(d.libro.nombreConcepto('ofrenda'), 'Offrande');
  });

  group('Pantallas', () {
    setUp(() {
      navegacion.ir(Navegacion.inicio, VistaLibro.movimientos);
      datosDePrueba();
    });

    Future<void> telefono(WidgetTester t, Widget pantalla) async {
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 4000);
      addTearDown(t.view.reset);
      await t.pumpWidget(TemaActual(
        preferencia: TemaEnMemoria(),
        child: MaterialApp(theme: temaTesoreria(Brightness.light), home: pantalla),
      ));
      await t.pumpAndSettle();
    }

    Set<String> enEspanol(WidgetTester t) => {
      for (final r in t.allRenderObjects.whereType<RenderParagraph>()) r.text.toPlainText(),
      for (final w in t.allWidgets.whereType<Tooltip>()) w.message ?? '',
      for (final w in t.allWidgets.whereType<Semantics>()) w.properties.label ?? '',
    }.where((s) {
      final resto = s.replaceAll(_propios, '');
      // También las partes de un texto compuesto: «Today, Pendiente».
      return _espanol[idioma]!.hasMatch(resto) ||
          [s, ...s.split(RegExp(r'[,.:\n] ?'))]
              .any((parte) => (diccionarios[idioma]?[parte] ?? parte) != parte);
    }).toSet();

    for (final destino in diccionarios.keys)
    testWidgets('${destino.nombre}: no queda texto en español y todo cabe', (t) async {
      idioma = destino;
      final pantallas = pantallasDePrueba();
      final quedan = <String, Set<String>>{};
      for (final e in pantallas.entries) {
        for (final v in VistaLibro.values) {
          if (e.key == 'libro $v') navegacion.ir(Navegacion.libro, v);
        }
        await telefono(t, const SizedBox());
        await telefono(t, e.value);
        final error = t.takeException();
        if (error != null) quedan['${e.key}, no cabe'] = {'$error'.split('\n').first};
        final s = enEspanol(t);
        if (s.isNotEmpty) quedan[e.key] = s;
      }
      expect(quedan, isEmpty);

      // La búsqueda sí reconoce el español.
      idioma = Idioma.es;
      await telefono(t, const SizedBox());
      await telefono(t, const Scaffold(body: PantallaInicio()));
      expect(enEspanol(t), containsAll(['Por hacer', 'Cuadrado']));
    });

    testWidgets('El cambio se aplica al instante, también a las pantallas de debajo', (t) async {
      final tema = TemaEnMemoria();
      await t.pumpWidget(TesoreriaApp(tema: tema));
      await t.pumpAndSettle();
      expect(find.text('Por hacer'), findsOneWidget);
      abrir(t.element(find.text('Por hacer')), const PantallaConfiguracion());
      await t.pumpAndSettle();
      await t.tap(find.text('Idioma'));
      await t.pumpAndSettle();
      await t.tap(find.text('English'));
      await t.pumpAndSettle();
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Theme'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('To do'), findsOneWidget);
      expect(find.text('Por hacer'), findsNothing);
      await tema.elegirIdioma(Idioma.fr);
      await t.pumpAndSettle();
      expect(find.text('À faire'), findsOneWidget);
      await tema.elegirIdioma(Idioma.es);
      await t.pumpAndSettle();
      expect(find.text('Por hacer'), findsOneWidget);
    });

    testWidgets('Editar en inglés no cambia un nombre de fábrica guardado en español', (t) async {
      idioma = Idioma.en;
      final l = almacen.libro;
      await telefono(t, const FormConfig(Tipo.conceptos, id: 'gratitud'));
      expect(t.widget<TextField>(campo('Name')).controller!.text, 'Thank offering');
      // Sin directorio no se puede escribir: basta con lo que se aplica al libro en memoria.
      expect(l.conceptos.firstWhere((c) => c.id == 'gratitud').nombre, 'Ofrenda de gratitud');
    });

    for (final destino in diccionarios.keys)
    test('${destino.nombre}: los PDF se generan', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      idioma = destino;
      final d = almacen.datos;
      for (final pdf in [
        await pdfInformeMensual(d, 3),
        await pdfRemesa(d, 3),
        await pdfMovimientos(d, 3),
      ]) {
        expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      }
    });
  });
}
