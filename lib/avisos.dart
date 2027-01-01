import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as zonas;
import 'package:timezone/timezone.dart' as tz;
import 'agenda.dart';
import 'almacen.dart';
import 'datos_app.dart';
import 'idioma.dart';
import 'plataforma.dart';

/// iOS solo conserva 64 avisos pendientes por app.
const maximoAvisosIOS = 60;

final avisos = Avisos();

class Avisos {
  final _plugin = FlutterLocalNotificationsPlugin();
  final estado = ValueNotifier<String>(tr('Agenda disponible sin conexión'));
  bool _listo = false;
  Future<void> _cola = Future.value();
  Timer? _pendiente;
  bool get _admitidos => Platform.isAndroid || Platform.isIOS;

  /// Si el sistema permite avisar. Con [pedir], muestra antes la pregunta del sistema.
  Future<bool> _permitidos(bool pedir) async {
    if (esIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()!;
      if (pedir) await ios.requestPermissions(alert: true, sound: true);
      return (await ios.checkPermissions())?.isEnabled == true;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()!;
    if (pedir) await android.requestNotificationsPermission();
    return await android.areNotificationsEnabled() == true;
  }

  void actualizar() {
    if (!almacen.listo || !_admitidos) return;
    _pendiente?.cancel();
    _pendiente = Timer(const Duration(milliseconds: 400), () => programar());
  }

  Future<void> programar({bool pedir = false}) {
    _cola = _cola.then((_) async {
      if (!_admitidos) {
        estado.value = tr('Este dispositivo no admite avisos');
        return;
      }
      try {
        if (!_listo) {
          zonas.initializeTimeZones();
          await _plugin.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('@mipmap/ic_launcher'),
              // El permiso se pide al guardar las preferencias, no al abrir la app.
              iOS: DarwinInitializationSettings(
                requestAlertPermission: false,
                requestSoundPermission: false,
                requestBadgePermission: false,
              ),
            ),
          );
          _listo = true;
        }
        final d = almacen.datos;
        final p = d.preferencias;
        if (p['activo'] != true) {
          await _plugin.cancelAllPendingNotifications();
          estado.value = tr('Avisos del dispositivo desactivados');
          return;
        }
        if (!await _permitidos(pedir)) {
          estado.value =
              tr('Active el permiso de notificaciones en los ajustes del dispositivo. La agenda sigue disponible.');
          return;
        }
        final zona = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(zona.identifier));
        final sonar = p['sonido'] != false;
        final detalles = NotificationDetails(
          android: AndroidNotificationDetails(
            sonar ? 'agenda' : 'agenda_silenciosa',
            sonar ? tr('Agenda') : tr('Agenda silenciosa'),
            playSound: sonar,
            enableVibration: sonar,
            visibility: NotificationVisibility.private,
          ),
          iOS: DarwinNotificationDetails(presentSound: sonar, presentBadge: false),
        );
        final todas = horarios(d, DateTime.now());
        final fechas = esIOS ? todas.take(maximoAvisosIOS).toList() : todas;
        final previas = await _plugin.pendingNotificationRequests();
        final ids = <int>{};
        for (final fecha in fechas) {
          final id = fecha.millisecondsSinceEpoch ~/ 60000;
          ids.add(id);
          final clave = '$id-$sonar-${idioma.name}';
          if (previas.any((n) => n.id == id && n.payload == clave)) continue;
          await _plugin.zonedSchedule(
            id: id,
            scheduledDate: tz.TZDateTime.from(fecha, tz.local),
            title: nombreApp,
            body: tr('Revise las actividades de su agenda.'),
            notificationDetails: detalles,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: clave,
          );
        }
        for (final n in previas) {
          if (!ids.contains(n.id)) await _plugin.cancel(id: n.id);
        }
        estado.value = tr('Avisos programados: {0}. Las horas son aproximadas.', [fechas.length]);
      } catch (e) {
        estado.value =
            tr('No se actualizaron los avisos. Revise los permisos y vuelva a intentar.');
        debugPrint('Avisos: $e');
      }
    });
    return _cola;
  }
}
