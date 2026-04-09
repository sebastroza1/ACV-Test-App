import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../arm_test/presentation/pages/arm_test_page.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';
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
  bool _didNavigateToArm = false;

  @override
  void initState() {
    super.initState();
    context.read<FaceTestBloc>().add(const InitializeFaceTest());
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);

    return Scaffold(
      body: BlocListener<FaceTestBloc, FaceTestState>(
        listenWhen: (FaceTestState previous, FaceTestState current) {
          if (previous.currentStep != FaceStep.done && current.currentStep == FaceStep.done) {
            return true;
          }
          if (current is FaceError) {
            return true;
          }
          return current.captureProgress.message != previous.captureProgress.message;
        },
        listener: (BuildContext context, FaceTestState state) async {
          if (!mounted) {
            return;
          }
          if (state.currentStep == FaceStep.done && state.finalResult != null && !_didNavigateToArm) {
            _didNavigateToArm = true;
            await Future<void>.delayed(const Duration(seconds: 2));
            if (!mounted) {
              return;
            }
            _goToArm(context, state.finalResult!);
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
          padding: const EdgeInsets.all(12),
          child: BlocBuilder<FaceTestBloc, FaceTestState>(
            builder: (BuildContext context, FaceTestState state) {
              if (state is FaceLoading || state is FaceInitial) {
                return const Center(child: CircularProgressIndicator());
              }

              if (state is FaceError) {
                return Center(child: Text(state.message));
              }

              final CameraController? cameraController = state.cameraController;
              final bool captureInProgress = state is FaceCapturingSeries;
              final bool faceReady = state.detectionStatus.faceDetected && state.detectionStatus.withinGuide;
              final bool canCapture = !captureInProgress && faceReady && state.currentStep != FaceStep.done;
              final double? neutral = _stepScore(state.completedSeries, FaceGestureType.neutral);
              final double? smile = _stepScore(state.completedSeries, FaceGestureType.smile);
              final double? angry = _stepScore(state.completedSeries, FaceGestureType.angry);
              final double avg = _averageScore(state.completedSeries) ?? 0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Align(
                    alignment: Alignment.topRight,
                    child: TextButton(
                      onPressed: () => _goToArm(context, state.finalResult),
                      child: const Text('Omitir'),
                    ),
                  ),
                  Text(
                    'Asimetría facial: ${avg.toStringAsFixed(1)}%',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _instructionByStep(state.currentStep),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    flex: 5,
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
                              color: Colors.black26,
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        _FaceGuideOverlay(withinGuide: faceReady),
                        if (captureInProgress)
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  CircularProgressIndicator(),
                                  SizedBox(height: 12),
                                  Text('Procesando...', style: TextStyle(color: Colors.white)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    faceReady ? 'Rostro centrado correctamente' : 'Centra el rostro dentro del óvalo',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    flex: 2,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text('Resultados individuales', style: TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            Text('Neutro: ${_valueOrDash(neutral)}'),
                            Text('Sonrisa: ${_valueOrDash(smile)}'),
                            Text('Enojado: ${_valueOrDash(angry)}'),
                            const SizedBox(height: 8),
                            Text('Estado del modelo: ${l10n.t(state.modelStatusMessage)}'),
                            if (captureInProgress) ...<Widget>[
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: state.captureProgress.target == 0
                                    ? 0
                                    : (state.captureProgress.analyzed / state.captureProgress.target).clamp(0, 1),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: canCapture
                        ? () => context.read<FaceTestBloc>().add(const CaptureCurrentStepRequested())
                        : null,
                    child: Text(state.currentStep == FaceStep.done ? 'Completado' : 'Capturar expresión'),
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

  String _instructionByStep(FaceStep step) {
    return switch (step) {
      FaceStep.neutral => 'Mantén el rostro neutro dentro del óvalo',
      FaceStep.smile => 'Sonríe y mantén el rostro dentro del óvalo',
      FaceStep.angry => 'Frunce el ceño y mantén el rostro dentro del óvalo',
      FaceStep.done => 'Evaluación facial finalizada',
    };
  }

  double? _stepScore(Map<FaceGestureType, FaceSeriesAnalysis> series, FaceGestureType type) {
    final FaceSeriesAnalysis? value = series[type];
    return value == null ? null : value.averageDroopScore * 100;
  }

  String _valueOrDash(double? value) => value == null ? '--' : '${value.toStringAsFixed(1)}%';

  double? _averageScore(Map<FaceGestureType, FaceSeriesAnalysis> series) {
    if (series.isEmpty) {
      return null;
    }
    final double sum = series.values.fold<double>(0, (double acc, FaceSeriesAnalysis item) => acc + item.averageDroopScore);
    return (sum / series.length) * 100;
  }

  void _goToArm(BuildContext context, FaceTestResult? finalResult) {
    final FaceAssessment faceAssessment = finalResult == null
        ? const FaceAssessment(
            predictedLabel: 'inconclusive',
            confidence: 0,
            score: 0,
            controlledFailure: true,
          )
        : FaceAssessment(
            predictedLabel: finalResult.finalFaceLabel.name,
            confidence: finalResult.globalAverageConfidence,
            score: finalResult.globalAverageScore * 100,
            controlledFailure: finalResult.finalFaceLabel == FacePredictionLabel.inconclusive,
            result: finalResult,
          );

    Navigator.of(context).pushNamed(
      ArmTestPage.routeName,
      arguments: ArmRoutePayload(
        speechAssessment: const SpeechAssessment(
          wordsPerMinute: 0,
          pauseCount: 0,
          errorRate: 0,
          score: 0,
          transcript: '',
        ),
        faceAssessment: faceAssessment,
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
