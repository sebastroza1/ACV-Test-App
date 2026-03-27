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

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('face_title'))),
      body: Padding(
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
                  state.detectionStatus.withinGuide ? l10n.t('face_in_guide') : l10n.t('face_out_guide'),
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
                  Text(
                    '${l10n.t('face_capturing')}...',
                    textAlign: TextAlign.center,
                  ),
                if (latest != null) ...<Widget>[
                  Text(
                    '${l10n.t('face_average_percentage')}: ${_seriesAverageLabel(l10n, latest)}',
                  ),
                  Text(
                    latest.facialDroopDetected ? l10n.t('face_detected_yes') : l10n.t('face_detected_no'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (latest.validAnalyses == 0)
                    Text(
                      l10n.t('face_no_valid_model_output'),
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                ],
                Expanded(
                  flex: 3,
                  child: ListView(
                    children: <Widget>[
                      if (state.completedSeries.isNotEmpty)
                        ...state.completedSeries.entries.map(
                          (MapEntry<FaceGestureType, FaceSeriesAnalysis> entry) => Card(
                            child: ListTile(
                              title: Text(_gestureLabel(l10n, entry.key)),
                              subtitle: Text(
                                '${l10n.t('face_average_percentage')}: ${_seriesAverageLabel(l10n, entry.value)}'
                                ' • ${entry.value.finalSeriesLabel.name}',
                              ),
                            ),
                          ),
                        ),
                      if (latest != null) ...<Widget>[
                        _LatestSeriesSummary(l10n: l10n, series: latest),
                        ..._buildFocusedPredictionTiles(l10n, latest),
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
                                Text(
                                  '${l10n.t('face_average_percentage')}: ${_globalAverageLabel(l10n, state.finalResult!)}',
                                ),
                                Text(
                                  state.finalResult!.facialDroopDetected
                                      ? l10n.t('face_detected_yes')
                                      : l10n.t('face_detected_no'),
                                ),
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
                        ArmTestPage.routeName,
                        arguments: ArmRoutePayload(
                          speechAssessment: widget.speechResult.assessment,
                          faceAssessment: FaceAssessment(
                            predictedLabel: finalResult.finalFaceLabel.name,
                            confidence: finalResult.globalAverageConfidence,
                            score: finalResult.globalAverageScore * 100,
                            controlledFailure: finalResult.finalFaceLabel == FacePredictionLabel.inconclusive,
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

List<Widget> _buildFocusedPredictionTiles(AppLocalizations l10n, FaceSeriesAnalysis series) {
  final List<FaceImageAnalysis> flagged = series.individualResults
      .where((FaceImageAnalysis item) => item.predictedLabel != FacePredictionLabel.normal)
      .toList();

  if (flagged.isEmpty) {
    return <Widget>[
      ListTile(
        dense: true,
        title: Text(l10n.t('face_all_predictions_normal')),
        subtitle: Text('${series.individualResults.length}/${series.totalImages}'),
      ),
    ];
  }

  return flagged
      .map(
        (FaceImageAnalysis item) => ListTile(
          dense: true,
          title: Text('#${item.imageIndex} ${item.predictedLabel.name}'),
          subtitle: Text(
            '${l10n.t('face_confidence')}: ${(item.confidence * 100).toStringAsFixed(1)}% | '
            '${l10n.t('face_score')}: ${(item.droopScore * 100).toStringAsFixed(1)}%',
          ),
        ),
      )
      .toList();
}

class _LatestSeriesSummary extends StatelessWidget {
  const _LatestSeriesSummary({required this.l10n, required this.series});

  final AppLocalizations l10n;
  final FaceSeriesAnalysis series;

  @override
  Widget build(BuildContext context) {
    final int normalCount = series.individualResults
        .where((FaceImageAnalysis item) => item.predictedLabel == FacePredictionLabel.normal)
        .length;
    final int palsyCount = series.individualResults
        .where((FaceImageAnalysis item) => item.predictedLabel == FacePredictionLabel.palsy)
        .length;
    final int inconclusiveCount = series.individualResults
        .where((FaceImageAnalysis item) => item.predictedLabel == FacePredictionLabel.inconclusive)
        .length;

    return ListTile(
      dense: true,
      title: Text(l10n.t('face_series_distribution')),
      subtitle: Text(
        '${l10n.t('face_normal')}: $normalCount • '
        '${l10n.t('face_palsy')}: $palsyCount • '
        '${l10n.t('face_inconclusive')}: $inconclusiveCount',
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
        final Size previewSize = controller.value.previewSize ?? const Size(720, 1280);
        final double previewAspect = previewSize.height / previewSize.width;

        return FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: constraints.maxWidth,
            height: constraints.maxWidth * previewAspect,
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
    return IgnorePointer(
      child: Center(
        child: Container(
          width: 220,
          height: 300,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(180),
            border: Border.all(
              color: withinGuide ? Colors.greenAccent : Colors.orangeAccent,
              width: 3,
            ),
          ),
        ),
      ),
    );
  }
}
