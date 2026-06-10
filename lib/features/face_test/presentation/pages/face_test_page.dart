import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/utils/fast_test_session_manager.dart';
import '../../../speech_test/presentation/pages/speech_test_page.dart';
import '../../domain/entities/face_assessment.dart';
import '../bloc/face_test_bloc.dart';

class FaceTestPage extends StatefulWidget {
  const FaceTestPage({super.key});

  static const String routeName = '/face';

  @override
  State<FaceTestPage> createState() => _FaceTestPageState();
}

class _FaceTestPageState extends State<FaceTestPage> {
  String _lastToastKey = '';
  bool _didNavigateToSpeak = false;
  bool _isHandlingBack = false;

  @override
  void initState() {
    super.initState();
    _setImmersiveMode();
    getIt<FastTestSessionManager>().restartSession(reason: 'face_started');
    context.read<FaceTestBloc>().add(const InitializeFaceTest());
  }

  @override
  void dispose() {
    _restoreSystemUi();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop || _isHandlingBack) return;
        _isHandlingBack = true;
        await _handleBackNavigation();
      },
      child: Scaffold(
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
          if (state.currentStep == FaceStep.done && state.finalResult != null && !_didNavigateToSpeak) {
            _didNavigateToSpeak = true;
            await Future<void>.delayed(const Duration(seconds: 2));
            if (!mounted) {
              return;
            }
            _goToSpeak(context, state.finalResult!);
            return;
          }
          if (state is FaceError) {
            debugPrint('[FACE_ERROR][FACE_UI] visible_error=${state.message}');
            _showFeedback(context, _localizedFaceError(l10n, state.message), isError: true);
            return;
          }

          final String message = _progressMessage(context, state.captureProgress.message);
          if (message.isEmpty || message == _lastToastKey) {
            return;
          }
          _lastToastKey = message;
          _showFeedback(context, message);
        },
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: BlocBuilder<FaceTestBloc, FaceTestState>(
              builder: (BuildContext context, FaceTestState state) {
                final double bottomInset = MediaQuery.viewPaddingOf(context).bottom;
                final double buttonBottomPadding = bottomInset + 12;
                if (state is FaceLoading || state is FaceInitial) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (state is FaceError) {
                  return Center(child: Text(_localizedFaceError(l10n, state.message)));
                }

                final CameraController? cameraController = state.cameraController;
                final bool captureInProgress = state is FaceCapturingSeries;
                final bool faceReady = state.detectionStatus.faceDetected && state.detectionStatus.withinGuide;
                final bool canCapture = !captureInProgress && faceReady && state.currentStep != FaceStep.done;
                final double avg = _averageScore(state.completedSeries) ?? 0;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      l10n.t('face_asymmetry_title').replaceFirst('{value}', avg.toStringAsFixed(1)),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _instructionByStep(l10n, state.currentStep),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    Expanded(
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
                          Positioned(
                            top: 12,
                            left: 12,
                            child: _TopOverlayButton(
                              tooltip: l10n.t('face_switch_camera'),
                              icon: state.activeLensDirection == CameraLensDirection.front
                                  ? Icons.cameraswitch_rounded
                                  : Icons.cameraswitch_outlined,
                              onPressed: state.canFlipCamera && !captureInProgress
                                  ? () => context.read<FaceTestBloc>().add(const ToggleCameraRequested())
                                  : null,
                            ),
                          ),
                          Positioned(
                            top: 12,
                            right: 12,
                            child: _TopOverlayButton(
                              tooltip: l10n.t('face_skip'),
                              label: l10n.t('face_skip'),
                              onPressed: () => _goToSpeak(context, state.finalResult),
                            ),
                          ),
                          if (captureInProgress)
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const CircularProgressIndicator(),
                                    const SizedBox(height: 12),
                                    Text(
                                      l10n.t('face_processing'),
                                      style: const TextStyle(color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      faceReady ? l10n.t('face_centered_ok') : l10n.t('face_out_guide'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: EdgeInsets.only(bottom: buttonBottomPadding),
                      child: FilledButton(
                        onPressed: canCapture
                            ? () => context.read<FaceTestBloc>().add(const CaptureCurrentStepRequested())
                            : null,
                        child: Text(
                          state.currentStep == FaceStep.done
                              ? l10n.t('face_capture_done')
                              : l10n.t('face_capture_expression'),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        ),
      ),
    );
  }

  Future<void> _handleBackNavigation() async {
    debugPrint('back_navigation_detected module=face');
    debugPrint('module_reset_start module=face');
    getIt<FastTestSessionManager>().invalidateSession(module: 'face');
    await context.read<FaceTestBloc>().resetForExit();
    if (!mounted) return;
    debugPrint('module_reset_done module=face');
    Navigator.of(context).pop();
  }

  Future<void> _setImmersiveMode() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  Future<void> _restoreSystemUi() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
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

  String _localizedFaceError(AppLocalizations l10n, String raw) {
    final String normalized = raw.toLowerCase();
    if (normalized.contains('cambiar de cámara')) {
      return l10n.t('face_error_switch_camera');
    }
    if (normalized.contains('iniciar la cámara')) {
      return l10n.t('face_error_camera_init');
    }
    if (normalized.contains('modelo facial') ||
        normalized.contains('feature_spec') ||
        normalized.contains('pipeline')) {
      return l10n.t('face_error_model_load');
    }
    if (normalized.contains('capturar imagen') ||
        normalized.contains('capture')) {
      return l10n.t('face_error_capture');
    }
    if (normalized.contains('rostros válidos') ||
        normalized.contains('no face')) {
      return l10n.t('face_error_no_face');
    }
    return l10n.t('face_error_generic');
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

  String _instructionByStep(AppLocalizations l10n, FaceStep step) {
    return switch (step) {
      FaceStep.neutral => l10n.t('face_instruction_neutral'),
      FaceStep.smile => l10n.t('face_instruction_smile'),
      FaceStep.angry => l10n.t('face_instruction_angry'),
      FaceStep.done => l10n.t('face_instruction_done'),
    };
  }

  double? _averageScore(Map<FaceGestureType, FaceSeriesAnalysis> series) {
    if (series.isEmpty) {
      return null;
    }
    final double sum = series.values.fold<double>(
      0,
      (double acc, FaceSeriesAnalysis item) => acc + item.averageDroopScore,
    );
    return (sum / series.length) * 100;
  }

  void _goToSpeak(BuildContext context, FaceTestResult? finalResult) {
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
      SpeechTestPage.routeName,
      arguments: SpeechRoutePayload(
        faceAssessment: faceAssessment,
      ),
    );
  }
}

class _TopOverlayButton extends StatelessWidget {
  const _TopOverlayButton({
    required this.tooltip,
    this.icon,
    this.label,
    this.onPressed,
  });

  final String tooltip;
  final IconData? icon;
  final String? label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: icon != null
                ? Icon(icon, color: Colors.white)
                : Text(
                    label ?? '',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
          ),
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
