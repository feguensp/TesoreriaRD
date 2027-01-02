import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/aportantes.dart';
import 'package:tesoreria_rd/contabilidad.dart';
import 'package:tesoreria_rd/formato.dart';
import 'package:tesoreria_rd/gestion.dart';
import 'package:tesoreria_rd/lista_aportantes.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/agregar_varios.dart';
import 'package:tesoreria_rd/ui/aportantes.dart';
import 'package:tesoreria_rd/ui/formularios.dart';
import 'package:tesoreria_rd/ui/persona.dart';

import 'ayuda.dart';

/// Un .xlsx mínimo, comprimido como lo hace Excel.
Uint8List xlsx(Map<String, String> partes, {bool comprimir = true}) {
  final salida = BytesBuilder(), central = BytesBuilder();
  List<int> n(int v, int bytes) => [for (var i = 0; i < bytes; i++) v >> (8 * i) & 0xFF];
  partes.forEach((nombre, texto) {
    final crudo = utf8.encode(texto), nom = utf8.encode(nombre);
    final datos = comprimir ? ZLibEncoder(raw: true).convert(crudo) : crudo;
    final inicio = salida.length;
    final comun = [
      ...n(20, 2), ...n(0, 2), ...n(comprimir ? 8 : 0, 2), ...n(0, 4), ...n(0, 4), //
      ...n(datos.length, 4), ...n(crudo.length, 4), ...n(nom.length, 2), ...n(0, 2),
    ];
    salida.add([...n(0x04034b50, 4), ...comun, ...nom, ...datos]);
    central.add([...n(0x02014b50, 4), ...n(20, 2), ...comun, ...n(0, 10), ...n(inicio, 4), ...nom]);
  });
  final c = central.takeBytes(), donde = salida.length;
  salida.add([
    ...c, ...n(0x06054b50, 4), ...n(0, 4), ...n(partes.length, 2), ...n(partes.length, 2), //
    ...n(c.length, 4), ...n(donde, 4), ...n(0, 2),
  ]);
  return salida.takeBytes();
}

const _libro = '<workbook><sheets><sheet name="Otra" sheetId="2" r:id="rId9"/></sheets></workbook>';
const _rels =
    '<Relationships><Relationship Id="rId9" Target="worksheets/sheet7.xml"/>'
    '<Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>';

List<(String, String)> nombres(ListaLeida l) => [for (final p in l.personas) (p.nombres, p.apellido)];

Future<Directory> carpeta(WidgetTester t) async {
  const canal = MethodChannel('plugins.flutter.io/path_provider');
  final dir = Directory.systemTemp.createTempSync('directorio');
  addTearDown(() => dir.deleteSync(recursive: true));
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (_) async => dir.path);
  addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
  almacen.olvidarCola();
  await t.runAsync(almacen.cargar);
  t.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(400, 2400);
  addTearDown(t.view.reset);
  return dir;
}

