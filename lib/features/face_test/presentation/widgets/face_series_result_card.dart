import 'package:flutter/material.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../domain/entities/face_test_entities.dart';

class FaceSeriesResultCard extends StatelessWidget {
  const FaceSeriesResultCard({required this.series, super.key});

  final FaceSeriesAnalysis series;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('${l10n.t('face_series_label')}: ${_gestureLabel(l10n, series.gestureType)}'),
            Text('${l10n.t('face_average_percentage')}: ${(series.averageDroopScore * 100).toStringAsFixed(1)}%'),
            Text(series.facialDroopDetected ? l10n.t('face_detected') : l10n.t('face_not_detected')),
          ],
        ),
      ),
    );
  }

  String _gestureLabel(AppLocalizations l10n, FaceGestureType gestureType) {
    switch (gestureType) {
      case FaceGestureType.neutral:
        return l10n.t('face_gesture_neutral');
      case FaceGestureType.smile:
        return l10n.t('face_gesture_smile');
      case FaceGestureType.angry:
        return l10n.t('face_gesture_angry');
    }
  }
}
