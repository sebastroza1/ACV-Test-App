import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/face_test/presentation/pages/face_test_page.dart';
import '../../features/cardiovascular/presentation/pages/cardiovascular_pages.dart';
import '../../features/user_profile/presentation/pages/profile_form_page.dart';
import '../../features/user_profile/domain/entities/user_profile.dart';
import '../../features/user_profile/domain/repositories/user_profile_repository.dart';
import '../di/injection_container.dart';
import '../i18n/app_localizations.dart';
import '../locale/locale_cubit.dart';
import '../utils/permission_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const String routeName = '/';

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PermissionService _permissionService = PermissionService();
  bool _consented = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureProfileExists());
  }

  Future<void> _ensureProfileExists() async {
    final UserProfile? profile = await getIt<UserProfileRepository>().getProfile();
    if ((profile == null || !profile.isComplete) && mounted) {
      Navigator.of(context).pushReplacementNamed(
        ProfileFormPage.routeName,
        arguments: const ProfileFormPageArgs(isMandatory: true),
      );
    }
  }

  Future<void> _showLanguageSelector(BuildContext context) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final LocaleCubit localeCubit = context.read<LocaleCubit>();
    final String currentTag = localeCubit.localeTag;
    await showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(title: Text(l10n.t('language_selector_title'))),
              RadioListTile<String>(
                value: LocaleCubit.spanishTag,
                groupValue: currentTag,
                title: Text(l10n.t('language_spanish')),
                onChanged: (String? value) async {
                  if (value != null) {
                    await localeCubit.setLocaleTag(value);
                  }
                  if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                },
              ),
              RadioListTile<String>(
                value: LocaleCubit.englishTag,
                groupValue: currentTag,
                title: Text(l10n.t('language_english')),
                onChanged: (String? value) async {
                  if (value != null) {
                    await localeCubit.setLocaleTag(value);
                  }
                  if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('home_title')),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.translate_rounded),
            tooltip: l10n.t('language_selector_title'),
            onPressed: () => _showLanguageSelector(context),
          ),
          IconButton(
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: l10n.t('profile_title'),
            onPressed: () {
              Navigator.of(context).pushNamed(
                ProfileFormPage.routeName,
                arguments: const ProfileFormPageArgs(isMandatory: false),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.t('home_disclaimer')),
            const SizedBox(height: 24),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _consented,
              title: Text(l10n.t('home_consent')),
              onChanged: (bool? value) =>
                  setState(() => _consented = value ?? false),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.account_circle_outlined),
              title: const Text('Editar perfil de usuario'),
              onTap: () => Navigator.of(context).pushNamed(
                ProfileFormPage.routeName,
                arguments: const ProfileFormPageArgs(isMandatory: false),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history),
              title: const Text('Ver historial de presión'),
              onTap: () => Navigator.of(context).pushNamed(CardiovascularHistoryPage.routeName),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.monitor_heart_outlined),
              title: const Text('Registrar presión arterial'),
              onTap: () => Navigator.of(context).pushNamed(BloodPressureEntryPage.routeName),
            ),
            const SizedBox(height: 16),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                Chip(avatar: Icon(Icons.face_outlined), label: Text('Face')),
                Chip(avatar: Icon(Icons.front_hand_outlined), label: Text('Arm')),
                Chip(avatar: Icon(Icons.record_voice_over_outlined), label: Text('Speech')),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _consented
                  ? () async {
                      await _permissionService.requestFastPermissions();
                      if (!context.mounted) {
                        return;
                      }
                      Navigator.of(context).pushNamed(FaceTestPage.routeName);
                    }
                  : null,
              child: Text(l10n.t('home_start')),
            ),
          ],
        ),
      ),
    );
  }
}
