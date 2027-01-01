import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/agenda.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/extracto_banco.dart';
import 'package:tesoreria_acd/formato.dart';
import 'package:tesoreria_acd/idioma.dart';
import 'package:tesoreria_acd/idioma_en.dart';
import 'package:tesoreria_acd/idioma_fr.dart';
import 'package:tesoreria_acd/main.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/pdf.dart';
import 'package:tesoreria_acd/tema.dart';
import 'package:tesoreria_acd/ui/acceso.dart';
import 'package:tesoreria_acd/ui/agenda.dart';
import 'package:tesoreria_acd/ui/ajustes.dart';
import 'package:tesoreria_acd/ui/analisis.dart';
import 'package:tesoreria_acd/ui/aportantes.dart';
import 'package:tesoreria_acd/ui/cierre.dart';
import 'package:tesoreria_acd/ui/conciliacion.dart';
import 'package:tesoreria_acd/ui/configuracion.dart';
import 'package:tesoreria_acd/ui/conteo.dart';
import 'package:tesoreria_acd/ui/editar_programa.dart';
import 'package:tesoreria_acd/ui/formularios.dart';
import 'package:tesoreria_acd/ui/gestion_local.dart';
import 'package:tesoreria_acd/ui/iglesia.dart';
import 'package:tesoreria_acd/ui/informes.dart';
import 'package:tesoreria_acd/ui/inicio.dart';
import 'package:tesoreria_acd/ui/libro.dart';
import 'package:tesoreria_acd/ui/movimientos.dart';
import 'package:tesoreria_acd/ui/navegacion.dart';
import 'package:tesoreria_acd/ui/registrar.dart';
import 'package:tesoreria_acd/ui/respaldo.dart';
import 'package:tesoreria_acd/ui/vista_informe.dart';

import 'ayuda.dart';

/// Textos pasados a tr() en el código, con las piezas contiguas unidas.
/// Con [todos], cualquier texto entre comillas.
Set<String> clavesDelCodigo({bool todos = false}) {
  const pieza = r"'(?:[^'\\]|\\.)*'";
  final llamada = RegExp('${todos ? '' : r'\btr\(\s*'}($pieza(?:\\s*$pieza)*)');
  const escapes = {r'\n': '\n', r'\$': r'$', r"\'": "'"};
  return {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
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
    ...frecuencias.keys,
    ...reglas,
    ...plantillas.keys,
    for (final s in Seccion.values) s.titulo,
    for (final c in Columna.values) c.titulo,
    for (final c in l.conceptos) c.nombre,
    for (final d in l.departamentos) d.nombre,
    for (final c in l.categorias) c.nombre,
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
    r'[áíóúñ¿¡]|\b(del|el|los|las|para|con|sin|por|una|y|al|está)\b',
    caseSensitive: false,
  ),
};

class TemaEnMemoria extends PreferenciaTema {
  @override
  Future<void> elegirIdioma(Idioma nuevo) async {
    // Aplica el cambio; en las pruebas de pantalla no hay carpeta donde guardarlo.
    super.elegirIdioma(nuevo).ignore();
  }
}

void main() {
  setUp(() => idioma = Idioma.es);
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
    });
  }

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
      // Nombres sin palabras españolas: todo lo español que aparezca es de la app.
      almacen.datos = Datos.inicial()
        ..iglesia = 'Test Church'
        ..distrito = 'North'
        ..zona = '4'
        ..asociacion = 'Central'
        ..tesorero = 'Person One'
        ..anciano = 'Person Two';
      almacen
        ..listo = true
        ..mes = 3;
      final l = almacen.libro;
      for (var m = 1; m <= 3; m++) {
        l.ingresos.add(Ingreso(
          id: 'i$m', sobreId: 's$m', recibo: '$m', fecha: DateTime(l.anio, m, 6), aportante: 'Ana',
          personaId: 'A001', conceptoId: idDiezmo, cuentaId: 'caja', monto: 500000,
        ));
        l.egresos.add(Egreso(
          id: 'e$m', fecha: DateTime(l.anio, m, 10), cuentaId: 'reservas', metodo: 'Cheque',
          categoriaId: 'cat0', monto: 90000,
        ));
      }
      l.trasladosCuenta.add(TrasladoCuenta(
        id: 't', fecha: DateTime(l.anio, 3, 8), desdeId: 'caja', haciaId: 'popular', monto: 100,
      ));
      l.conteos.add(Conteo(id: 'c', fecha: DateTime(l.anio, 3, 6), cantidades: {1000: 2}));
      almacen.datos.programar('Person One', {
        'clase': 'Tarea', 'titulo': 'Conciliar banco', 'inicio': fechaIso(DateTime.now()),
        'fin': '', 'prioridad': 'Alta', 'minutos': 480, 'frecuencia': 'Mensual',
        'regla': reglas.first, 'intervalo': 1, 'responsable': 'Tesorería', 'cuenta': '',
      });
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
      // Nombres propios: los bancos, la emisora y el idioma.
      final resto = s.replaceAll(RegExp('Banco (Reservas|Popular)|Radio Amanecer|Español|Tesorería ACD'), '');
      // También las partes de un texto compuesto: «Today, Pendiente».
      return _espanol[idioma]!.hasMatch(resto) ||
          [s, ...s.split(RegExp(r'[,.:\n] ?'))]
              .any((parte) => (diccionarios[idioma]?[parte] ?? parte) != parte);
    }).toSet();

    for (final destino in diccionarios.keys)
    testWidgets('${destino.nombre}: no queda texto en español y todo cabe', (t) async {
      idioma = destino;
      final pantallas = <String, Widget>{
        'inicio': const Scaffold(body: PantallaInicio(), bottomNavigationBar: BarraPrincipal()),
        for (final v in VistaLibro.values) 'libro $v': const Scaffold(body: PantallaLibro()),
        'movimientos': const Scaffold(body: VistaMovimientos()),
        'informes': const Scaffold(body: PantallaInformes()),
        'iglesia': const Scaffold(body: PantallaIglesia()),
        'datos': const FormIglesia(),
        'eliminar': const PantallaEliminar(),
        'configuración': const PantallaConfiguracion(),
        'respaldo': const PantallaRespaldo(),
        'acceso': const Acceso(),
        'cierre': const PantallaCierre(),
        'análisis': const PantallaAnalisis(),
        'aportantes': const PantallaAportantes(),
        'conciliación': const PantallaConciliacion(),
        'conteo': const FormConteo(),
        'sobre': const FormIngreso(),
        'gasto': const FormEgreso(),
        'entre departamentos': const FormTrasladoDepto(),
        'entre cuentas': const FormTrasladoCuenta(),
        for (final v in [
          'Próximas', 'Mes', 'Alertas', 'Series', 'Historial', 'Proyección',
        ])
          'agenda $v': PantallaAgenda(key: ValueKey(v), vista: v),
        'preferencias': const PreferenciasAgenda(),
        'tarea': const EditarPrograma(plantilla: 'Conciliar banco'),
        'ingreso programado': const EditarPrograma(clase: 'Ingreso'),
        'egreso programado': const EditarPrograma(clase: 'Egreso'),
        for (final s in Seccion.values) 'gestión ${s.name}': GestionLocal(s, key: ValueKey(s)),
        for (final x in Tipo.values) ...{
          'lista ${x.name}': ListaConfig(x),
          'config ${x.name}': FormConfig(x),
        },
        'informe mensual': VistaInforme.mensual(3),
        'informe remesa': VistaInforme.remesa(3),
        'informe anual': VistaInforme.anual(),
      };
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
      await t.tap(find.text('English'));
      await t.pumpAndSettle();
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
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
