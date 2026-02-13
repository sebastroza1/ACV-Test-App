import 'package:flutter/material.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/i18n/app_localizations.dart';
import '../../../arm_test/domain/entities/arm_test_result.dart';
import '../../../face_test/domain/entities/face_test_result.dart';
import '../../../speech_test/domain/entities/speech_test_result.dart';
import '../../domain/usecases/score_engine.dart';

class ResultTestPage extends StatelessWidget {
  const ResultTestPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final engine = ScoreEngine(sl<AppConfig>());
    // Datos mock para demostrar resumen final del flujo secuencial.
    final result = engine.compute(
      speech: const SpeechTestResult(wordsPerMinute: 92, pausesAboveThreshold: 2, errorRate: 0.18, score: 68),
      face: const FaceTestResult(asymmetry: 0.22, score: 61),
      arm: const ArmTestResult(symmetry: 0.81, delayMs: 350, stability: 0.74, score: 58),
      profile: null,
      isLastBloodPressureHigh: false,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('result_page_title'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Score global: ${result.totalScore.toStringAsFixed(1)}'),
            Text('Categoría: ${result.category}'),
            Text('Advertencias: ${result.warnings.isEmpty ? '-' : result.warnings.join(', ')}'),
            const Spacer(),
            ElevatedButton(onPressed: () => Navigator.popUntil(context, (r) => r.isFirst), child: Text(l10n.t('retry'))),
            ElevatedButton(onPressed: () {}, child: Text(l10n.t('recommendations'))),
          ],
        ),
      ),
    );
  }
}
