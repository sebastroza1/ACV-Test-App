import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../features/face_test/presentation/pages/face_desktop_validator_page.dart';
import '../../features/face_test/presentation/pages/face_test_page.dart';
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
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('home_title'))),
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
            if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.windows || defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.linux))
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pushNamed(FaceDesktopValidatorPage.routeName);
                  },
                  child: const Text('Abrir validador Face Desktop'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
