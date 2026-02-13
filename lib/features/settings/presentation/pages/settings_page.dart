import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../profile_clinical/presentation/bloc/profile_clinical_bloc.dart';
import '../bloc/settings_bloc.dart';

/// Página de ajustes con cambio de idioma y reset de perfil.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('settings'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.t('language')),
            Row(
              children: [
                ElevatedButton(
                  onPressed: () => context.read<SettingsBloc>().add(const LanguageChanged('es')),
                  child: const Text('ES'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => context.read<SettingsBloc>().add(const LanguageChanged('en')),
                  child: const Text('EN'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => context.read<ProfileClinicalBloc>().add(const LoadProfileRequested()),
              child: Text(l10n.t('reset_profile')),
            ),
          ],
        ),
      ),
    );
  }
}
