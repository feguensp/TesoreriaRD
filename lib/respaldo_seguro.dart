// Cifra los respaldos con una clave. El mismo formato guarda la prueba del PIN de cada perfil.
import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'idioma.dart';

/// Extensión de los respaldos exportados.
const extensionRespaldo = 'tsrb';

// El archivo: marca, versión, sal, nonce, datos cifrados y comprobación.
// El primer byte no es texto: así ningún programa lo toma por un archivo editable.
const _marca = [0x89, 0x54, 0x53, 0x52, 0x42]; // ‰TSRB
const _version = 3; // la 2 era la misma caja dentro de un JSON
const _sal = 16, _nonce = 12, _mac = 16;
const _cabecera = 6; // marca y versión

// El formato fija los parámetros para que el archivo no controle el coste.
Future<SecretKey> _derivar(String clave, List<int> sal) => Pbkdf2(
  macAlgorithm: Hmac.sha256(),
  iterations: 600000,
  bits: 256,
).deriveKey(secretKey: SecretKey(utf8.encode(clave)), nonce: sal);

Future<Uint8List> proteger(Uint8List datos, String clave) => Isolate.run(() async {
  final azar = Random.secure();
  final sal = List.generate(_sal, (_) => azar.nextInt(256));
  const cabecera = [..._marca, _version];
  final caja = await AesGcm.with256bits().encrypt(
    datos,
    secretKey: await _derivar(clave, sal),
    aad: cabecera,
  );
  return (BytesBuilder(copy: false)
        ..add(cabecera)
        ..add(sal)
        ..add(caja.concatenation()))
      .takeBytes();
});

bool _binario(List<int> b) {
  for (var i = 0; i < _marca.length; i++) {
    if (i >= b.length || b[i] != _marca[i]) return false;
  }
  return true;
}

/// Si hace falta la clave para abrirlo. Un archivo de otro tipo lanza un error que se puede mostrar.
bool protegido(List<int> bytes) {
  if (_binario(bytes)) {
    if (bytes.length > _marca.length && bytes[_marca.length] > _version) {
      throw FormatException(tr('El respaldo es de una versión más nueva de la app.'));
    }
    return true;
  }
  try {
    final j = jsonDecode(utf8.decode(bytes));
    return j is Map && j['app'] == 'tesoreria_acd' && j['version'] == 2 && j.containsKey('caja');
  } on FormatException {
    throw FormatException(tr('Este archivo no es un respaldo de Tesorería.'));
  }
}

Future<List<int>> abrirProtegido(List<int> bytes, String clave) => Isolate.run(() async {
  final List<int> sal, caja, aad;
  if (_binario(bytes)) {
    if (bytes.length < _cabecera + _sal + _nonce + _mac) throw StateError('Archivo incompleto');
    aad = bytes.sublist(0, _cabecera);
    sal = bytes.sublist(_cabecera, _cabecera + _sal);
    caja = bytes.sublist(_cabecera + _sal);
  } else {
    final j = jsonDecode(utf8.decode(bytes)) as Map;
    aad = const [];
    sal = base64Decode(j['sal'] as String);
    caja = base64Decode(j['caja'] as String);
    if (sal.length != _sal) throw FormatException(tr('Sal inválida'));
  }
  return AesGcm.with256bits().decrypt(
    SecretBox.fromConcatenation(caja, nonceLength: _nonce, macLength: _mac),
    secretKey: await _derivar(clave, sal),
    aad: aad,
  );
});
