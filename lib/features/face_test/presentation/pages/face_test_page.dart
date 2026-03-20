import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';
import '../../../speech_test/presentation/pages/speech_test_page.dart';
import '../../domain/entities/face_assessment.dart';
import '../bloc/face_test_bloc.dart';
import '../../../arm_test/presentation/pages/arm_test_page.dart';

class ArmRoutePayload {
  const ArmRoutePayload({required this.speechAssessment, required this.faceAssessment});

  final SpeechAssessment speechAssessment;
  final FaceAssessment faceAssessment;
}

class FaceTestPage extends StatelessWidget {
  const FaceTestPage({required this.speechResult, super.key});

  static const String routeName = '/face';

  final SpeechRoutePayload speechResult;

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
                  speechAssessment: speechResult.assessment,
                  faceAssessment: const FaceAssessment(
                    predictedLabel: 'controlled_failure',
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
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: BlocBuilder<FaceTestBloc, FaceTestState>(
          builder: (BuildContext context, FaceTestState state) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.t('face_subtitle')),
                const SizedBox(height: 24),
                if (state.status == FaceTestStatus.loading)
                  const Center(child: CircularProgressIndicator())
                else if (state.assessment != null) ...<Widget>[
                  if (state.assessment!.controlledFailure)
                    Text(l10n.t('face_controlled_failure'))
                  else ...<Widget>[
                    _MetricRow(
                      label: l10n.t('face_prediction'),
                      value: state.assessment!.predictedLabel == 'palsy'
                          ? l10n.t('face_palsy')
                          : l10n.t('face_normal'),
                    ),
                    _MetricRow(
                      label: l10n.t('face_confidence'),
                      value: '${(state.assessment!.confidence * 100).toStringAsFixed(0)}%',
                    ),
                    _MetricRow(
                      label: l10n.t('face_score'),
                      value: state.assessment!.score.toStringAsFixed(0),
                    ),
                  ],
                ] else if (state.status == FaceTestStatus.failure)
                  Text(state.errorMessage ?? l10n.t('generic_error')),
                const Spacer(),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    FilledButton(
                      onPressed: state.status == FaceTestStatus.loading
                          ? null
                          : () => context.read<FaceTestBloc>().add(const FaceTestStarted()),
                      child: Text(l10n.t('face_start')),
                    ),
                    OutlinedButton(
                      onPressed: () => context.read<FaceTestBloc>().add(const FaceTestRetried()),
                      child: Text(l10n.t('module_retry')),
                    ),
                    TextButton(
                      onPressed: () => _omit(context),
                      child: Text(l10n.t('module_skip')),
                    ),
                    if (state.assessment != null)
                      FilledButton.tonal(
                        onPressed: () {
                          Navigator.of(context).pushNamed(
                            ArmTestPage.routeName,
                            arguments: ArmRoutePayload(
                              speechAssessment: speechResult.assessment,
                              faceAssessment: state.assessment!,
                            ),
                          );
                        },
                        child: Text(l10n.t('module_continue')),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[Text(label), Text(value)],
      ),
    );
  }
}
