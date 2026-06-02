import 'dart:developer';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/navigation/app_navigator.dart';

import '../../presentation/pages/cardiovascular_pages.dart';

class CardioNotificationService {
  CardioNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int _missingEntryNotificationId = 4101;
  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    const AndroidInitializationSettings android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings darwin = DarwinInitializationSettings();
    const InitializationSettings settings = InitializationSettings(android: android, iOS: darwin);
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (_) => openEntryFromNotification(),
    );
    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    await initialize();
    final AndroidFlutterLocalNotificationsPlugin? android =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final bool androidGranted = await android?.requestNotificationsPermission() ?? true;

    final IOSFlutterLocalNotificationsPlugin? ios =
        _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final bool iosGranted =
        await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? true;

    final bool granted = androidGranted && iosGranted;
    if (!granted) log('cardio_notification_permission_denied');
    return granted;
  }

  Future<int> scheduleHourlyMissingEntryReminder() async {
    await initialize();
    final bool granted = await requestPermissions();
    if (!granted) return 0;

    await _plugin.periodicallyShow(
      _missingEntryNotificationId,
      'Registro cardiovascular pendiente',
      'Registra tu presión arterial y frecuencia cardiaca. Te recordaremos cada 1 hora hasta que lo completes.',
      RepeatInterval.hourly,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'cardio_missing_entry_hourly',
          'Recordatorios cardiovasculares',
          channelDescription: 'Recordatorios horarios para registrar presión arterial y frecuencia cardiaca.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: BloodPressureEntryPage.routeName,
    );
    log('cardio_notification_scheduled');
    return 1;
  }

  Future<int> scheduleNormalMode() => scheduleHourlyMissingEntryReminder();
  Future<int> scheduleFollowUpMode() => scheduleHourlyMissingEntryReminder();
  Future<int> scheduleIntensive7DayMode() => scheduleHourlyMissingEntryReminder();

  Future<void> cancelAll() async {
    await initialize();
    await _plugin.cancelAll();
    log('cardio_notification_cancelled');
  }

  Future<void> snooze15Minutes() async {
    await initialize();
    final bool granted = await requestPermissions();
    if (!granted) return;
    await _plugin.zonedSchedule(
      _missingEntryNotificationId + 1,
      'Registro cardiovascular pendiente',
      'Registra tu presión arterial y frecuencia cardiaca.',
      tz.TZDateTime.from(DateTime.now().add(const Duration(minutes: 15)), tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'cardio_snooze',
          'Recordatorios cardiovasculares pospuestos',
          channelDescription: 'Recordatorios pospuestos para el monitoreo cardiovascular.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      payload: BloodPressureEntryPage.routeName,
    );
    log('cardio_notification_scheduled');
  }

  void openEntryFromNotification() {
    log('cardio_notification_opened');
    appNavigatorKey.currentState?.pushNamed(BloodPressureEntryPage.routeName);
  }
}
