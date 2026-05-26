import 'package:flutter/material.dart';

import 'app.dart';
import 'core/di/injection_container.dart';
import 'features/cardiovascular/data/services/cardio_notification_service.dart';
import 'features/cardiovascular/domain/entities/cardio_models.dart';
import 'features/cardiovascular/domain/repositories/cardio_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();
  final notif = getIt<CardioNotificationService>();
  final granted = await notif.initialize();
  final settings = await getIt<CardioRepository>().loadSettings();
  final merged = settings.permissionDenied == (!granted) ? settings : CardioSettings(remindersEnabled: settings.remindersEnabled, morningHour: settings.morningHour, morningMinute: settings.morningMinute, eveningHour: settings.eveningHour, eveningMinute: settings.eveningMinute, permissionDenied: !granted);
  await getIt<CardioRepository>().saveSettings(merged);
  await notif.scheduleDaily(merged);
  runApp(const AcvTestApp());
}
