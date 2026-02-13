import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/router/app_router.dart';
import 'profile_onboarding_page.dart';
import '../bloc/profile_clinical_bloc.dart';

/// Home: enruta onboarding o dashboard principal según perfil existente.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<ProfileClinicalBloc, ProfileClinicalState>(
      builder: (context, state) {
        if (!state.hasValidProfile) {
          return const ProfileOnboardingPage();
        }

        return Scaffold(
          appBar: AppBar(title: Text(l10n.t('app_title'))),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton(
                  onPressed: () => Navigator.pushNamed(context, AppRouter.speech),
                  child: Text(l10n.t('start_fast_test')),
                ),
                const SizedBox(height: 12),
                Text(l10n.t('bp_status_ok')),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProfileOnboardingPage()),
                  ),
                  child: Text(l10n.t('edit_profile')),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => Navigator.pushNamed(context, AppRouter.settings),
                  child: Text(l10n.t('settings')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
