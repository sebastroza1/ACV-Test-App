import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/navigation/app_navigator.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../presentation/pages/cardiovascular_pages.dart';

class CardioNotificationService {
  CardioNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    Locale Function()? localeProvider,
  })  : _localeProvider = localeProvider,
        _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int _missingEntryNotificationId = 4101;
  static const int _snoozedEntryNotificationId = 4102;
  static const int _cardioAlertNotificationId = 4201;
  static const int _fastHighNotificationId = 4301;
  static const int _fastCompletedNotificationId = 4302;

  static const String _remindersChannelId = 'cardio_reminders';
  static const String _alertsChannelId = 'health_alerts';
  static const String _resultsChannelId = 'fast_results';

  static const String _payloadCardioEntry = 'notification:cardio_entry';
  static const String _payloadCardioAlert = 'notification:cardio_alert';
  static const String _payloadFastHigh = 'notification:fast_high';
  static const String _payloadFastCompleted = 'notification:fast_completed';

  final Locale Function()? _localeProvider;
  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  String? _pendingLaunchPayload;
  String? _pendingMessageKey;

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    const AndroidInitializationSettings android =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings darwin = DarwinInitializationSettings();
    const InitializationSettings settings = InitializationSettings(android: android, iOS: darwin);
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        _openPayload(response.payload);
      },
    );
    await _createAndroidChannels();
    final NotificationAppLaunchDetails? launchDetails =
        await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      _pendingLaunchPayload = launchDetails?.notificationResponse?.payload;
      _setPendingMessage(_pendingLaunchPayload);
    }
    _initialized = true;
  }

  Future<void> _createAndroidChannels() async {
    final AndroidFlutterLocalNotificationsPlugin? android =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    await android.createNotificationChannel(
      AndroidNotificationChannel(
        _remindersChannelId,
        _t('cardio_notification_channel'),
        description: _t('cardio_notification_channel_description'),
        importance: Importance.defaultImportance,
      ),
    );
    await android.createNotificationChannel(
      AndroidNotificationChannel(
        _alertsChannelId,
        _t('notification_health_alert_channel'),
        description: _t('notification_health_alert_channel_description'),
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    );
    await android.createNotificationChannel(
      AndroidNotificationChannel(
        _resultsChannelId,
        _t('notification_fast_results_channel'),
        description: _t('notification_fast_results_channel_description'),
        importance: Importance.defaultImportance,
      ),
    );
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
    if (!granted) log('health_notification_permission_denied');
    return granted;
  }

  Future<int> scheduleHourlyMissingEntryReminder() async {
    if (!await requestPermissions()) return 0;
    await _plugin.periodicallyShow(
      _missingEntryNotificationId,
      _t('cardio_notification_title'),
      _t('cardio_notification_hourly_body'),
      RepeatInterval.hourly,
      _reminderDetails(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: _payloadCardioEntry,
    );
    log('cardio_notification_scheduled');
    return 1;
  }

  Future<int> scheduleNormalMode() => scheduleHourlyMissingEntryReminder();
  Future<int> scheduleFollowUpMode() => scheduleHourlyMissingEntryReminder();
  Future<int> scheduleIntensive7DayMode() => scheduleHourlyMissingEntryReminder();

  Future<void> cancelAll() => cancelCardioReminders();

  Future<void> cancelCardioReminders() async {
    await initialize();
    await _plugin.cancel(_missingEntryNotificationId);
    await _plugin.cancel(_snoozedEntryNotificationId);
    log('cardio_notification_cancelled');
  }

  Future<void> snooze15Minutes() async {
    if (!await requestPermissions()) return;
    await _plugin.zonedSchedule(
      _snoozedEntryNotificationId,
      _t('cardio_notification_title'),
      _t('cardio_notification_body'),
      tz.TZDateTime.from(DateTime.now().add(const Duration(minutes: 15)), tz.local),
      _reminderDetails(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      payload: _payloadCardioEntry,
    );
    log('cardio_notification_scheduled');
  }

  Future<bool> showCardiovascularAnomaly() => _showNow(
        id: _cardioAlertNotificationId,
        titleKey: 'notification_health_alert_title',
        bodyKey: 'notification_health_alert_body',
        details: _alertDetails(),
        payload: _payloadCardioAlert,
      );

  Future<bool> showFastHighResult() => _showNow(
        id: _fastHighNotificationId,
        titleKey: 'notification_fast_high_title',
        bodyKey: 'notification_fast_high_body',
        details: _alertDetails(),
        payload: _payloadFastHigh,
      );

  Future<bool> showFastCompleted() => _showNow(
        id: _fastCompletedNotificationId,
        titleKey: 'notification_fast_completed_title',
        bodyKey: 'notification_fast_completed_body',
        details: _resultDetails(),
        payload: _payloadFastCompleted,
      );

  Future<bool> _showNow({
    required int id,
    required String titleKey,
    required String bodyKey,
    required NotificationDetails details,
    required String payload,
  }) async {
    if (!await requestPermissions()) return false;
    await _plugin.show(id, _t(titleKey), _t(bodyKey), details, payload: payload);
    log('health_notification_shown payload=$payload');
    return true;
  }

  NotificationDetails _reminderDetails() => NotificationDetails(
        android: AndroidNotificationDetails(
          _remindersChannelId,
          _t('cardio_notification_channel'),
          channelDescription: _t('cardio_notification_channel_description'),
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: const DarwinNotificationDetails(),
      );

  NotificationDetails _alertDetails() => NotificationDetails(
        android: AndroidNotificationDetails(
          _alertsChannelId,
          _t('notification_health_alert_channel'),
          channelDescription: _t('notification_health_alert_channel_description'),
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          visibility: NotificationVisibility.public,
        ),
        iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
      );

  NotificationDetails _resultDetails() => NotificationDetails(
        android: AndroidNotificationDetails(
          _resultsChannelId,
          _t('notification_fast_results_channel'),
          channelDescription: _t('notification_fast_results_channel_description'),
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          visibility: NotificationVisibility.public,
        ),
        iOS: const DarwinNotificationDetails(),
      );

  String? takePendingLaunchRoute() {
    final String? payload = _pendingLaunchPayload;
    _pendingLaunchPayload = null;
    return _routeForPayload(payload);
  }

  String? takePendingMessageKey() {
    final String? key = _pendingMessageKey;
    _pendingMessageKey = null;
    return key;
  }

  void _openPayload(String? payload) {
    final String? route = _routeForPayload(payload);
    if (route == null) return;
    _setPendingMessage(payload);
    final NavigatorState? navigator = appNavigatorKey.currentState;
    if (navigator == null) return;
    if (route == HomeScreen.routeName) {
      navigator.pushNamedAndRemoveUntil(
        HomeScreen.routeName,
        (Route<dynamic> _) => false,
      );
      return;
    }
    navigator.pushNamed(route);
  }

  String? _routeForPayload(String? payload) => switch (payload) {
        _payloadCardioEntry => BloodPressureEntryPage.routeName,
        _payloadCardioAlert || _payloadFastHigh || _payloadFastCompleted => HomeScreen.routeName,
        _ => null,
      };

  void _setPendingMessage(String? payload) {
    _pendingMessageKey = switch (payload) {
      _payloadCardioAlert => 'notification_health_alert_body',
      _payloadFastHigh => 'notification_fast_high_body',
      _payloadFastCompleted => 'notification_fast_completed_body',
      _ => null,
    };
  }

  String _t(String key) => AppLocalizations.translate(
        _localeProvider?.call() ?? const Locale('es', 'CL'),
        key,
      );
}
