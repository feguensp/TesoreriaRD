import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/agenda.dart';
import 'package:tesoreria_rd/bloqueo.dart';
import 'package:tesoreria_rd/gestion.dart';
import 'package:tesoreria_rd/intentos.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/permisos.dart';
import 'package:tesoreria_rd/respaldo_seguro.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/perfiles.dart';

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

  test('Cinco fallos obligan a esperar, también después de reiniciar, y acertar lo olvida', () async {
    expect([for (final n in [4, 5, 6, 7, 10, 40]) Intentos.pausa(n).inSeconds], [0, 30, 60, 120, 900, 900]);
    await a.operar((d, _) => perfiles(d, [rolTesorero]));
    for (var i = 0; i < 5; i++) {
      await expectLater(a.entrar('P $rolTesorero', '0000'), throwsStateError);
    }
    await expectLater(a.entrar('P $rolTesorero', pin), throwsStateError);
    ahora = ahora.add(const Duration(seconds: 20));
    a = Almacen(directorio: dir, reloj: () => ahora);
    await a.cargar();
    final p = a.perfiles.single;
    expect(a.esperaDe(p), const Duration(seconds: 10));
    await expectLater(a.entrar('P $rolTesorero', pin), throwsStateError);
    // Atrasar el reloj no acorta la espera ni la hace eterna.
    ahora = ahora.subtract(const Duration(days: 30));
    expect(a.esperaDe(p), const Duration(seconds: 30));
    ahora = ahora.add(const Duration(seconds: 30));
    await expectLater(a.entrar('P $rolTesorero', '0000'), throwsStateError);
    expect(a.esperaDe(p), const Duration(minutes: 1));
    ahora = ahora.add(const Duration(minutes: 1));
    await a.entrar('P $rolTesorero', pin);
    expect(a.puede(Permiso.administrar), isTrue);
    await expectLater(a.comprobarMiClave('0000'), throwsStateError);
    expect(a.esperaDe(p), Duration.zero);
    // No viaja en los respaldos.
    expect(utf8.decode(await a.bytesRespaldo()), isNot(contains('veces')));
  });

  test('Un perfil de la 1.0.0 entra con su clave y pasa a PIN', () async {
    const clave = 'clave-de-prueba-1';
    final vieja = base64Encode(await proteger(utf8.encode('ACD'), clave));
    await a.operar((d, _) => d.registrar('Perfil', 'T', {'nombre': 'Ana', 'rol': rolTesorero, 'prueba': vieja}));
    Almacen.leerRespaldo(utf8.encode(await File('${dir.path}/tesoreria.json').readAsString()));
    await a.entrar('Ana', clave);
    for (final malo in ['12', '12345', 'abcd', '١٢٣٤']) {
      await expectLater(a.cambiarMiPin(clave, malo), throwsStateError, reason: malo);
    }
    await a.cambiarMiPin(clave, pin);
    a.salir();
    await expectLater(a.entrar('Ana', clave), throwsStateError);
    await a.entrar('Ana', pin);
    expect(a.datos.tipo('Acceso').last['accion'], 'PIN nuevo');
  });

  test('Renombrar conserva las tareas; eliminar las pasa a Tesorería; queda un tesorero', () async {
    await a.operar((d, _) {
      perfiles(d, [rolTesorero, 'Conteo']);
      d.programar('T', {
        'clase': 'Tarea', 'titulo': 'Contar', 'inicio': fechaIso(DateTime(2027, 1, 2)), 'fin': '', //
        'prioridad': 'Alta', 'minutos': 480, 'frecuencia': 'Mensual', 'regla': reglas.first, //
        'intervalo': 1, 'responsable': 'P Conteo', 'cuenta': '',
      });
    });
    final [t, c] = a.perfiles.map((p) => p['id'] as String).toList();
    a.abrirSesionDePrueba(t);
    await a.editarPerfil(c, nombre: ' Luis ', rol: 'Conteo');
    expect(a.datos.programas.single['responsable'], 'Luis');
    await expectLater(a.editarPerfil(c, nombre: 'p  TESORERÍA', rol: 'Conteo'), throwsStateError);
    await expectLater(a.editarPerfil(t, nombre: 'Ana', rol: 'Pastor'), throwsStateError);
    await expectLater(a.eliminarPerfil(t), throwsStateError);
    await a.editarPerfil(t, nombre: 'Ana', rol: rolTesorero);
    expect([a.usuario, a.rol], ['Ana', rolTesorero], reason: 'la sesión sigue abierta');
    await a.eliminarPerfil(c);
    expect(a.datos.programas.single['responsable'], rolTesorero);
    expect([for (final r in a.datos.tipo('Acceso')) (r['accion'], r['perfil'], r['anterior'])], [
      ('Perfil editado', 'Luis', 'P Conteo'),
      ('Perfil editado', 'Ana', 'P $rolTesorero'),
      ('Perfil eliminado', 'Luis', null),
    ]);
    expect(jsonEncode(a.datos.tipo('Acceso').toList()), isNot(contains(prueba)));
    validarGestion(a.datos);
  });

  test('Solo el único tesorero restablece su PIN, y solo si el dispositivo lo confirma', () async {
    await a.operar((d, _) => perfiles(d, [rolTesorero, 'Asistente']));
    final [t, s] = a.perfiles.toList();
    expect([a.puedeRestablecer(t), a.puedeRestablecer(s)], [true, false]);
    await expectLater(a.restablecerPin(s['id'], '1357', () async => true), throwsStateError);
    expect(await a.restablecerPin(t['id'], '1357', () async => false), isFalse);
    expect(await a.restablecerPin(t['id'], '1357', () async => true), isTrue);
    expect(a.rol, 'Bloqueado', reason: 'hay que entrar con el PIN nuevo');
    await expectLater(a.entrar(t['nombre'], pin), throwsStateError);
    await a.entrar(t['nombre'], '1357');
    await a.editarPerfil(s['id'], nombre: 'Segundo', rol: rolTesorero);
    expect(a.perfiles.any(a.puedeRestablecer), isFalse);
  });

  test('El tiempo elegido se conserva y elegir un archivo no cierra la sesión', () async {
    Bloqueo nuevo() => Bloqueo(directorio: dir, autenticar: () async => true);
    final b = nuevo();
    await b.cargar();
    expect(b.minutos, 30);
    await b.cambiar(true);
    await b.elegirEspera(0);
    final t = DateTime(2027, 1, 2, 9);
    b
      ..ocultar(t)
      ..mostrar(t);
    expect(b.bloqueado, isTrue);
    await b.abrir();
    await b.alSistema(() async {
      b
        ..ocultar(t)
        ..mostrar(t.add(const Duration(minutes: 4)));
      expect(b.bloqueado, isFalse);
      expect(b.espera, const Duration(minutes: 5));
      b
        ..ocultar(t)
        ..mostrar(t.add(const Duration(minutes: 5)));
      expect(b.bloqueado, isTrue);
    });
    final otro = nuevo();
    await otro.cargar();
    expect(otro.minutos, 0);
  });

  testWidgets('El PIN nuevo se repite, y el teclado físico también sirve', (t) async {
    String? elegido;
    await t.pumpWidget(MaterialApp(
      theme: temaTesoreria(Brightness.light),
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () => Navigator.push(
            c,
            MaterialPageRoute<bool>(
              builder: (_) => PantallaPin(
                titulo: 'PIN',
                nuevo: true,
                alCompletar: (v) async => elegido = v,
              ),
            ),
          ),
          child: const Text('Abrir'),
        ),
      ),
    ));
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    Future<void> teclear(String s) async {
      for (final d in s.split('')) {
        await t.tap(find.text(d));
        await t.pump();
      }
      await t.pumpAndSettle();
    }

    await teclear('1234');
    expect(find.text('Repita el PIN'), findsOneWidget);
    await teclear('1235');
    expect(find.text('No coinciden. Empiece de nuevo.'), findsOneWidget);
    await teclear('123');
    await t.tap(find.byTooltip('Borrar'));
    await teclear('34');
    await t.sendKeyEvent(LogicalKeyboardKey.digit1);
    await t.sendKeyEvent(LogicalKeyboardKey.digit2);
    await t.sendKeyEvent(LogicalKeyboardKey.digit3);
    await t.sendKeyEvent(LogicalKeyboardKey.digit4);
    await t.pumpAndSettle();
    expect(elegido, '1234');
    expect(find.text('Abrir'), findsOneWidget);
  });
}