Future<void> esperar(WidgetTester t, bool Function() listo) async {
  for (var i = 0; i < 150 && !listo(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump();
  }
  await t.pumpAndSettle();
  expect(
    listo(),
    isTrue,
    reason: '${[for (final w in t.allWidgets.whereType<Text>()) w.data]}',
  );
}

void main() {
  group('Números y nombres', () {
    test('El sobre y el aportante no se confunden', () {
      expect([for (final r in ['12', '0012', 'S-0012', 's12', '', 'B-7', '12345']) numeroSobre(r)],
          ['S-0012', 'S-0012', 'S-0012', 'S-0012', '', 'B-7', 'S-12345']);
      final l = Datos.inicial().libro
        ..ingresos.add(Ingreso(
          id: 'a', fecha: DateTime(2027), recibo: '0012', conceptoId: idDiezmo, cuentaId: 'caja', monto: 1,
        ));
      expect(l.recibosRepetidos('S-12').single.recibo, '0012');
    });

    test('Propuesta de apellido', () {
      const casos = {
        'Ana': ('Ana', ''),
        'Ana Ruiz': ('Ana', 'Ruiz'),
        'Juan Pérez Gómez': ('Juan', 'Pérez Gómez'),
        'Ana María Ruiz Peña': ('Ana María', 'Ruiz Peña'),
        'Juan de la Cruz': ('Juan', 'de la Cruz'),
        'María  de los Santos   Mota': ('María', 'de los Santos Mota'),
        '': ('', ''),
      };
      casos.forEach((k, v) => expect(dividirNombre(k), v, reason: k));
    });

    test('Separar el apellido no cambia el nombre y pasa por el respaldo', () {
      final d = Datos.inicial();
      d.guardarAportante('T', const Aportante('A001', 'Ana Ruiz'), nuevo: true);
      expect(d.aportante('A001')!.apellido, '');
      d.guardarAportante('T', d.aportante('A001')!.con(apellido: 'Ruiz'));
      final copia = Almacen.leerRespaldo(
        utf8.encode(jsonEncode({'app': 'tesoreria_acd', 'version': 7, 'datos': d.toJson()})),
      );
      final a = copia.aportante('A001')!;
      expect([a.nombre, a.nombres, a.apellido, a.porApellido], ['Ana Ruiz', 'Ana', 'Ruiz', 'Ruiz, Ana']);
      d.guardarAportante('T', a.con(activo: false));
      expect([d.aportante('A001')!.apellido, d.aportante('A001')!.activo], ['Ruiz', false]);
    });

    test('La fecha de registro es la del alta o la del primer sobre, y un cambio no la mueve', () {
      final d = Datos.inicial();
      Ingreso i(String id, int mes) => Ingreso(
        id: id, fecha: DateTime(d.activo, mes, 2), personaId: 'A001', aportante: 'Ana Ruiz', //
        conceptoId: idDiezmo, cuentaId: 'caja', monto: 1,
      );
      d.libro.ingresos.addAll([i('b', 3), i('a', 2)]);
      expect(d.aportante('A001')!.registro, DateTime(d.activo, 2, 2));
      d.guardarAportante('T', const Aportante('A001', 'Ana Ruiz Mota'));
      expect(d.aportante('A001')!.registro, DateTime(d.activo, 2, 2));
      d.guardarAportante('T', const Aportante('A002', 'Luis'), nuevo: true);
      d.registros.last['instante'] = '2020-05-06T10:00:00';
      d.guardarAportante('T', const Aportante('A002', 'Luis Mota'));
      expect(d.aportante('A002')!.registro!.year, 2020);
    });

    test('Miembro o visita, activo o inactivo: se guarda, y lo anterior es miembro activo', () {
      final d = Datos.inicial();
      d.registrar('Aportante', 'T', {'codigo': 'A001', 'nombre': 'Ana Ruiz', 'activo': true});
      expect(d.aportante('A001')!.miembro, isTrue);
      d.guardarAportantes('T', [Aportante.partes('', 'Luis', 'Mota', miembro: false)]);
      d.guardarAportante('T', d.aportante('A001')!.con(activo: false));
      final copia = Almacen.leerRespaldo(
        utf8.encode(jsonEncode({'app': 'tesoreria_acd', 'version': 7, 'datos': d.toJson()})),
      );
      final ana = copia.aportante('A001')!, luis = copia.aportante('A002')!;
      expect([ana.miembro, ana.activo, luis.miembro, luis.activo], [true, false, false, true]);
      expect(copia.nombresAportantes.map((a) => a.nombre), ['Luis Mota']);
      d.registros.last['miembro'] = 'sí';
      expect(
        () => Almacen.leerRespaldo(
          utf8.encode(jsonEncode({'app': 'tesoreria_acd', 'version': 7, 'datos': d.toJson()})),
        ),
        throwsA(anything),
      );
    });

    test('Cada orden, sin distinguir acentos', () {
      Aportante p(String c, String n, String a, int dia) =>
          Aportante(c, '$n $a'.trim(), apellido: a, registro: DateTime(2027, 1, dia));
      final lista = [p('A10', 'Zoe', 'Álvarez', 1), p('A2', 'Ana', '', 3), p('A1', 'Élida', 'Báez', 2)];
      List<String> por(OrdenDirectorio o) => [for (final a in ordenarAportantes(lista, o)) a.codigo];
      expect(por(OrdenDirectorio.nombre), ['A2', 'A1', 'A10']);
      expect(por(OrdenDirectorio.apellido), ['A10', 'A1', 'A2']);
      expect(por(OrdenDirectorio.codigo), ['A1', 'A2', 'A10']);
      expect(por(OrdenDirectorio.fecha), ['A2', 'A1', 'A10']);
    });

    test('Quienes firman entran una vez y los anteriores permanecen', () {
      final d = Datos.inicial()
        ..tesorero = 'Ana Ruiz'
        ..anciano = 'José  Peña';
      d
        ..anotarFirmantes('T')
        ..anotarFirmantes('T');
      expect([for (final a in d.aportantes) a.nombre], ['Ana Ruiz', 'José Peña']);
      d
        ..anciano = 'jose pena'
        ..tesorero = 'Luis Mota'
        ..anotarFirmantes('T');
      expect([for (final a in d.aportantes) a.nombre], ['Ana Ruiz', 'José Peña', 'Luis Mota']);
      expect({for (final a in d.aportantes) a.codigo}, hasLength(3));
    });
  });

  group('Listas', () {
    test('Texto pegado, con viñetas, comas y títulos', () {
      expect(nombres(leerListaDeTexto('\uFEFF1. Ana Ruiz\n\n- Luis\r\n  3) Juan de la Cruz ')),
          [('Ana', 'Ruiz'), ('Luis', ''), ('Juan', 'de la Cruz')]);
      // Coma y espacio: apellido delante. Columnas: nombre delante.
      expect(nombres(leerListaDeTexto('Ruiz, Ana\nMota Peña, Luis')), [('Ana', 'Ruiz'), ('Luis', 'Mota Peña')]);
      final csv = leerListaDeTexto('Ana;Ruiz;809-555-1234;a@b.c\nLuis;Mota;;');
      expect(nombres(csv), [('Ana', 'Ruiz'), ('Luis', 'Mota')]);
      expect(csv.enColumnas, isTrue);
      final titulos = leerListaDeTexto('No.,Apellidos,Nombres,Código\n1,Ruiz,Ana,A050\n2,Mota,Luis,');
      expect(nombres(titulos), [('Ana', 'Ruiz'), ('Luis', 'Mota')]);
      expect(titulos.personas.first.codigo, 'A050');
      expect(nombres(leerListaDeTexto('Nombre\tTeléfono\nAna Ruiz\t809')), [('Ana', 'Ruiz')]);
      expect(nombres(leerListaDeTexto('Ana Ruiz 809-555-1234\nLuis Mota +1 (829) 555 0000')), [('Ana', 'Ruiz'), ('Luis', 'Mota')]);
      expect(() => leerListaDeTexto('1\n2\n'), throwsFormatException);
      expect(() => leerListaDeTexto('Ana\n' * (maximoPersonas + 1)), throwsFormatException);
    });

    test('Archivos: Windows, Unicode, .xls y otros', () {
      expect(nombres(leerListaDeArchivo(latin1.encode('José Peña'))), [('José', 'Peña')]);
      final unicode = [0xFF, 0xFE, for (final c in 'José\tPeña\r\n'.codeUnits) ...[c & 255, c >> 8]];
      expect(nombres(leerListaDeArchivo(unicode)), [('José', 'Peña')]);
      expect(
        () => leerListaDeArchivo([0xD0, 0xCF, 0x11, 0xE0, 0xA1]),
        throwsA(isA<FormatException>().having((e) => e.message, 'motivo', contains('.xlsx'))),
      );
      for (final malo in [utf8.encode('%PDF-1.4'), utf8.encode('PK'), utf8.encode('PK${'x' * 90}'), xlsx({'word/a.xml': 'x'}), [0, 1, 2]]) {
        expect(() => leerListaDeArchivo(malo), throwsFormatException);
      }
    });

    test('Un .xlsx con textos comunes, celdas vacías y la primera hoja del libro', () {
      final bytes = xlsx({
        'xl/workbook.xml': _libro,
        'xl/_rels/workbook.xml.rels': _rels,
        'xl/sharedStrings.xml':
            '<sst><si><t>Nombre</t></si><si><t>Apellido</t></si><si/>'
            '<si><r><t xml:space="preserve">Jos&#233; </t></r><r><t>Luis</t></r><rPh><t>no</t></rPh></si>'
            '<si><t>Pe&#xF1;a &amp; Mota</t></si></sst>',
        'xl/worksheets/sheet1.xml': '<worksheet><row r="1"><c r="A1"><v>mal</v></c></row></worksheet>',
        'xl/worksheets/sheet7.xml':
            '<worksheet><sheetData><row r="1"><c r="B1" t="s"><v>0</v></c><c r="D1" t="s"><v>1</v></c></row>'
            '<row r="2"/><row r="3"><c r="A3"><v>1</v></c><c r="B3" t="s"><v>3</v></c><c r="C3" s="1"/>'
            '<c r="D3" t="s"><v>4</v></c></row>'
            '<row r="4"><c r="B4" t="inlineStr"><is><t>Ana</t></is></c></row></sheetData></worksheet>',
      });
      expect(nombres(leerListaDeArchivo(bytes)), [('José Luis', 'Peña & Mota'), ('Ana', '')]);
    });

    test('Un archivo que se infla demasiado se rechaza sin agotar la memoria', () {
      final bomba = xlsx({'xl/worksheets/sheet1.xml': ' ' * 45000000});
      expect(bomba.length, lessThan(100000));
      expect(
        () => leerListaDeArchivo(bomba),
        throwsA(isA<FormatException>().having((e) => e.message, 'motivo', contains('demasiado grande'))),
      );
    });

    test('200 personas reciben códigos distintos y respetan los ocupados', () {
      final d = Datos.inicial()..guardarAportante('T', const Aportante('A001', 'Ana'), nuevo: true);
      d.guardarAportantes('T', [
        const Aportante('a001', 'Otra'),
        const Aportante('A003', 'Con código'),
        for (var i = 0; i < 200; i++) Aportante.partes('', 'Persona', 'P$i'),
      ]);
      expect(d.aportantes, hasLength(203));
      expect({for (final a in d.aportantes) a.codigo}, hasLength(203));
      expect(d.aportante('A003')!.nombre, 'Con código');
      expect(d.aportante('A001')!.nombre, 'Ana');
      validarGestion(d);
    });
  });

  test('El Fondo de Inversión va a gastos generales; un libro anterior no cambia', () {
    final l = Datos.inicial().libro;
    final c = l.conceptos.firstWhere((c) => c.id == 'inversion');
    expect([c.deptoId, c.local], [idGastosGenerales, 1]);
    final i = Ingreso(id: 'x', fecha: DateTime(l.anio, 1, 2), conceptoId: 'inversion', cuentaId: 'caja', monto: 777);
    l.ingresos.add(i);
    expect(Calculo(l).deptoDeIngreso(i), idGastosGenerales);
    expect(Calculo(l).reparto(i).local, 777);
    c.deptoId = '';
    expect(Libro.fromJson(l.toJson()).conceptos.firstWhere((c) => c.id == 'inversion').deptoId, '');
  });

  testWidgets('Cinco sobres seguidos sin diálogos; se conservan fecha, cuenta y método', (t) async {
    await carpeta(t);
    await t.pumpWidget(MaterialApp(theme: temaTesoreria(Brightness.light), home: const FormIngreso()));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Entra en'));
    await t.pumpAndSettle();
    await t.tap(find.text('Efectivo'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cheque').last);
    await t.pumpAndSettle();
    for (var n = 1; n <= 5; n++) {
      await t.enterText(campo('¿De quién es?'), 'Persona Número$n');
      await t.pumpAndSettle();
      await t.enterText(campo('Diezmo'), '${n}00');
      await t.pumpAndSettle();
      await t.tap(find.text('Guardar sobre'));
      await esperar(t, () => find.text('Sobre S-000$n guardado').evaluate().isNotEmpty);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Sobre S-000${n + 1}'), findsOneWidget);
    }
    final l = almacen.libro;
    expect([for (final i in l.ingresos) i.recibo], ['0001', '0002', '0003', '0004', '0005']);
    expect({for (final i in l.ingresos) i.metodo}, {'Cheque'});
    expect({for (final i in l.ingresos) i.sobreId}, hasLength(5));
    expect([for (final a in almacen.datos.aportantes) a.apellido], [for (var n = 1; n <= 5; n++) 'Número$n']);
  });

  testWidgets('El departamento solo se pregunta si el concepto no tiene destino', (t) async {
    datosDePrueba();
    final l = almacen.libro;
    l.conceptos.removeWhere((c) => !['diezmo', 'ofrenda', 'social', idDesignada].contains(c.id) && c.id != idDiezmo);
    l.ingresos.add(Ingreso(
      id: 'viejo', sobreId: 'viejo', recibo: '9', fecha: DateTime(l.anio, 3, 6), conceptoId: 'social', //
      deptoId: 'juvenil', cuentaId: 'caja', monto: 100,
    ));
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 1800);
    addTearDown(t.view.reset);
    Future<void> ver(Widget w) async {
      await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: temaTesoreria(Brightness.light), home: w));
      await t.pumpAndSettle();
    }

    await ver(const FormIngreso());
    await t.tap(find.text('Otro concepto o departamento'));
    await t.pumpAndSettle();
    expect(find.text('Departamento'), findsOneWidget); // Designada
    await t.tap(find.text('Otro concepto o departamento'));
    await t.pumpAndSettle();
    expect(find.text('Departamento'), findsOneWidget); // Acción social no lo pide
    expect(find.text('Todo va a Dorcas'), findsOneWidget);
    await ver(FormIngreso(original: l.ingresos.last));
    expect(find.text('Departamento'), findsOneWidget);
    expect(find.text('Designado a Ministerio Juvenil'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Pegar una lista: los repetidos salen sin marcar y cancelar no guarda nada', (t) async {
    await carpeta(t);
    almacen.datos.guardarAportante('T', const Aportante('A001', 'Ana Ruiz'), nuevo: true);
    final lista = ['ana ruiz', 'Luis Mota', 'LUIS MOTA', for (var i = 0; i < 200; i++) 'Persona Apellido$i'];
    await t.pumpWidget(TemaActual(
      preferencia: TemaEnMemoria(),
      child: MaterialApp(theme: temaTesoreria(Brightness.light), home: const PantallaAportantes()),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Agregar aportante'));
    await t.pumpAndSettle();
    await t.tap(find.text('Agregar varios'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), lista.join('\n'));
    await t.pumpAndSettle();
    await t.tap(find.text('Revisar la lista'));
    await t.pumpAndSettle();
    expect(find.textContaining('Ya está en el directorio (A001)'), findsOneWidget);
    expect(find.textContaining('Repetido en la lista'), findsOneWidget);
    expect(find.text('Agregar 201 personas'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(almacen.datos.aportantes, hasLength(1));
    await t.tap(find.text('Revisar la lista'));
    await t.pumpAndSettle();
    await t.tap(find.text('Visita'));
    await t.pumpAndSettle();
    await t.tap(find.text('Agregar 201 personas'));
    await esperar(t, () => almacen.datos.aportantes.length == 202);
    expect(find.byType(PantallaAportantes), findsOneWidget);
    expect(find.text('201 personas agregadas'), findsOneWidget);
    expect(almacen.datos.aportantes.where((a) => !a.miembro), hasLength(201));
    expect(almacen.datos.aportantes.where((a) => a.apellido == 'Mota'), hasLength(1));
  });

  testWidgets('Revisar apellidos solo guarda lo marcado', (t) async {
    await carpeta(t);
    almacen.datos.guardarAportantes('T', const [Aportante('', 'Ana Ruiz'), Aportante('', 'Luis Mota'), Aportante('', 'Zoe')]);
    await t.pumpWidget(MaterialApp(
      theme: temaTesoreria(Brightness.light),
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => const PantallaRevisarApellidos())),
          child: const Text('Abrir'),
        ),
      ),
    ));
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.byType(Checkbox), findsNWidgets(2));
    await t.tap(find.byType(Checkbox).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar 1 apellido'));
    await esperar(t, () => almacen.datos.aportante('A001')!.apellido == 'Ruiz');
    expect(almacen.datos.aportante('A002')!.apellido, '');
    expect([for (final a in almacen.datos.aportantes) a.nombre], ['Ana Ruiz', 'Luis Mota', 'Zoe']);
  });

  testWidgets('Ficha del aportante: el total es el del PDF y el filtro lo acota', (t) async {
    datosDePrueba();
    final d = almacen.datos, l = d.libro;
    l.ingresos.add(Ingreso(
      id: 'o', sobreId: 's3', recibo: '3', fecha: DateTime(l.anio, 3, 6), aportante: 'Ana', personaId: 'a001', //
      conceptoId: 'ofrenda', cuentaId: 'caja', monto: 12345,
    ));
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 1400);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: temaTesoreria(Brightness.light), home: const PantallaAportante('A001')));
    await t.pumpAndSettle();
    final total = d.estado('A001', 1, 12).fold(0, (a, i) => a + i.monto);
    expect(total, 1512345);
    expect(find.text(cifra(total)), findsOneWidget);
    expect(find.text('3 sobres'), findsOneWidget);
    expect(find.text('Sobre S-0003: diezmo y ofrenda'), findsOneWidget);
    await t.tap(find.text('Preparar estado'));
    await t.pumpAndSettle();
    expect(find.text('Es para Ana'), findsOneWidget);
    expect(find.text('3 sobres'), findsNWidgets(2));
    expect(find.text('Diezmo'), findsNothing);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Todos'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ofrenda').last);
    await t.pumpAndSettle();
    expect(find.text('1 sobre'), findsOneWidget);
    await t.tap(find.textContaining('Sobre S-0003'));
    await t.pumpAndSettle();
    expect(find.byType(FormIngreso), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Un inactivo no se sugiere, pero su nombre completo lleva su código', (t) async {
    await carpeta(t);
    almacen.datos
      ..guardarAportante('T', const Aportante('A001', 'Ana Ruiz'), nuevo: true)
      ..guardarAportante('T', const Aportante('A002', 'Anabel Mota', activo: false), nuevo: true);
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(600, 2400);
    addTearDown(t.view.reset);
    Future<void> sobre(String nombre) async {
      await t.enterText(campo('¿De quién es?'), nombre);
      await t.pumpAndSettle();
      await t.enterText(campo('Diezmo'), '100');
      await t.pumpAndSettle();
    }

    await t.pumpWidget(MaterialApp(theme: temaTesoreria(Brightness.light), home: const FormIngreso()));
    await t.pumpAndSettle();
    await t.enterText(campo('¿De quién es?'), 'ana');
    await t.pumpAndSettle();
    expect(find.text('A001'), findsOneWidget);
    expect(find.text('A002'), findsNothing);
    await sobre('Anabel Mota');
    expect(find.textContaining('está inactivo'), findsOneWidget);
    expect(find.text('Visita'), findsNothing);
    await t.tap(find.text('Guardar sobre'));
    await esperar(t, () => almacen.libro.ingresos.length == 1);
    expect(almacen.libro.ingresos.single.personaId, 'A002');
    await t.pumpAndSettle();
    await sobre('Pedro Visitante');
    await t.tap(find.text('Visita'));
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar sobre'));
    await esperar(t, () => almacen.libro.ingresos.length == 2);
    final pedro = almacen.datos.aportante('A003')!;
    expect([pedro.nombre, pedro.miembro, pedro.activo], ['Pedro Visitante', false, true]);
  });

  testWidgets('Editar a una persona cambia su estado, y el directorio la filtra', (t) async {
    await carpeta(t);
    almacen.datos
      ..guardarAportante('T', const Aportante('A001', 'Ana Ruiz'), nuevo: true)
      ..guardarAportante('T', const Aportante('A002', 'Luis Mota'), nuevo: true);
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 1200);
    addTearDown(t.view.reset);
    await t.pumpWidget(TemaActual(
      preferencia: TemaEnMemoria(),
      child: MaterialApp(theme: temaTesoreria(Brightness.light), home: const PantallaAportantes()),
    ));
    await t.pumpAndSettle();
    Future<void> tocar(Finder f) async {
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tocar(find.byTooltip('Opciones').last);
    await tocar(find.text('Editar'));
    await tocar(find.text('Visita'));
    await tocar(find.byType(Switch));
    await t.tap(find.text('Guardar'));
    await esperar(t, () => !almacen.datos.aportante('A002')!.activo);
    await t.pumpAndSettle();
    expect(almacen.datos.aportante('A002')!.miembro, isFalse);
    expect(find.text('A002, Visita inactiva'), findsOneWidget);
    expect(find.text('A001'), findsOneWidget);
    await tocar(find.byTooltip('Ordenar y filtrar'));
    await tocar(find.text('Todos').first);
    await tocar(find.text('Solo visitas').last);
    await tocar(find.text('Listo'));
    expect(find.text('Ana Ruiz'), findsNothing);
    expect(find.text('Luis Mota'), findsOneWidget);
  });

  testWidgets('El orden elegido se conserva y los filtros se quitan', (t) async {
    datosDePrueba();
    final d = almacen.datos;
    d.guardarAportantes('T', [
      Aportante.partes('', 'Ana', 'Zorrilla'),
      Aportante.partes('', 'Zoe', 'Abreu'),
      const Aportante('', 'Sola'),
    ]);
    final tema = TemaEnMemoria();
    Future<void> ver() async {
      await t.pumpWidget(TemaActual(
        key: UniqueKey(),
        preferencia: tema,
        child: MaterialApp(theme: temaTesoreria(Brightness.light), home: const PantallaAportantes()),
      ));
      await t.pumpAndSettle();
    }

    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 1600);
    addTearDown(t.view.reset);
    await ver();
    await t.tap(find.byTooltip('Ordenar y filtrar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Por nombre'));
    await t.pumpAndSettle();
    await t.tap(find.text('Por apellido').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Listo'));
    await t.pumpAndSettle();
    await ver();
    double y(String s) => t.getTopLeft(find.text(s)).dy;
    expect(y('Abreu, Zoe'), lessThan(y('Zorrilla, Ana')));
    expect(y('Zorrilla, Ana'), lessThan(y('Sola')));
    await t.tap(find.byTooltip('Ordenar y filtrar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Solo sin apellido'));
    await t.pumpAndSettle();
    await t.tap(find.text('Listo'));
    await t.pumpAndSettle();
    expect(find.text('Abreu, Zoe'), findsNothing);
    expect(find.text('Sola'), findsOneWidget);
    await t.tap(find.byTooltip('Quitar filtro'));
    await t.pumpAndSettle();
    expect(find.text('Abreu, Zoe'), findsOneWidget);
  });
}
