import 'package:flutter/material.dart';

import '../../features/cardiovascular/domain/repositories/cardio_repository.dart';
import '../../features/cardiovascular/data/services/cardio_notification_service.dart';
import '../../features/cardiovascular/presentation/pages/cardiovascular_pages.dart';
import '../../features/user_profile/domain/entities/user_profile.dart';
import '../../features/user_profile/domain/repositories/user_profile_repository.dart';
import '../../features/user_profile/presentation/pages/profile_form_page.dart';
import '../di/injection_container.dart';
import 'home_screen.dart';

class LaunchGatePage extends StatefulWidget {
  const LaunchGatePage({super.key});

  static const String routeName = '/launch-gate';

  @override
  State<LaunchGatePage> createState() => _LaunchGatePageState();
}

class _LaunchGatePageState extends State<LaunchGatePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveNavigation());
  }

  Future<void> _resolveNavigation() async {
    final UserProfile? profile = await getIt<UserProfileRepository>().getProfile();
    if (!mounted) return;

    if (profile == null || !profile.isComplete) {
      Navigator.of(context).pushReplacementNamed(
        ProfileFormPage.routeName,
        arguments: const ProfileFormPageArgs(isMandatory: true),
      );
      return;
    }

    final String? notificationRoute =
        getIt<CardioNotificationService>().takePendingLaunchRoute();
    if (notificationRoute != null) {
      Navigator.of(context).pushReplacementNamed(notificationRoute);
      return;
    }

    final DateTime now = DateTime.now();
    final bool hasPressureToday = getIt<CardioRepository>().loadHistory().any(
      (measurement) =>
          measurement.createdAt.year == now.year &&
          measurement.createdAt.month == now.month &&
          measurement.createdAt.day == now.day,
    );
    Navigator.of(context).pushReplacementNamed(
      hasPressureToday ? HomeScreen.routeName : BloodPressureEntryPage.routeName,
      arguments: hasPressureToday ? null : const BloodPressureEntryPageArgs(isDailyRequired: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
