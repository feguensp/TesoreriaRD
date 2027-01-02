import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/agenda.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/contabilidad.dart';
import 'package:tesoreria_rd/gestion.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/ui/agenda.dart';
import 'package:tesoreria_rd/ui/editar_programa.dart';

void main() {
  late Datos d;
  late Ficha banco;
  final enero = DateTime(2027, 1, 5);
  final marzo = DateTime(2027, 3, 31);
  Ficha pago(String clase) => {
    ...banco,
    'titulo': 'Internet',
    'clase': clase,
    'cuenta': 'popular',
    'metodo': 'Transferencia',
    'concepto': clase == 'Ingreso'
        ? idDiezmo
        : d.libro.categorias.firstWhere((c) => c.id != idRemesa).id,
    'modo': 'Fijo',
    'persona': 'Empresa',
    'monto': 10000,
  };
  setUp(() {
    d = Datos.inicial(anio: 2027);
    banco = {
      'titulo': 'Descargar estado de cuenta bancario',
      'clase': 'Tarea',
      'inicio': '2027-01-05',
      'frecuencia': 'Mensual',
      'responsable': 'Tesorería',
      'prioridad': 'Alta',
      'minutos': 480,
      'avisos': [3, 1, 0],
    };
  });
  test('El estado de enero conserva su evidencia y febrero se vence de forma independiente', () {
    d.programar('T', banco);
    final citas = d.agenda(marzo);
    expect(citas.length, 3);
    d.avanzar(
      'T',
      citas.first,
      'Completada',
      nota: 'PDF recibido',
      archivo: 'estado.pdf',
      evidencia: 'YWJj',
    );
    expect(d.agenda(marzo).first.situacion(marzo), 'Vencida');
    d.avanzar('T', citas[1], 'Pospuesta', vence: DateTime(2027, 4, 1));
    expect(d.agenda(marzo).single.vence, DateTime(2027, 3, 5));
    expect(() => d.avanzar('T', citas.first, 'Completada'), throwsStateError);
    expect(() => d.avanzar('T', citas.last, 'Omitida'), throwsStateError);
    d.avanzar('T', citas.last, 'Omitida', nota: 'No aplica');
    expect(d.agenda(marzo), isEmpty);
    expect(d.agenda(DateTime(2027, 4, 2)).single.original, DateTime(2027, 2, 5));
  });
  test('Fechas sin deriva, día bisiesto y fin inclusivo', () {
    expect(fechas({...banco, 'inicio': '2027-01-31'}, marzo).map((x) => x.day), [31, 28, 31]);
    expect(
      fechas({
        ...banco,
        'inicio': '2024-02-29',
        'frecuencia': 'Anual',
      }, DateTime(2028, 3)).map((x) => x.day),
      [29, 28, 28, 28, 29],
    );
    expect(fechas({...banco, 'fin': '2027-02-05'}, marzo).length, 2);
    expect(fechas({...banco, 'frecuencia': 'Una vez'}, marzo).length, 1);
    expect(
      fechas({
        ...banco,
        'frecuencia': 'Cada N días',
        'intervalo': 10,
      }, DateTime(2027, 1, 25)).map((x) => x.day),
      [5, 15, 25],
    );
  });
  test('Informe de iglesia al cierre del trimestre y último sábado', () {
    final f = fechaSugerida('Presentar informe trimestral a la iglesia', enero);
    final p = {...banco, 'inicio': fechaIso(f), 'frecuencia': 'Trimestral', 'regla': reglas[1]};
    expect(fechas(p, DateTime(2027, 12, 31)).map(fechaIso), [
      '2027-03-31',
      '2027-06-30',
      '2027-09-30',
      '2027-12-31',
    ]);
    expect(
      fechas({...p, 'inicio': '2027-03-06', 'regla': reglas.last}, marzo).single,
      DateTime(2027, 3, 27),
    );
  });
  test('Pausa conserva los vencimientos anteriores', () {
    final p = d.programar('T', banco);
    d.pausar('T', p['id'], true, DateTime(2027, 2));
    expect(d.agenda(marzo).single.original, enero);
    d.pausar('T', p['id'], false, DateTime(2027, 3));
    expect(d.agenda(marzo).map((c) => c.original.month), [1, 3]);
  });
  test('La proyección no modifica el libro, un pago aplica el impuesto una sola vez', () async {
    final dir = await Directory.systemTemp.createTemp('agenda');
    addTearDown(() => dir.delete(recursive: true));
    final a = Almacen(directorio: dir);
    await a.cargar();
    await a.operar((x, u) => x.programar(u, pago('Egreso')));
    expect(Proyeccion(a.datos, enero, marzo).egresos, 30060);
    expect(a.libro.egresos, isEmpty);
    final c = a.datos.agenda(enero).single;
    Future<void> pagar() => a.operar((x, u) => x.confirmarMovimiento(u, c, enero, 10000, 'Ref1'));
    await pagar();
    await expectLater(pagar(), throwsStateError);
    expect(a.libro.egresos.length, 1);
    expect(Calculo(a.libro).saldoCuenta('popular', 1), -10020);
    final copia = Almacen.leerRespaldo(await a.bytesRespaldo());
    expect(copia.agenda(enero), isEmpty);
    expect(copia.agenda(marzo).length, 2);
    expect(copia.tipo('Actividad').single['movimiento'], copia.libro.egresos.single.id);
  });
  test('Ingreso manual se vincula sin duplicar, promedio usa el importe confirmado', () {
    d.programar('T', {...pago('Ingreso'), 'modo': 'Promedio'});
    final c = d.agenda(enero).single;
    d.libro.ingresos.add(
      Ingreso(id: 'a', fecha: enero, conceptoId: idDiezmo, cuentaId: 'popular', monto: 15000),
    );
    expect(() => d.confirmarMovimiento('T', c, enero, 15000, 'caja'), throwsStateError);
    d.confirmarMovimiento('T', c, enero, 15000, '', existente: 'a');
    expect(d.libro.ingresos.length, 1);
    expect(d.sugerencia(d.agenda(marzo).first), 15000);
  });
  test('Horario de silencio y avisos anticipados sin duplicación', () {
    d.programar('T', {...banco, 'minutos': 22 * 60, 'frecuencia': 'Una vez'});
    d.registrar('Avisos', 'T', {'resumen': true});
    expect(horarios(d, DateTime(2027)), [
      DateTime(2027, 1, 3, 7),
      DateTime(2027, 1, 5, 7),
      DateTime(2027, 1, 5, 8),
      DateTime(2027, 1, 6, 7),
    ]);
    d.avanzar('T', d.agenda(enero).single, 'Completada');
    expect(horarios(d, DateTime(2027)), isEmpty);
  });
  test('El resumen sale a la hora elegida y respeta el silencio', () {
    d.programar('T', {...banco, 'avisos': <int>[], 'frecuencia': 'Una vez'});
    final vence = d.agenda(DateTime(2028)).single.vence;
    List<DateTime> con(Ficha p) {
      d.registrar('Avisos', 'T', {'resumen': true, ...p});
      return horarios(d, DateTime(2027));
    }

    DateTime a(int dias, int hora, [int minuto = 0]) =>
        DateTime(vence.year, vence.month, vence.day + dias, hora, minuto);
    expect(con({}), contains(a(0, 8)));
    final tarde = con({'minutoResumen': 18 * 60 + 30});
    expect(tarde, contains(a(0, 18, 30)));
    expect(tarde, isNot(contains(a(0, 8))));
    expect(con({'minutoResumen': 22 * 60}), contains(a(1, 7)));
    expect(con({'minutoResumen': 5 * 60}), contains(a(0, 7)));
    expect(con({'minutoResumen': 22 * 60, 'silencio': 0, 'despertar': 0}), contains(a(0, 22)));
  });
  test('Cierre obligatorio, evidencia y restauración', () async {
    final dir = await Directory.systemTemp.createTemp('agenda');
    addTearDown(() => dir.delete(recursive: true));
    final a = Almacen(directorio: dir);
    await a.cargar();
    await a.operar((x, u) => x.programar(u, {...banco, 'bloquea': true}));
    await expectLater(a.operar((x, u) => x.cierre(u, 1, informe: 'pdf')), throwsStateError);
    await a.atender(
      a.datos.agenda(enero).single,
      'Completada',
      archivo: 'a.pdf',
      evidencia: 'YWJj',
    );
    await a.operar((x, u) => x.cierre(u, 1, informe: 'pdf'));
    await a.restaurar(Almacen.leerRespaldo(await a.bytesRespaldo()));
    expect(await a.adjunto(a.datos.tipo('Actividad').single['evidencia']), utf8.encode('abc'));
    expect(a.datos.cerrado('2027-01'), true);
  });
  test('V3 se abre sin agenda y conserva los expedientes', () {
    d.registrar('Presupuesto', 'T', {'depto': idGastosGenerales, 'monto': 4500, 'acta': '1'});
    final copia = Almacen.leerRespaldo(
      utf8.encode(jsonEncode({'app': 'tesoreria_acd', 'version': 3, 'datos': d.toJson()})),
    );
    expect(copia.programas, isEmpty);
    expect(copia.tipo('Presupuesto').single['monto'], 4500);
  });
  test('Las alertas de remesa y respaldo se resuelven al cumplir la obligación', () {
    d.libro.pendienteAnterior = 10000;
    expect(d.pendientesAutomaticos(enero, 1), contains('Remesa pendiente'));
    d.libro.egresos.add(
      Egreso(id: 'p', fecha: enero, cuentaId: 'caja', categoriaId: idRemesa, monto: 10000),
    );
    expect(d.pendientesAutomaticos(enero, 1), isNot(contains('Remesa pendiente')));
    expect(d.pendientesAutomaticos(enero, 1), contains('Respaldo externo pendiente'));
    d.ultimoRespaldo = enero;
    expect(d.pendientesAutomaticos(enero, 1), isNot(contains('Respaldo externo pendiente')));
  });
  test('Reemplazar una serie respeta los recordatorios individuales', () {
    final serie = d.programar('T', banco);
    d.avanzar('T', d.agenda(enero).single, 'Completada');
    d.pausar('T', serie['id'], true, enero);
    d.programar('T', {...banco, 'reemplaza': serie['id'], 'titulo': 'Estado nuevo'});
    expect(d.agenda(enero), isEmpty);
    expect(d.agenda(marzo).length, 2);
  });
  test('Ingreso confirmado crea un solo sobre y su regla histórica', () {
    d.programar('T', pago('Ingreso'));
    final c = d.agenda(enero).single;
    d.confirmarMovimiento('T', c, enero, 4500, 'RC-1');
    expect(d.libro.ingresos.single.regla?.id, idDiezmo);
    expect(d.libro.ingresos.single.recibo, 'RC-1');
    expect(() => d.confirmarMovimiento('T', c, enero, 4500, 'RC-1'), throwsStateError);
    expect(d.libro.ingresos.length, 1);
  });
  testWidgets('Plantillas y formularios de ingreso y egreso en pantalla estrecha', (t) async {
    almacen.datos = d;
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 760);
    addTearDown(t.view.reset);
    for (final clase in ['Tarea', 'Ingreso', 'Egreso']) {
      await t.pumpWidget(
        MaterialApp(
          home: EditarPrograma(
            key: ValueKey(clase),
            clase: clase,
            plantilla: clase == 'Tarea' ? banco['titulo'] : null,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.scrollUntilVisible(
        find.text('Guardar actividad'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Guardar actividad'), findsOneWidget);
    }
  });
  testWidgets('Agenda muestra una tarea y permite cancelar sin cambios', (t) async {
    almacen.datos = d;
    d.programar('T', {...banco, 'inicio': fechaIso(DateTime.now()), 'frecuencia': 'Una vez'});
    await t.pumpWidget(const MaterialApp(home: PantallaAgenda()));
    await t.tap(find.text(banco['titulo']));
    await t.pumpAndSettle();
    expect(find.text('Completar'), findsOneWidget);
    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
    expect(d.tipo('Actividad'), isEmpty);
  });
}
