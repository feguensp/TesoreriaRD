import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';import 'idioma.dart';


// El formato v2 fija los parámetros para que el archivo no controle el coste.
Future<SecretKey> _derivar(String clave, List<int> sal) => Pbkdf2(
  macAlgorithm: Hmac.sha256(),
  iterations: 600000,
  bits: 256,
).deriveKey(secretKey: SecretKey(utf8.encode(clave)), nonce: sal);

Future<Uint8List> proteger(Uint8List datos, String clave) => Isolate.run(() async {
  final azar = Random.secure();
  final sal = List.generate(16, (_) => azar.nextInt(256));
  final caja = await AesGcm.with256bits().encrypt(datos, secretKey: await _derivar(clave, sal));
  return utf8.encode(
    jsonEncode({
      'app': 'tesoreria_acd', // Marca del formato, no el nombre de la app.
      'version': 2,
      'sal': base64Encode(sal),
      'caja': base64Encode(caja.concatenation()),
    }),
  );
});

bool protegido(List<int> bytes) {
  final j = jsonDecode(utf8.decode(bytes));
  return j is Map && j['app'] == 'tesoreria_acd' && j['version'] == 2 && j.containsKey('caja');
}

Future<List<int>> abrirProtegido(List<int> bytes, String clave) => Isolate.run(() async {
  final j = jsonDecode(utf8.decode(bytes)) as Map;
  final sal = base64Decode(j['sal'] as String);
  if (sal.length != 16) throw FormatException(tr('Sal inválida'));
  final caja = SecretBox.fromConcatenation(
    base64Decode(j['caja'] as String),
    nonceLength: 12,
    macLength: 16,
  );
  return AesGcm.with256bits().decrypt(caja, secretKey: await _derivar(clave, sal));
});
