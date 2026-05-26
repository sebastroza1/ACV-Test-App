import 'package:flutter/material.dart';

import '../../features/cardiovascular/domain/entities/cardio_models.dart';
import '../../features/cardiovascular/domain/repositories/cardio_repository.dart';
import '../../features/cardiovascular/domain/services/cardio_rules_service.dart';
import '../../features/cardiovascular/data/services/cardio_notification_service.dart';
import '../../features/cardiovascular/presentation/pages/blood_pressure_entry_page.dart';
import '../../features/cardiovascular/presentation/pages/cardio_prompt_page.dart';
import '../../features/user_profile/presentation/cubit/user_profile_cubit.dart';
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
    final bool hasProfile = await getIt<UserProfileCubit>().hasProfile();
    if (!mounted) return;

    if (!hasProfile) {
      Navigator.of(context).pushReplacementNamed(
        ProfileFormPage.routeName,
        arguments: const ProfileFormPageArgs(isMandatory: true),
      );
      return;
    }

    final CardioRulesService rules = getIt<CardioRulesService>();
    final period = rules.currentPeriod(DateTime.now());
    if (period != null) {
      final String dateKey = rules.dateKey(DateTime.now());
      final CardioRepository repo = getIt<CardioRepository>();
      final existing = await repo.getMeasurementForPeriod(dateKey, period);
      if (existing == null && mounted) {
        final bool? saved = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(builder: (_) => CardioPromptPage(period: period)),
        );
        if (saved == false) {
          await repo.saveSkippedPeriod(dateKey, period);
        }
      }
    }

    if (mounted && CardioNotificationRoutePayload.pendingPayload == 'open_cardio_entry') {
      CardioNotificationRoutePayload.pendingPayload = null;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const BloodPressureEntryPage(period: CardioMeasurementPeriod.manual)),
      );
      return;
    }

    if (mounted) {
      Navigator.of(context).pushReplacementNamed(HomeScreen.routeName);
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
