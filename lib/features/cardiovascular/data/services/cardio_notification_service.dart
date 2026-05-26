import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/entities/cardio_models.dart';

class CardioNotificationService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  Future<bool> initialize() async {
    tzdata.initializeTimeZones();
    try {
      final timezoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (_) {
      // fallback: keep default local location from timezone package
    }

    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (response) {
        debugPrint('cardio_notification_opened');
        CardioNotificationRoutePayload.pendingPayload = response.payload;
      },
    );
    debugPrint('cardio_notification_initialized');
    return _requestPermission();
  }

  Future<bool> _requestPermission() async {
    final status = await Permission.notification.request();
    if (status.isGranted) {
      debugPrint('cardio_notification_permission_granted');
      return true;
    }
    debugPrint('cardio_notification_permission_denied');
    return false;
  }

  Future<void> scheduleDaily(CardioSettings settings) async {
    if (!settings.remindersEnabled) {
      await _plugin.cancelAll();
      return;
    }
    await _plugin.cancelAll();
    await _plugin.zonedSchedule(
      1001,
      'Monitoreo cardiovascular',
      'Registro cardiovascular: mide tu presión y pulso después de 5 minutos de reposo.',
      _next(settings.morningHour, settings.morningMinute),
      const NotificationDetails(android: AndroidNotificationDetails('cardio', 'Cardio')),
      payload: 'open_cardio_entry',
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
    debugPrint('cardio_notification_scheduled_morning');
    await _plugin.zonedSchedule(
      1002,
      'Monitoreo cardiovascular',
      'Completa tu monitoreo cardiovascular. Registra presión arterial y pulso.',
      _next(settings.eveningHour, settings.eveningMinute),
      const NotificationDetails(android: AndroidNotificationDetails('cardio', 'Cardio')),
      payload: 'open_cardio_entry',
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
    debugPrint('cardio_notification_scheduled_evening');
  }

  tz.TZDateTime _next(int h, int m) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
    if (!d.isAfter(now)) d = d.add(const Duration(days: 1));
    return d;
  }
}

class CardioNotificationRoutePayload {
  static String? pendingPayload;
}
