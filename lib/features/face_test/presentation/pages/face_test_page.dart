import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../arm_test/presentation/pages/arm_test_page.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';
import '../../../speech_test/presentation/pages/speech_test_page.dart';
import '../../domain/entities/face_assessment.dart';
import '../../domain/entities/face_test_entities.dart';
import '../bloc/face_test_bloc.dart';
import '../widgets/face_guide_overlay.dart';
import '../widgets/face_series_result_card.dart';

class ArmRoutePayload {
  const ArmRoutePayload({required this.speechAssessment, required this.faceAssessment});

  final SpeechAssessment speechAssessment;
  final FaceAssessment faceAssessment;
}

class FaceTestPage extends StatefulWidget {
  const FaceTestPage({required this.speechResult, super.key});

  static const String routeName = '/face';

  final SpeechRoutePayload speechResult;

  @override
  State<FaceTestPage> createState() => _FaceTestPageState();
}

class _FaceTestPageState extends State<FaceTestPage> {
  @override
  void initState() {
    super.initState();
    context.read<FaceTestBloc>().add(const InitializeFaceTest());
  }

  Future<void> _omit(BuildContext context) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(l10n.t('module_skip')),
        content: TextField(decoration: InputDecoration(hintText: l10n.t('omit_reason_placeholder'))),
        actions: <Widget>[
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).pushNamed(
                ArmTestPage.routeName,
                arguments: ArmRoutePayload(
                  speechAssessment: widget.speechResult.assessment,
                  faceAssessment: const FaceAssessment(
                    predictedLabel: 'inconclusive',
                    confidence: 0,
                    score: 0,
                    controlledFailure: true,
                  ),
                ),
              );
            },
            child: Text(l10n.t('module_continue')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('face_title'))),
      body: BlocConsumer<FaceTestBloc, FaceTestState>(
        listener: (BuildContext context, FaceTestState state) {
          if (state is FaceError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.t(state.message))),
            );
          }
        },
        builder: (BuildContext context, FaceTestState state) {
          final FaceStateData data = state.data;
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      _buildCameraPreview(context, data.cameraController),
                      Positioned.fill(
                        child: FaceGuideOverlay(isInsideGuide: data.detectionStatus.canCapture),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  data.detectionStatus.canCapture ? l10n.t('face_inside_guide') : l10n.t('face_outside_guide'),
                ),
                if (state is FaceCapturingSeries)
                  Text('${l10n.t('face_capturing_progress')} ${(data.captureProgress * 10).ceil()}/10'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton(
                      onPressed: state is FaceCapturingSeries
                          ? null
                          : () => context.read<FaceTestBloc>().add(const CaptureNeutralSeriesRequested()),
                      child: Text(l10n.t('face_capture_neutral')),
                    ),
                    FilledButton(
                      onPressed: state is FaceCapturingSeries
                          ? null
                          : () => context.read<FaceTestBloc>().add(const CaptureSmileSeriesRequested()),
                      child: Text(l10n.t('face_capture_smile')),
                    ),
                    FilledButton(
                      onPressed: state is FaceCapturingSeries
                          ? null
                          : () => context.read<FaceTestBloc>().add(const CaptureAngrySeriesRequested()),
                      child: Text(l10n.t('face_capture_angry')),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (data.lastCompletedSeries != null) FaceSeriesResultCard(series: data.lastCompletedSeries!),
                if (data.lastCompletedSeries != null)
                  Expanded(
                    child: ListView.builder(
                      itemCount: data.lastCompletedSeries!.individualResults.length,
                      itemBuilder: (BuildContext context, int index) {
                        final FaceImageAnalysis image = data.lastCompletedSeries!.individualResults[index];
                        return ListTile(
                          dense: true,
                          title: Text('${l10n.t('face_image')} ${index + 1}: ${image.predictedLabel}'),
                          subtitle: Text(
                            '${l10n.t('face_confidence')}: ${(image.confidence * 100).toStringAsFixed(1)}% · ${l10n.t('face_score')}: ${(image.droopScore * 100).toStringAsFixed(1)}%',
                          ),
                        );
                      },
                    ),
                  ),
                if (state is FaceAllSeriesCompleted && data.finalResult != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(l10n.t('face_final_summary_title')),
                          Text('${l10n.t('face_prediction')}: ${data.finalResult!.finalFaceLabel}'),
                          Text('${l10n.t('face_average_percentage')}: ${(data.finalResult!.globalAverageScore * 100).toStringAsFixed(1)}%'),
                        ],
                      ),
                    ),
                  ),
                Row(
                  children: <Widget>[
                    OutlinedButton(onPressed: () => _omit(context), child: Text(l10n.t('module_skip'))),
                    const SizedBox(width: 8),
                    if (data.assessment != null)
                      FilledButton.tonal(
                        onPressed: () {
                          Navigator.of(context).pushNamed(
                            ArmTestPage.routeName,
                            arguments: ArmRoutePayload(
                              speechAssessment: widget.speechResult.assessment,
                              faceAssessment: data.assessment!,
                            ),
                          );
                        },
                        child: Text(l10n.t('module_continue')),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCameraPreview(BuildContext context, Object? cameraController) {
    if (cameraController is CameraController && cameraController.value.isInitialized) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: CameraPreview(cameraController),
      );
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: Colors.black12,
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.center,
      child: Text(l10n.t('face_camera_mock_preview')),
    );
  }
}
