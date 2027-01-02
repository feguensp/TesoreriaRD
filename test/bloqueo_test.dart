import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/bloqueo.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/ui/bloqueo.dart';

void main() {
  test('La preferencia exige identidad, persiste y vuelve a bloquear tras el tiempo elegido', () async {
    final dir = await Directory.systemTemp.createTemp('bloqueo');
    addTearDown(() => dir.delete(recursive: true));
    var permitir = false;
    Bloqueo nuevo() => Bloqueo(directorio: dir, autenticar: () async => permitir);
    final b = nuevo();
    await b.cargar();
    expect(b.bloqueado, isFalse);
    expect(await b.cambiar(true), isFalse);
    expect(b.activo, isFalse);
    permitir = true;
    expect(await b.cambiar(true), isTrue);

    final t = DateTime(2027, 1, 2, 9);
    await b.elegirEspera(5);
    b.ocultar(t);
    b.mostrar(t.add(const Duration(minutes: 4)));
    expect(b.bloqueado, isFalse);
    b.ocultar(t);
    b.mostrar(t.add(const Duration(minutes: 5)));
    expect(b.bloqueado, isTrue);

    final otro = nuevo();
    await otro.cargar();
    expect(otro.bloqueado, isTrue);
    permitir = false;
    await otro.abrir();
    expect(otro.bloqueado, isTrue);
    permitir = true;
    await otro.abrir();
    expect(otro.bloqueado, isFalse);
    expect(await otro.cambiar(false), isTrue);
    final ultimo = nuevo();
    await ultimo.cargar();
    expect(ultimo.bloqueado, isFalse);
  });

  testWidgets('Bloqueada, tapa la app, «atrás» no la cierra y el formulario se conserva', (t) async {
    addTearDown(() => bloqueo.bloqueado = false);
    await t.pumpWidget(
      GuardiaBloqueo(
        child: MaterialApp(
          theme: temaTesoreria(Brightness.light),
          builder: conBloqueo,
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.push(
                c,
                MaterialPageRoute<void>(builder: (_) => const Scaffold(body: TextField())),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'a medias');
    bloqueo.bloqueado = true;
    bloqueo.notifyListeners();
    await t.pumpAndSettle();
    expect(find.text('Tesorería bloqueada'), findsOneWidget);
    expect(find.text('a medias'), findsNothing);

    await t.binding.handlePopRoute();
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/backgesture',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('startBackGesture', {
          'touchOffset': [5.0, 300.0],
          'progress': 0.0,
          'swipeEdge': 0,
        }),
      ),
      (_) {},
    );
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/backgesture',
      const StandardMethodCodec().encodeMethodCall(const MethodCall('commitBackGesture')),
      (_) {},
    );
    await t.pumpAndSettle();
    expect(find.text('Tesorería bloqueada'), findsOneWidget);

    bloqueo.bloqueado = false;
    bloqueo.notifyListeners();
    await t.pumpAndSettle();
    expect(find.text('a medias'), findsOneWidget);
  });
}
