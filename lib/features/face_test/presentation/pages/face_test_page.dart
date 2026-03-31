import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../arm_test/presentation/pages/arm_test_page.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';
import '../../../speech_test/presentation/pages/speech_test_page.dart';
import '../../domain/entities/face_assessment.dart';
import '../bloc/face_test_bloc.dart';

class ArmRoutePayload {
  const ArmRoutePayload({required this.speechAssessment, required this.faceAssessment});

  final SpeechAssessment speechAssessment;
  final FaceAssessment faceAssessment;
}

class FaceTestPage extends StatefulWidget {
  const FaceTestPage({super.key});

  static const String routeName = '/face';

  @override
  State<FaceTestPage> createState() => _FaceTestPageState();
}

class _FaceTestPageState extends State<FaceTestPage> {
  @override
  void initState() {
    super.initState();
    context.read<FaceTestBloc>().add(const InitializeFaceTest());
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('face_title'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: BlocConsumer<FaceTestBloc, FaceTestState>(
          listener: (BuildContext context, FaceTestState state) {
            if (state.lastError != null && state.lastError!.isNotEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(state.lastError!)),
              );
            }
          },
          builder: (BuildContext context, FaceTestState state) {
            if (state is FaceLoading || state is FaceInitial) {
              return const Center(child: CircularProgressIndicator());
            }

            if (state is FaceError) {
              return Center(child: Text(state.message));
            }

            final CameraController? cameraController = state.cameraController;
            final FaceSeriesAnalysis? latest = state.latestSeries;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  flex: 4,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      if (cameraController != null && cameraController.value.isInitialized)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: _CameraPreviewCrop(controller: cameraController),
                        )
                      else
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.black12,
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      _FaceGuideOverlay(withinGuide: state.detectionStatus.withinGuide),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  state.detectionStatus.withinGuide
                      ? '${l10n.t('face_in_guide')} · ${state.detectionStatus.hint}'
                      : '${l10n.t('face_out_guide')} · ${state.detectionStatus.hint}',
                  textAlign: TextAlign.center,
                ),
                if (state is FaceWaitingForFace)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      l10n.t('face_detect_first'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    FilledButton(
                      onPressed: () => context.read<FaceTestBloc>().add(const CaptureNeutralSeriesRequested()),
                      child: Text(l10n.t('face_capture_neutral')),
                    ),
                    FilledButton(
                      onPressed: () => context.read<FaceTestBloc>().add(const CaptureSmileSeriesRequested()),
                      child: Text(l10n.t('face_capture_smile')),
                    ),
                    FilledButton(
                      onPressed: () => context.read<FaceTestBloc>().add(const CaptureAngrySeriesRequested()),
                      child: Text(l10n.t('face_capture_angry')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (state is FaceCapturingSeries)
                  Column(
                    children: <Widget>[
                      Text(
                        'Capturando ráfaga y analizando... (${state.gestureType.name})',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tomadas: ${state.captureProgress.captured}/${state.total} • '
                        'Analizadas: ${state.captureProgress.analyzed}/${state.total}',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: state.total == 0 ? 0 : (state.captureProgress.analyzed / state.total).clamp(0, 1),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Válidas: ${state.validImagesCount} • Fallidas: ${state.failedImagesCount} • '
                        'Etapa: ${state.captureProgress.message}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                if (latest != null) ...<Widget>[
                  Text('${l10n.t('face_average_percentage')}: ${_seriesAverageLabel(l10n, latest)}'),
                  Text(_severityLabel(latest.severity), style: Theme.of(context).textTheme.titleMedium),
                  if (state.lastTechnicalMessage != null)
                    Text(
                      'Debug: ${state.lastTechnicalMessage}',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                ],
                Expanded(
                  flex: 3,
                  child: ListView(
                    children: <Widget>[
                      if (state.completedSeries.isNotEmpty)
                        ...state.completedSeries.entries.map(
                          (MapEntry<FaceGestureType, FaceSeriesAnalysis> entry) =>
                              _SeriesResultCard(l10n: l10n, series: entry.value),
                        ),
                      if (latest != null) ...<Widget>[
                        _LatestSeriesSummary(l10n: l10n, series: latest),
                        ...latest.individualResults.map((FaceImageAnalysis item) => _buildShotTile(item)),
                      ],
                      if (state.finalResult != null)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(l10n.t('face_global_result'), style: Theme.of(context).textTheme.titleMedium),
                                const SizedBox(height: 8),
                                Text('Neutral: ${_seriesAverageLabel(l10n, state.finalResult!.neutralSeriesResult)}'),
                                Text('Feliz: ${_seriesAverageLabel(l10n, state.finalResult!.smileSeriesResult)}'),
                                Text('Enojado: ${_seriesAverageLabel(l10n, state.finalResult!.angrySeriesResult)}'),
                                Text('${l10n.t('face_average_percentage')}: ${_globalAverageLabel(l10n, state.finalResult!)}'),
                                Text('Gesto más comprometido: ${_gestureLabel(l10n, state.finalResult!.mostCompromisedGesture)}'),
                                Text('Interpretación final: ${state.finalResult!.summaryMessage}'),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (state.finalResult != null)
                  FilledButton.tonal(
                    onPressed: () {
                      final FaceTestResult finalResult = state.finalResult!;
                      Navigator.of(context).pushNamed(
                        SpeechTestPage.routeName,
                        arguments: SpeechRoutePayload(
                          faceAssessment: FaceAssessment(
                            predictedLabel: finalResult.finalFaceLabel.name,
                            confidence: finalResult.globalAverageConfidence,
                            score: finalResult.globalAverageScore * 100,
                            controlledFailure:
                                finalResult.finalFaceLabel == FacePredictionLabel.inconclusive,
                            result: finalResult,
                          ),
                        ),
                      );
                    },
                    child: Text(l10n.t('module_continue')),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Widget _buildShotTile(FaceImageAnalysis item) {
  final String status = item.predictedLabel == FacePredictionLabel.palsy ? 'caída facial' : 'sin caída facial';
  return ListTile(
    dense: true,
    title: Text('Toma ${item.imageIndex}: ${(item.droopScore * 100).toStringAsFixed(1)}% caída facial'),
    subtitle: Text(
      'Estado: $status • confianza ${(item.confidence * 100).toStringAsFixed(1)}% • '
      'focus ${item.focusScore.toStringAsFixed(2)} • lm ${item.landmarkCount} • thr ${item.thresholdUsed.toStringAsFixed(2)}'
      '${item.errorMessage != null ? ' • error: ${item.errorMessage}' : ''}',
    ),
  );
}

String _gestureLabel(AppLocalizations l10n, FaceGestureType type) {
  return switch (type) {
    FaceGestureType.neutral => l10n.t('face_capture_neutral'),
    FaceGestureType.smile => l10n.t('face_capture_smile'),
    FaceGestureType.angry => l10n.t('face_capture_angry'),
  };
}

String _seriesAverageLabel(AppLocalizations l10n, FaceSeriesAnalysis series) {
  if (series.validAnalyses == 0) {
    return l10n.t('face_no_valid_data_short');
  }
  return '${(series.averageDroopScore * 100).toStringAsFixed(1)}%';
}

String _globalAverageLabel(AppLocalizations l10n, FaceTestResult result) {
  if (result.finalFaceLabel == FacePredictionLabel.inconclusive) {
    return l10n.t('face_no_valid_data_short');
  }
  return '${(result.globalAverageScore * 100).toStringAsFixed(1)}%';
}

String _severityLabel(FaceRiskSeverity severity) {
  return switch (severity) {
    FaceRiskSeverity.none => 'sin indicios relevantes',
    FaceRiskSeverity.mild => 'sospecha leve',
    FaceRiskSeverity.moderate => 'sospecha moderada',
    FaceRiskSeverity.high => 'sospecha alta',
  };
}

class _LatestSeriesSummary extends StatelessWidget {
  const _LatestSeriesSummary({required this.l10n, required this.series});

  final AppLocalizations l10n;
  final FaceSeriesAnalysis series;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text('${_gestureLabel(l10n, series.gestureType)} • ${series.validAnalyses}/${series.totalImages}'),
        subtitle: Text(
          'Condición de captura • ${l10n.t('face_average_percentage')}: ${(series.averageDroopScore * 100).toStringAsFixed(1)}% | '
          '${l10n.t('face_confidence')}: ${(series.averageConfidence * 100).toStringAsFixed(1)}%',
        ),
      ),
    );
  }
}

class _SeriesResultCard extends StatelessWidget {
  const _SeriesResultCard({required this.l10n, required this.series});

  final AppLocalizations l10n;
  final FaceSeriesAnalysis series;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ExpansionTile(
          title: Text('Condición: ${_gestureLabel(l10n, series.gestureType)}'),
          subtitle: Text(
            '${l10n.t('face_average_percentage')}: ${_seriesAverageLabel(l10n, series)} • ${_severityLabel(series.severity)}',
          ),
          children: series.individualResults.map(_buildShotTile).toList(growable: false),
        ),
      ),
    );
  }
}

class _CameraPreviewCrop extends StatelessWidget {
  const _CameraPreviewCrop({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final Size preview = controller.value.previewSize ?? const Size(1, 1);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double height = constraints.maxHeight;
        final double previewRatio = preview.height / preview.width;
        final double widgetRatio = width / height;

        double scale;
        if (previewRatio > widgetRatio) {
          scale = previewRatio / widgetRatio;
        } else {
          scale = widgetRatio / previewRatio;
        }

        return Transform.scale(
          scale: scale,
          child: Center(child: CameraPreview(controller)),
        );
      },
    );
  }
}

class _FaceGuideOverlay extends StatelessWidget {
  const _FaceGuideOverlay({required this.withinGuide});

  final bool withinGuide;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _FaceGuidePainter(withinGuide: withinGuide),
      ),
    );
  }
}

class _FaceGuidePainter extends CustomPainter {
  _FaceGuidePainter({required this.withinGuide});

  final bool withinGuide;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect full = Offset.zero & size;
    final Rect ovalRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width * 0.55,
      height: size.height * 0.7,
    );

    final Path overlay = Path()
      ..addRect(full)
      ..addOval(ovalRect)
      ..fillType = PathFillType.evenOdd;

    final Paint dim = Paint()..color = Colors.black.withValues(alpha: 0.35);
    canvas.drawPath(overlay, dim);

    final Paint border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = withinGuide ? Colors.greenAccent : Colors.orangeAccent;
    canvas.drawOval(ovalRect, border);
  }

  @override
  bool shouldRepaint(covariant _FaceGuidePainter oldDelegate) => oldDelegate.withinGuide != withinGuide;
}
