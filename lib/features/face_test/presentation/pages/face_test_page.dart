import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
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
  String _lastToastKey = '';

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
      body: BlocListener<FaceTestBloc, FaceTestState>(
        listenWhen: (FaceTestState previous, FaceTestState current) {
          if (current is FaceError) {
            return true;
          }
          return current.captureProgress.message != previous.captureProgress.message;
        },
        listener: (BuildContext context, FaceTestState state) {
          if (!mounted) {
            return;
          }
          if (state is FaceError) {
            debugPrint('[FACE_ERROR][FACE_UI] visible_error=${state.message}');
            _showFeedback(context, state.message, isError: true);
            return;
          }

          final String message = _progressMessage(context, state.captureProgress.message);
          if (message.isEmpty || message == _lastToastKey) {
            return;
          }
          _lastToastKey = message;
          _showFeedback(context, message);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: BlocBuilder<FaceTestBloc, FaceTestState>(
            builder: (BuildContext context, FaceTestState state) {
              if (state is FaceLoading || state is FaceInitial) {
                return const Center(child: CircularProgressIndicator());
              }

              if (state is FaceError) {
                return Center(child: Text(state.message));
              }

              final CameraController? cameraController = state.cameraController;
              final FaceSeriesAnalysis? latest = state.latestSeries;
              final bool captureInProgress = state is FaceCapturingSeries;
              final FaceGestureType? activeGesture =
                  captureInProgress ? (state as FaceCapturingSeries).gestureType : null;
              final bool faceReady = state.detectionStatus.faceDetected &&
                  state.detectionStatus.withinGuide &&
                  state.detectionStatus.isStable;
              final bool buttonsEnabled = !captureInProgress && faceReady;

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

                  const SizedBox(height: 8),
                  Text(
                    l10n.t(state.modelStatusMessage),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: <Widget>[
                      _gestureCaptureButton(
                        label: l10n.t('face_capture_neutral'),
                        active: activeGesture == FaceGestureType.neutral,
                        enabled: buttonsEnabled,
                        onPressed: () => context.read<FaceTestBloc>().add(const CaptureNeutralSeriesRequested()),
                      ),
                      _gestureCaptureButton(
                        label: l10n.t('face_capture_smile'),
                        active: activeGesture == FaceGestureType.smile,
                        enabled: buttonsEnabled,
                        onPressed: () => context.read<FaceTestBloc>().add(const CaptureSmileSeriesRequested()),
                      ),
                      _gestureCaptureButton(
                        label: l10n.t('face_capture_angry'),
                        active: activeGesture == FaceGestureType.angry,
                        enabled: buttonsEnabled,
                        onPressed: () => context.read<FaceTestBloc>().add(const CaptureAngrySeriesRequested()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (state is FaceCapturingSeries)
                    Column(
                      children: <Widget>[
                        Text(
                          '${l10n.t('face_capturing')} (${state.gestureType.name})',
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
                      ],
                    ),
                  if (latest != null) ...<Widget>[
                    Text('${l10n.t('face_average_percentage')}: ${_seriesAverageLabel(l10n, latest)}'),
                    Text(_severityLabel(latest.severity), style: Theme.of(context).textTheme.titleMedium),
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
                          ...latest.individualResults.map(_buildShotTile),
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
      ),
    );
  }

  void _showFeedback(BuildContext context, String message, {bool isError = false}) {
    if (message.trim().isEmpty) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  String _progressMessage(BuildContext context, String raw) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (raw.isEmpty) {
      return '';
    }
    if (raw == 'capture_started') {
      return l10n.t('face_feedback_capturing');
    }
    if (raw.startsWith('captured_')) {
      final String index = raw.split('_').last;
      return l10n.t('face_feedback_image_captured').replaceFirst('{index}', index);
    }
    if (raw.startsWith('analyzing_')) {
      final String index = raw.split('_').last;
      return l10n.t('face_feedback_analyzing').replaceFirst('{index}', index);
    }
    if (raw.startsWith('capture_failed')) {
      return l10n.t('face_feedback_capture_failed');
    }
    if (raw.startsWith('no_face_')) {
      final String index = raw.split('_').last;
      return l10n.t('face_feedback_no_face').replaceFirst('{index}', index);
    }
    if (raw.startsWith('landmarks_failed_')) {
      final String index = raw.split('_').last;
      return l10n.t('face_feedback_landmarks_failed').replaceFirst('{index}', index);
    }
    if (raw.startsWith('inference_failed_') || raw.startsWith('analysis_failed_')) {
      final String index = raw.split('_').last;
      return l10n.t('face_feedback_analyze_failed').replaceFirst('{index}', index);
    }
    if (raw.startsWith('analyzed_10')) {
      return l10n.t('face_feedback_analysis_done');
    }
    return '';
  }
}

Widget _buildShotTile(FaceImageAnalysis item) {
  final String status = item.predictedLabel == FacePredictionLabel.palsy ? 'caída facial' : 'sin caída facial';
  return ListTile(
    dense: true,
    title: Text('Toma ${item.imageIndex}: ${(item.droopScore * 100).toStringAsFixed(1)}% caída facial'),
    subtitle: Text('Estado: $status • confianza ${(item.confidence * 100).toStringAsFixed(1)}%'),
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

Widget _gestureCaptureButton({
  required String label,
  required bool active,
  required bool enabled,
  required VoidCallback onPressed,
}) {
  return DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      border: active ? Border.all(color: Colors.orange, width: 2) : null,
    ),
    child: FilledButton(
      onPressed: enabled ? onPressed : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (active) ...<Widget>[
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
          ],
          Text(label),
        ],
      ),
    ),
  );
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
    final String label = switch (series.finalSeriesLabel) {
      FacePredictionLabel.normal => l10n.t('face_detected_no'),
      FacePredictionLabel.palsy => l10n.t('face_detected_yes'),
      FacePredictionLabel.inconclusive => l10n.t('face_inconclusive'),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(_gestureLabel(l10n, series.gestureType), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('Válidas: ${series.validAnalyses}/${series.totalImages}'),
            Text('${l10n.t('face_average_percentage')}: ${(series.averageDroopScore * 100).toStringAsFixed(1)}%'),
            Text('${l10n.t('face_confidence')}: ${(series.averageConfidence * 100).toStringAsFixed(1)}%'),
            Text(label),
          ],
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
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size previewSize = controller.value.previewSize ?? const Size(1, 1);
        final double previewAspect = previewSize.height / previewSize.width;
        final double widgetAspect = constraints.maxWidth / constraints.maxHeight;

        final double scale = previewAspect / widgetAspect;
        return Transform.scale(
          scale: scale < 1 ? 1 / scale : scale,
          child: Center(
            child: CameraPreview(controller),
          ),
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
    final Color color = withinGuide ? Colors.greenAccent : Colors.white70;
    return IgnorePointer(
      child: CustomPaint(
        painter: _FaceGuidePainter(color),
      ),
    );
  }
}

class _FaceGuidePainter extends CustomPainter {
  const _FaceGuidePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    final Rect oval = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width * 0.58,
      height: size.height * 0.72,
    );
    canvas.drawOval(oval, stroke);
  }

  @override
  bool shouldRepaint(covariant _FaceGuidePainter oldDelegate) => oldDelegate.color != color;
}
