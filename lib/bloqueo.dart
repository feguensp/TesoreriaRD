import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:path_provider/path_provider.dart';import 'idioma.dart';


final Bloqueo bloqueo = Bloqueo();

/// Pide la huella o el PIN del teléfono. La app no guarda ninguno de los dos.
Future<bool> _autenticarEnTelefono() => LocalAuthentication().authenticate(
  localizedReason: tr('Confirme su identidad para abrir la tesorería'),
  persistAcrossBackgrounding: true,
  authMessages: [
    AndroidAuthMessages(signInTitle: 'Tesorería ACD', cancelButton: tr('Cancelar'), signInHint: ''),
  ],
);

/// Bloqueo opcional de la app. Es una preferencia del teléfono y no viaja en los respaldos.
class Bloqueo extends ChangeNotifier {
  Bloqueo({Directory? directorio, Future<bool> Function()? autenticar})
    : _directorio = directorio,
      _autenticar = autenticar ?? _autenticarEnTelefono;
  final Directory? _directorio;
  final Future<bool> Function() _autenticar;

  /// Tiempo fuera de la app tras el cual se vuelve a pedir la huella.
  static const espera = Duration(minutes: 5);

  bool activo = false;
  bool bloqueado = false;
  String? error;
  bool _ocupado = false;
  DateTime? _oculta;

  Future<File> _archivo() async {
    final dir = _directorio ?? await getApplicationSupportDirectory();
    return File('${dir.path}/bloqueo.txt');
  }

  Future<void> cargar() async {
    try {
      activo = await (await _archivo()).exists();
    } catch (_) {
      activo = false;
    }
    bloqueado = activo;
    notifyListeners();
  }

  Future<bool> _confirmarIdentidad() async {
    if (_ocupado) return false;
    _ocupado = true;
    error = null;
    try {
      return await _autenticar();
    } on LocalAuthException catch (e) {
      error = switch (e.code) {
        LocalAuthExceptionCode.userCanceled || LocalAuthExceptionCode.systemCanceled => null,
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noBiometricHardware =>
          tr('El teléfono no tiene PIN, patrón ni huella. Configúrelos en los ajustes de Android.'),
        LocalAuthExceptionCode.temporaryLockout || LocalAuthExceptionCode.biometricLockout =>
          tr('Demasiados intentos. Espere un momento y vuelva a probar.'),
        _ => tr('No se pudo comprobar la identidad. Vuelva a probar.'),
      };
      return false;
    } catch (_) {
      error = tr('No se pudo comprobar la identidad. Vuelva a probar.');
      return false;
    } finally {
      _ocupado = false;
    }
  }

  Future<void> abrir() async {
    if (await _confirmarIdentidad()) bloqueado = false;
    notifyListeners();
  }

  /// Activar o desactivar exige la huella: así se sabe que funciona antes de depender de ella.
  Future<bool> cambiar(bool valor) async {
    if (!await _confirmarIdentidad()) return false;
    final f = await _archivo();
    if (valor) {
      await f.writeAsString('activo', flush: true);
    } else if (await f.exists()) {
      await f.delete();
    }
    activo = valor;
    notifyListeners();
    return true;
  }

  void ocultar([DateTime? ahora]) => _oculta = ahora ?? DateTime.now();

  void mostrar([DateTime? ahora]) {
    final desde = _oculta;
    _oculta = null;
    if (!activo || desde == null) return;
    final fuera = (ahora ?? DateTime.now()).difference(desde);
    if (!fuera.isNegative && fuera < espera) return;
    bloqueado = true;
    notifyListeners();
  }
}
