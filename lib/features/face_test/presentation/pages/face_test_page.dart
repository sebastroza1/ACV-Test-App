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
  String _lastError = '';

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
        listenWhen: (FaceTestState previous, FaceTestState current) => current.errorMessage != previous.errorMessage,
        listener: (BuildContext context, FaceTestState state) {
          if (!mounted || state.errorMessage == null || state.errorMessage == _lastError) {
            return;
          }
          _lastError = state.errorMessage!;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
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
              final bool canContinue = state.latestScore != null && state.latestInterpretation != null;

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
                  _LiveStatusPanel(state: state, l10n: l10n),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: canContinue
                        ? () {
                            Navigator.of(context).pushNamed(
                              SpeechTestPage.routeName,
                              arguments: SpeechRoutePayload(
                                faceAssessment: FaceAssessment(
                                  predictedLabel: state.latestInterpretation!.name,
                                  confidence: state.latestSeries?.averageConfidence ?? 0,
                                  score: (state.latestScore ?? 0) * 100,
                                  controlledFailure: false,
                                ),
                              ),
                            );
                          }
                        : null,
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
}

class _LiveStatusPanel extends StatelessWidget {
  const _LiveStatusPanel({required this.state, required this.l10n});

  final FaceTestState state;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final String detectionStatus = state.detectionStatus.faceDetected
        ? (state.detectionStatus.withinGuide ? l10n.t('face_live_detected') : l10n.t('face_live_out_of_guide'))
        : l10n.t('face_live_searching');

    final String analysisStatus = switch (state.analysisStatus) {
      FaceLiveAnalysisStatus.initializingCamera => l10n.t('face_live_initializing_camera'),
      FaceLiveAnalysisStatus.searchingFace => l10n.t('face_live_searching'),
      FaceLiveAnalysisStatus.faceDetected => l10n.t('face_live_detected'),
      FaceLiveAnalysisStatus.faceOutOfGuide => l10n.t('face_live_out_of_guide'),
      FaceLiveAnalysisStatus.faceUnstable => l10n.t('face_live_unstable'),
      FaceLiveAnalysisStatus.readyToAnalyze => l10n.t('face_live_ready'),
      FaceLiveAnalysisStatus.analyzing => l10n.t('face_live_analyzing'),
      FaceLiveAnalysisStatus.scoreAvailable => l10n.t('face_live_score_available'),
      FaceLiveAnalysisStatus.analysisError => l10n.t('face_live_error'),
    };

    final String scoreLabel = state.latestScore == null
        ? l10n.t('face_inconclusive')
        : '${(state.latestScore! * 100).toStringAsFixed(1)}%';

    final String interpretationLabel = switch (state.latestInterpretation) {
      FacePredictionLabel.normal => l10n.t('face_detected_no'),
      FacePredictionLabel.palsy => l10n.t('face_detected_yes'),
      FacePredictionLabel.inconclusive => l10n.t('face_inconclusive'),
      null => l10n.t('face_inconclusive'),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.t('face_live_panel_title'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('${l10n.t('face_live_detection_status')}: $detectionStatus'),
            Text('${l10n.t('face_live_analysis_status')}: $analysisStatus'),
            Text('${l10n.t('face_live_hint_status')}: ${state.detectionStatus.hint}'),
            Text('${l10n.t('face_live_score_label')}: $scoreLabel'),
            Text('${l10n.t('face_live_interpretation_label')}: $interpretationLabel'),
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
