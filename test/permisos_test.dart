import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/aportantes.dart';
import 'package:tesoreria_rd/gestion.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/permisos.dart';
import 'package:tesoreria_rd/respaldo_seguro.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/comunes.dart';
import 'package:tesoreria_rd/ui/formularios.dart';

import 'ayuda.dart';

const pin = '2468';

void main() {
  late String prueba;
  late Directory dir;
  late Almacen a;
  var ahora = DateTime(2027, 3, 1, 9);

  setUpAll(() async => prueba = base64Encode(await proteger(utf8.encode('ACD'), pin)));
  setUp(() async {
    ahora = DateTime(2027, 3, 1, 9);
    dir = await Directory.systemTemp.createTemp('permisos');
    a = Almacen(directorio: dir, reloj: () => ahora);
    await a.cargar();
  });
  tearDown(() => dir.delete(recursive: true));

  /// Un perfil por rol, con el rol como nombre.
  void perfiles(Datos d, [Iterable<String>? roles]) {
    for (final r in roles ?? permisosDeRol.keys) {
      d.registrar('Perfil', 'T', {'nombre': 'P $r', 'rol': r, 'prueba': prueba, 'pin': true});
    }
  }

  Ingreso ingreso(String id, {String sobre = '', int monto = 500}) => Ingreso(
    id: id, sobreId: sobre, fecha: DateTime(a.libro.anio, 1, 2), conceptoId: idDiezmo, //
    cuentaId: 'caja', monto: monto,
  );
  Egreso egreso(String id) => Egreso(
    id: id, fecha: DateTime(a.libro.anio, 1, 3), cuentaId: 'caja', categoriaId: 'cat0', monto: 10, //
  );

  test('Cada rol hace solo lo suyo, aunque la pantalla no lo impida', () async {
    final acciones = <(String, Permiso, Future<void> Function())>[
      ('sobre nuevo', Permiso.registrar, () => a.guardarSobre([ingreso(nuevoId())])),
      (
        'editar sobre',
        Permiso.registrar,
        () => a.guardarSobre([ingreso('s1', sobre: 's', monto: 9)], reemplazar: {'s1', 's2'}),
      ),
      ('gasto', Permiso.registrar, () => a.operar((d, _) => d.libro.egresos.add(egreso(nuevoId())))),
      (
        'aportante',
        Permiso.registrar,
        () => a.operar((d, u) => d.guardarAportante(u, const Aportante('A900', 'Ana'), nuevo: true)),
      ),
      (
        'anular gasto',
        Permiso.anular,
        () => a.operar((d, _) => d.libro.egresos.removeWhere((e) => e.id == 'g'), motivo: 'x'),
      ),
      (
        'anular sobre',
        Permiso.anular,
        () => a.operar((d, _) => d.libro.ingresos.removeWhere((i) => i.sobreId == 's'), motivo: 'x'),
      ),
      ('cerrar mes', Permiso.cerrar, () => a.operar((d, u) => d.cierre(u, 1, informe: 'x'))),
      ('cuenta', Permiso.reglas, () => a.operar((d, _) => d.libro.cuentas.first.nombre = 'Otra')),
      ('iglesia', Permiso.reglas, () => a.operar((d, _) => d.iglesia = 'Otra')),
      (
        'perfil a mano',
        Permiso.administrar,
        () => a.operar((d, _) => d.tipo('Perfil').last['rol'] = rolTesorero),
      ),
      ('borrar bitácora', Permiso.administrar, () => a.operar((d, _) => d.registros.removeAt(0))),
      (
        'editar perfil',
        Permiso.administrar,
        () => a.editarPerfil(a.perfiles.last['id'], nombre: 'Otro', rol: 'Pastor'),
      ),
      ('eliminar perfil', Permiso.administrar, () => a.eliminarPerfil(a.perfiles.last['id'])),
      ('respaldo', Permiso.administrar, () async => a.prepararRespaldo()),
      ('restaurar', Permiso.administrar, () => a.restaurar(a.datos)),
      ('eliminar todo', Permiso.administrar, () => a.eliminarTodo()),
    ];
    await a.operar((d, _) {
      d.libro
        ..ingresos.addAll([ingreso('s1', sobre: 's'), ingreso('s2', sobre: 's')])
        ..egresos.add(egreso('g'));
      d.registrar('Avisos', 'T', {'activo': false});
      perfiles(d);
    });
    final partida = Datos.fromJson(a.datos.toJson());
    for (final rol in permisosDeRol.keys) {
      for (final (nombre, permiso, accion) in acciones) {
        a.datos = Datos.fromJson(partida.toJson());
        // Sin repetir la clave, que es lenta a propósito: su comprobación tiene otra prueba.
        a.abrirSesionDePrueba(a.perfiles.firstWhere((p) => p['rol'] == rol)['id']);
        final antes = jsonEncode(a.datos.toJson());
        if (permisosDeRol[rol]!.contains(permiso)) {
          await accion();
        } else {
          await expectLater(accion(), throwsStateError, reason: '$rol: $nombre');
          expect(jsonEncode(a.datos.toJson()), antes, reason: '$rol: $nombre');
        }
        if (nombre == 'eliminar todo' && rol == rolTesorero) await a.cargar();
      }
    }
  });

  test('El camino de los formularios también comprueba; consultar otro año se permite', () async {
    await a.operar((d, _) {
      perfiles(d);
      d.libros[d.activo + 1] = Datos.inicial(anio: d.activo + 1).libro;
    });
    a.abrirSesionDePrueba(a.perfiles.firstWhere((p) => p['rol'] == 'Pastor')['id']);
    expect(await a.cambiar(() => a.libro.egresos.add(egreso('x'))), isFalse);
    expect(a.libro.egresos, isEmpty);
    final anio = a.datos.activo;
    expect(await a.cambiar(() => a.datos.activo = anio + 1), isTrue);
    await a.anotarExportacion('Informe.pdf');
    final r = a.datos.tipo('Exportación').single;
    expect([r['usuario'], r['archivo']], ['P Pastor', 'Informe.pdf']);
    a.abrirSesionDePrueba(a.perfiles.firstWhere((p) => p['rol'] == 'Asistente')['id']);
    await a.anotarExportacion('Otro.pdf');
    expect(a.datos.tipo('Exportación'), hasLength(1));
    validarGestion(a.datos);
  });

  testWidgets('Quien consulta ve todas las pantallas sin botones para cambiar nada', (t) async {
    datosDePrueba();
    perfiles(almacen.datos);
    almacen.abrirSesionDePrueba(almacen.perfiles.firstWhere((p) => p['rol'] == 'Auditor')['id']);
    addTearDown(almacen.salir);
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 4000);
    addTearDown(t.view.reset);
    const prohibidos = [
      'Guardar', 'Guardar sobre', 'Guardar gasto', 'Guardar conteo', 'Registrar conteo', 'Cuadrar', //
      'Depositar', 'Mover dinero', 'Trasladar', 'Editar', 'Crear perfil', 'Crear un respaldo', //
      'Eliminar todos los datos', 'Anotar saldo del estado de cuenta', 'Nueva solicitud', //
      'Registrar presupuesto anual', 'Aplicar pago', 'Comparar con el campo', 'Revisar apellidos', //
    ];
    // A estas no se llega sin permiso, y su guardado también lo comprueba.
    const inaccesibles = {
      'eliminar', 'respaldo', 'perfiles', 'perfil nuevo', 'PIN nuevo', 'agregar varios', //
      'revisar lista', 'revisar apellidos', 'preferencias', 'tarea', 'ingreso programado', //
      'egreso programado', 'acceso',
    };
    for (final e in pantallasDePrueba().entries) {
      if (inaccesibles.contains(e.key)) continue;
      await t.pumpWidget(TemaActual(
        key: UniqueKey(),
        preferencia: TemaEnMemoria(),
        child: MaterialApp(theme: temaTesoreria(Brightness.light), home: e.value),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: e.key);
      final informe = e.key.startsWith('informe ');
      for (final x in prohibidos) {
        if (informe && x == 'Guardar') continue; // Guardar el PDF es exportar.
        expect(find.text(x), findsNothing, reason: '${e.key}: $x');
      }
      expect(find.byType(FloatingActionButton), findsNothing, reason: e.key);
      expect(find.byTooltip('Registrar'), findsNothing, reason: e.key);
    }
    final i = almacen.libro.ingresos.first;
    await t.pumpWidget(MaterialApp(
      key: UniqueKey(),
      theme: temaTesoreria(Brightness.light),
      home: FormIngreso(original: i),
    ));
    await t.pumpAndSettle();
    expect(find.textContaining('Solo consulta'), findsOneWidget);
    expect(find.byTooltip('Anular sobre completo (1 líneas)'), findsNothing);
    expect(find.byTooltip('Compartir recibo'), findsOneWidget);
    await t.tap(find.byType(TextField).first, warnIfMissed: false);
    await t.pump();
    expect(t.testTextInput.isVisible, isFalse);
    expect(find.byType(PieAccion), findsNothing);
  });
}
