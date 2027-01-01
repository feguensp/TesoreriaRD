import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/contabilidad.dart';
import 'package:tesoreria_acd/gestion.dart';
import 'package:tesoreria_acd/modelos.dart';
import 'package:tesoreria_acd/pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late Almacen a;
  late Datos d;
  late Libro l;
  late DateTime sabado;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('gest');
    a = Almacen(directorio: dir);
    await a.cargar();
    d = a.datos;
    l = d.libro;
    sabado = DateTime(l.anio, 1, 2);
  });
  tearDown(() async => dir.delete(recursive: true));
  Ingreso ingreso(String id, {int monto = 10000, String metodo = 'Efectivo'}) => Ingreso(
    id: id,
    sobreId: id,
    fecha: sabado,
    cuentaId: metodo == 'Efectivo' ? 'caja' : 'popular',
    monto: monto,
    conceptoId: idDiezmo,
    metodo: metodo,
  );
  Conteo conteo(String id) => Conteo(id: id, fecha: sabado, cantidades: {100: 1});
  test('N01 dos cultos, revisión distinta y cuadre por medio', () {
    final c = conteo('c'), otro = conteo('b');
    l.conteos.addAll([c, otro]);
    l.ingresos.addAll([ingreso('a'), ingreso('b'), ingreso('c', metodo: 'Transferencia')]);
    expect(() => d.confirmarLote('T', c, 'AM', 'Ana', ' ANA ', {'a'}), throwsStateError);
    expect(() => d.confirmarLote('T', c, 'AM', 'Ana', 'Beto', {'c'}), throwsStateError);
    d.confirmarLote('T', c, 'AM', 'Ana', 'Beto', {'a'});
    expect(() => d.confirmarLote('T', otro, 'PM', 'Ana', 'Beto', {'a'}), throwsStateError);
    d.confirmarLote('T', otro, 'PM', 'Ana', 'Beto', {'b'});
    expect(d.asignadas, {'a', 'b'});
  });
  test('N02 transferencias excluidas y depósitos parciales, sin duplicar ingresos', () async {
    final c = conteo('c')..transferencia = 3000;
    l.conteos.add(c);
    l.ingresos.addAll([ingreso('a'), ingreso('b', monto: 3000, metodo: 'Transferencia')]);
    final lote = d.confirmarLote('T', c, 'Culto', 'Ana', 'Beto', {'a', 'b'});
    expect(d.porDepositar(lote, 'caja'), 10000);
    d.depositar('T', lote, 'caja', 'popular', 6000, sabado, '001');
    expect(d.porDepositar(lote, 'caja'), 4000);
    expect(() => d.depositar('T', lote, 'caja', 'popular', 5000, sabado, '002'), throwsStateError);
    d.depositar('T', lote, 'caja', 'popular', 4000, sabado, '002');
    expect(Calculo(l).resumen(1).ingresos, 13000);
    expect(Calculo(l).saldoCuenta('popular', 1), 13000);
    expect(d.porDepositar(lote, 'caja'), 0);
    await expectLater(
      a.operar((x, u) => x.libro.ingresos.clear(), motivo: 'Error'),
      throwsStateError,
    );
    await expectLater(a.operar((x, u) => x.libro.trasladosCuenta.first.monto++), throwsStateError);
  });
  test('N03 rango de siete días y diferencia de un peso', () {
    l.ingresos.addAll([
      ingreso('a')..aportante = 'Privado',
      ingreso('b')..fecha = sabado.add(const Duration(days: 7)),
    ]);
    final fila = d.cotejar('T', sabado, idDiezmo, 'D-01', 9900);
    expect(fila['diferencia'], 100);
    expect(jsonEncode(fila), isNot(contains('Privado')));
    expect(() => d.cotejar('T', sabado, idDiezmo, '=SUM(1)', 0), throwsStateError);
  });
  test('N04 pago único de enero aplicado a diciembre, acuse independiente', () {
    final anterior = l.anio;
    l.ingresos.add(ingreso('a')..fecha = DateTime(anterior, 12, 30));
    final nuevo = Calculo(l).libroSiguiente();
    d.libros[nuevo.anio] = nuevo;
    d.activo = nuevo.anio;
    final e = Egreso(
      id: 'e',
      fecha: DateTime(nuevo.anio),
      cuentaId: 'caja',
      categoriaId: idRemesa,
      monto: 4000,
    );
    nuevo.egresos.add(e);
    final p = '$anterior-12';
    final r = d.aplicarPago('T', e, p, '001');
    expect(d.obligado(p) - d.enviado(p), 6000);
    expect(d.enviado(p, confirmado: true), 0);
    expect(() => d.aplicarPago('T', e, p, '002'), throwsStateError);
    d.acusar('T', r, 'A12');
    expect(d.enviado(p, confirmado: true), 4000);
    expect(nuevo.egresos.length, 1);
    expect(Calculo(nuevo).pendiente(1), 6000);
  });
  test('N05 sesión de conteo y revisor no pueden modificar el libro', () async {
    const clave = 'Prueba de perfil';
    await a.crearPerfil('Juana', 'Tesorería', clave);
    await a.crearPerfil('Ana', 'Conteo', clave);
    await a.crearPerfil('Luis', 'Revisión', clave);
    a.salir();
    expect(a.rol, 'Bloqueado');
    await expectLater(a.entrar('Ana', 'incorrecta'), throwsStateError);
    await a.entrar('Ana', clave);
    await expectLater(a.bytesRespaldo(), throwsStateError);
    await a.registrarConteo(conteo('c'), 'Culto');
    await expectLater(a.guardarSobre([ingreso('a')]), throwsStateError);
    a.salir();
    await a.entrar('Luis', clave);
    await expectLater(a.registrarConteo(conteo('d'), 'Culto'), throwsStateError);
    await expectLater(a.operar((x, u) => x.libro.conteos.clear()), throwsStateError);
    await expectLater(a.restaurar(Datos.inicial()), throwsStateError);
    expect(a.libro.conteos.length, 1);
    final otra = Almacen(directorio: dir);
    await otra.cargar();
    expect(otra.rol, 'Bloqueado');
  }, timeout: const Timeout(Duration(minutes: 4)));
  test('N06 anular conserva el original y registra motivo, autor y fecha en respaldo', () async {
    d.tesorero = 'Ana';
    final e = Egreso(
      id: 'g',
      fecha: sabado,
      cuentaId: 'caja',
      categoriaId: l.categorias.first.id,
      monto: 500,
    );
    await a.cambiar(() => l.egresos.add(e));
    expect(Calculo(l).saldoCuenta('caja', 1), -500);
    await expectLater(a.operar((x, u) => x.libro.egresos.clear()), throwsStateError);
    await a.operar((x, u) => x.libro.egresos.clear(), motivo: 'Duplicado');
    await a.restaurar(Almacen.leerRespaldo(await a.bytesRespaldo()));
    final r = a.datos.tipo('Movimiento').last;
    expect(r['anterior']['monto'], 500);
    expect(r['usuario'], 'Ana');
    expect(r['motivo'], 'Duplicado');
    expect(DateTime.tryParse(r['instante']), isNotNull);
    expect(Calculo(a.libro).saldoCuenta('caja', 1), 0);
  });
  test(
    'N07 cierre bloquea ajustes, arrastre y movimientos, permite febrero y conserva revisiones',
    () async {
      await a.operar((x, u) => x.cierre(u, 1, informe: 'a'));
      await expectLater(a.guardarSobre([ingreso('x')]), throwsStateError);
      await a.cambiar(() => a.libro.cuentas.first.inicial = 400);
      expect(a.errorGuardado, isNotNull);
      expect(a.libro.cuentas.first.inicial, 0);
      await expectLater(a.operar((x, u) => x.libro.pendienteAnterior = 100), throwsStateError);
      await a.guardarSobre([ingreso('y')..fecha = DateTime(l.anio, 2)]);
      await expectLater(a.operar((x, u) => x.cierre(u, 1)), throwsStateError);
      await a.operar((x, u) => x.cierre(u, 1, motivo: 'Corrección'));
      await a.guardarSobre([ingreso('x')]);
      await a.operar((x, u) => x.cierre(u, 1, informe: 'b'));
      expect(a.datos.tipo('Cierre').map((r) => r['informe']), ['a', '', 'b']);
    },
  );
  test('N08 presupuesto distinto de designaciones y saldo', () {
    final id = l.departamentos.firstWhere((f) => f.id != 'construccion').id;
    d.presupuestar('T', id, 20000, 'Acta 1');
    l.ingresos.add(
      ingreso('i')
        ..conceptoId = 'protemplo'
        ..deptoId = 'construccion',
    );
    expect(d.tipo('Presupuesto').single['monto'], 20000);
    expect(Calculo(l).departamentos(1).firstWhere((s) => s.depto.id == id).designado, 0);
  });
  test('N09 rechazo, aprobación única y soporte tras restaurar', () async {
    Ficha solicitud() =>
        d.solicitar('T', idGastosGenerales, 500, 'Proveedor', 'Compra', 'ticket.pdf', [1, 2, 3]);
    d.resolver('T', solicitud(), false, 'Acta 1');
    expect(l.egresos, isEmpty);
    final s = solicitud();
    void aprobar() => d.resolver(
      'T',
      s,
      true,
      'Acta 2',
      cuenta: 'caja',
      categoria: l.categorias.firstWhere((c) => c.id != idRemesa).id,
      fecha: sabado,
    );
    aprobar();
    expect(aprobar, throwsStateError);
    await a.restaurar(Almacen.leerRespaldo(await a.bytesRespaldo()));
    expect(a.libro.egresos.single.id, a.datos.tipo('Decisión').last['egreso']);
    expect(await a.adjunto(a.datos.tipo('Solicitud').last['soporte']), [1, 2, 3]);
  });
  test('N10 homónimos, anónimos, período y anulaciones', () async {
    Ingreso aporte(String id) => ingreso(id)
      ..personaId = 'p'
      ..aportante = 'Alex';
    await a.guardarSobre([
      aporte('a'),
      aporte('b'),
      aporte('c')..personaId = 'otro',
      aporte('d')..aportante = '',
      aporte('e')..fecha = DateTime(l.anio, 2),
    ]);
    expect(d.estado('p', 1, 1).length, 2);
    expect((await pdfEstadoIndividual(d, 'p', 1, 1)).take(4), ascii.encode('%PDF'));
    l.ingresos.first.aportante = 'Nombre distinto';
    await expectLater(pdfEstadoIndividual(d, 'p', 1, 1), throwsStateError);
    l.ingresos.first.aportante = 'Alex';
    await a.operar((x, u) => x.libro.ingresos.removeWhere((i) => i.id == 'b'), motivo: 'Error');
    expect(a.datos.estado('p', 1, 1).single.id, 'a');
  });
}
