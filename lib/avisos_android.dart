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

final avisosAndroid = AvisosAndroid();

class AvisosAndroid {
  final _plugin = FlutterLocalNotificationsPlugin();
  final estado = ValueNotifier<String>(tr('Agenda disponible sin conexión'));
  bool _listo = false;
  Future<void> _cola = Future.value();
  Timer? _pendiente;
  void actualizar() {
    if (!almacen.listo || !Platform.isAndroid) return;
    _pendiente?.cancel();
    _pendiente = Timer(const Duration(milliseconds: 400), () => programar());
  }

  Future<void> programar({bool pedir = false}) {
    _cola = _cola.then((_) async {
      if (!Platform.isAndroid) {
        estado.value = tr('Los avisos del sistema requieren Android');
        return;
      }
      try {
        if (!_listo) {
          zonas.initializeTimeZones();
          await _plugin.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('@mipmap/ic_launcher'),
            ),
          );
          _listo = true;
        }
        final d = almacen.datos;
        final p = d.preferencias;
        final android = _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()!;
        if (p['activo'] != true) {
          await _plugin.cancelAllPendingNotifications();
          estado.value = tr('Avisos del dispositivo desactivados');
          return;
        }
        if (pedir) await android.requestNotificationsPermission();
        if (await android.areNotificationsEnabled() != true) {
          estado.value =
              tr('Active el permiso de notificaciones en Android. La agenda sigue disponible.');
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
        );
        final fechas = horarios(d, DateTime.now());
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
        estado.value = tr('Avisos programados: {0}. Horas aproximadas según Android.', [fechas.length]);
      } catch (e) {
        estado.value =
            tr('No se actualizaron los avisos de Android. Revise los permisos y vuelva a intentar.');
        debugPrint('Avisos: $e');
      }
    });
    return _cola;
  }
}
