import 'package:flutter/material.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/router/app_router.dart';

class FaceTestPage extends StatelessWidget {
  const FaceTestPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('face_page_title'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Vista cámara con guía overlay (mock).'),
            const SizedBox(height: 8),
            const Text('Asimetría simulada: 0.22'),
            const Spacer(),
            ElevatedButton(
              onPressed: () => Navigator.pushNamed(context, AppRouter.arm),
              child: Text(l10n.t('next')),
            ),
          ],
        ),
      ),
    );
  }
}
