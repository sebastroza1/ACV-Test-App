import 'package:flutter/material.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/router/app_router.dart';

class ArmTestPage extends StatelessWidget {
  const ArmTestPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('arm_page_title'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Lectura inercial mock con sensors_plus / wearable bridge.'),
            const SizedBox(height: 8),
            const Text('Simetría: 0.81, Delay: 350 ms, Estabilidad: 0.74'),
            const Spacer(),
            ElevatedButton(
              onPressed: () => Navigator.pushNamed(context, AppRouter.result),
              child: Text(l10n.t('next')),
            ),
          ],
        ),
      ),
    );
  }
}
