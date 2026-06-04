import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/cardiovascular/presentation/pages/cardiovascular_pages.dart';
import '../../features/face_test/presentation/pages/face_test_page.dart';
import '../../features/user_profile/domain/entities/user_profile.dart';
import '../../features/user_profile/domain/repositories/user_profile_repository.dart';
import '../../features/user_profile/presentation/pages/profile_form_page.dart';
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

  Future<void> _startFastFlow() async {
    await _permissionService.requestFastPermissions();
    if (!mounted) return;
    Navigator.of(context).pushNamed(FaceTestPage.routeName);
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
              title: Text(l10n.t('home_edit_profile')),
              onTap: () => Navigator.of(context).pushNamed(
                ProfileFormPage.routeName,
                arguments: const ProfileFormPageArgs(isMandatory: false),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history),
              title: Text(l10n.t('home_view_pressure_history')),
              onTap: () => Navigator.of(context).pushNamed(CardiovascularHistoryPage.routeName),
            ),
            const SizedBox(height: 16),
            Text(l10n.t('home_fast_modules'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _FastModuleTile(
              icon: Icons.face_outlined,
              title: l10n.t('home_face_module'),
              enabled: _consented,
              onTap: _startFastFlow,
            ),
            _FastModuleTile(
              icon: Icons.front_hand_outlined,
              title: l10n.t('home_arm_module'),
              enabled: _consented,
              onTap: _startFastFlow,
            ),
            _FastModuleTile(
              icon: Icons.record_voice_over_outlined,
              title: l10n.t('home_speech_module'),
              enabled: _consented,
              onTap: _startFastFlow,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _consented ? _startFastFlow : null,
              child: Text(l10n.t('home_start')),
            ),
          ],
        ),
      ),
    );
  }
}

class _FastModuleTile extends StatelessWidget {
  const _FastModuleTile({
    required this.icon,
    required this.title,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(AppLocalizations.of(context).t('home_module_part_of_fast')),
      onTap: enabled ? onTap : null,
    );
  }
}
