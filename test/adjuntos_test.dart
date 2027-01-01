import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/adjuntos.dart';
import 'package:tesoreria_acd/almacen.dart';
import 'package:tesoreria_acd/gestion.dart';
import 'package:tesoreria_acd/modelos.dart';

void main() {
  late Directory dir;
  late Almacen a;
  final soporte = List<int>.generate(60000, (i) => i * 7 % 256);

  Future<Directory> temporal() async {
    final d = await Directory.systemTemp.createTemp('adjuntos');
    addTearDown(() => d.delete(recursive: true));
    return d;
  }

  Future<Almacen> abrir(Directory d) async {
    final x = Almacen(directorio: d);
    await x.cargar();
    expect(x.errorCarga, isNull);
    return x;
  }

  Future<void> solicitar(Almacen x) => x.operar(
    (d, u) => d.solicitar(u, idGastosGenerales, 500, 'Proveedor', 'Compra', 'foto.jpg', soporte),
  );
  String valor(Almacen x) => x.datos.tipo('Solicitud').last['soporte'];
  List<File> archivos(Directory d) =>
      Directory('${d.path}/adjuntos').listSync().whereType<File>().toList();

  setUp(() async {
    dir = await temporal();
    a = await abrir(dir);
  });

  test('El soporte queda fuera del libro y no se duplica', () async {
    await solicitar(a);
    await solicitar(a);
    expect(esAdjunto(valor(a)), isTrue);
    expect(archivos(dir).length, 1);
    expect(File('${dir.path}/tesoreria.json').lengthSync(), lessThan(soporte.length));
    expect(await a.adjunto(valor(await abrir(dir))), soporte);
  });

  test('Un libro v4 se migra al abrir sin perder el soporte', () async {
    final d = Datos.inicial()
      ..solicitar('T', idGastosGenerales, 500, 'P', 'C', 'foto.jpg', soporte);
    final f = File('${dir.path}/tesoreria.json');
    await f.writeAsString(
      jsonEncode({'app': 'tesoreria_acd', 'version': 4, 'datos': d.toJson()}),
    );
    final x = await abrir(dir);
    expect(esAdjunto(valor(x)), isTrue);
    expect(jsonDecode(f.readAsStringSync())['version'], 6);
    expect(await x.adjunto(valor(x)), soporte);
  });

  test('El respaldo lleva los soportes a otro teléfono', () async {
    await solicitar(a);
    final copia = await a.prepararRespaldo();
    expect(copia.faltan, 0);
    final otra = await temporal();
    final b = await abrir(otra);
    await b.restaurar(Almacen.leerRespaldo(copia.bytes));
    expect(esAdjunto(valor(b)), isTrue);
    expect(await b.adjunto(valor(b)), soporte);
  });

  test('Un soporte dañado o ausente se informa y no impide respaldar', () async {
    await solicitar(a);
    final f = archivos(dir).single;
    await f.writeAsBytes([1, 2, 3]);
    await expectLater(a.adjunto(valor(a)), throwsStateError);
    await f.delete();
    await expectLater(a.adjunto(valor(a)), throwsStateError);
    final copia = await a.prepararRespaldo();
    expect(copia.faltan, 1);
    Almacen.leerRespaldo(copia.bytes);
  });

  test('La limpieza solo borra lo que ningún libro ni copia menciona', () async {
    await solicitar(a);
    final usado = archivos(dir).single.path;
    final huerfano = File('${dir.path}/adjuntos/${'0' * 64}')..writeAsBytesSync([1]);
    await abrir(dir);
    expect(huerfano.existsSync(), isFalse);
    expect(File(usado).existsSync(), isTrue);

    // Tras restaurar un libro vacío, la copia previa aún lo necesita.
    await a.restaurar(Datos.inicial());
    await abrir(dir);
    expect(File(usado).existsSync(), isTrue);
  });
}
