import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:path_provider/path_provider.dart';

import 'datos_app.dart';
import 'idioma.dart';


final Bloqueo bloqueo = Bloqueo();

/// Pide la huella o el PIN del teléfono. La app no guarda ninguno de los dos.
Future<bool> _autenticarEnTelefono() => LocalAuthentication().authenticate(
  localizedReason: tr('Confirme su identidad para abrir la tesorería'),
  persistAcrossBackgrounding: true,
  authMessages: [
    AndroidAuthMessages(signInTitle: nombreApp, cancelButton: tr('Cancelar'), signInHint: ''),
  ],
);

/// Bloqueo opcional de la app. Es una preferencia del teléfono y no viaja en los respaldos.
class Bloqueo extends ChangeNotifier {
  Bloqueo({Directory? directorio, Future<bool> Function()? autenticar})
    : _directorio = directorio,
      _autenticar = autenticar ?? _autenticarEnTelefono;
  final Directory? _directorio;
  final Future<bool> Function() _autenticar;

  /// Minutos fuera de la app tras los cuales se vuelve a pedir acceso. 0 es siempre, al salir.
  static const esperas = [0, 1, 5, 15, 30, 60, 240];
  static const personal = 60, compartido = 1;

  /// El mismo tiempo vale para la huella y para el PIN del perfil.
  int minutos = 30;

  bool activo = false;
  bool bloqueado = false;
  String? error;
  bool _ocupado = false;
  int _fuera = 0; // selectores del sistema abiertos por la app
  bool _tregua = false;
  DateTime? _oculta;

  Future<File> _archivo([String nombre = 'bloqueo']) async {
    final dir = _directorio ?? await getApplicationSupportDirectory();
    return File('${dir.path}/$nombre.txt');
  }

  Future<void> cargar() async {
    try {
      activo = await (await _archivo()).exists();
    } catch (_) {
      activo = false;
    }
    try {
      final guardado = int.tryParse(await (await _archivo('espera')).readAsString());
      if (esperas.contains(guardado)) minutos = guardado!;
    } catch (_) {
      // Sin elegir: se queda el de fábrica.
    }
    bloqueado = activo;
    notifyListeners();
  }

  Future<void> elegirEspera(int nueva) async {
    minutos = nueva;
    notifyListeners();
    await (await _archivo('espera')).writeAsString('$nueva', flush: true);
  }

  /// Abre algo del sistema, como elegir un archivo o compartir. Al volver no se pide acceso
  /// enseguida: se perdería el formulario a medias.
  Future<T> alSistema<T>(Future<T> Function() tarea) async {
    _fuera++;
    try {
      return await tarea();
    } finally {
      _fuera--;
    }
  }

  /// Lo que puede durar la ausencia que acaba de terminar.
  Duration get espera => Duration(minutes: _tregua ? max(minutos, 5) : minutos);

  /// Pide la huella o el bloqueo del dispositivo.
  Future<bool> confirmarIdentidad() async {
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
          tr('El dispositivo no tiene bloqueo de pantalla. Configúrelo en sus ajustes.'),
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
    if (await confirmarIdentidad()) bloqueado = false;
    notifyListeners();
  }

  /// Activar o desactivar exige la huella: así se sabe que funciona antes de depender de ella.
  Future<bool> cambiar(bool valor) async {
    if (!await confirmarIdentidad()) return false;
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

  void ocultar([DateTime? ahora]) {
    _oculta = ahora ?? DateTime.now();
    _tregua = _ocupado || _fuera > 0;
  }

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
