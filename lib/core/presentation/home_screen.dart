import 'package:flutter/material.dart';

import '../../features/face_test/presentation/pages/face_test_page.dart';
import '../../features/user_profile/presentation/pages/profile_form_page.dart';
import '../../features/user_profile/presentation/cubit/user_profile_cubit.dart';
import '../di/injection_container.dart';
import '../i18n/app_localizations.dart';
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
    final bool hasProfile = await getIt<UserProfileCubit>().hasProfile();
    if (!hasProfile && mounted) {
      Navigator.of(context).pushReplacementNamed(
        ProfileFormPage.routeName,
        arguments: const ProfileFormPageArgs(isMandatory: true),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('home_title')),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () {
              Navigator.of(context).pushNamed(
                ProfileFormPage.routeName,
                arguments: const ProfileFormPageArgs(isMandatory: false),
              );
            },
          ),
        ],
      ),
      body: Padding(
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
              onChanged: (bool? value) => setState(() => _consented = value ?? false),
            ),
            const Spacer(),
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
