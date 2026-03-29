import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../arm_test/presentation/pages/arm_test_page.dart';
import '../../../face_test/domain/entities/face_assessment.dart';
import '../../../face_test/presentation/pages/face_test_page.dart';
import '../../domain/entities/speech_assessment.dart';
import '../bloc/speech_test_bloc.dart';

class SpeechRoutePayload {
  const SpeechRoutePayload({this.faceAssessment});

  final FaceAssessment? faceAssessment;
}

class SpeechTestPage extends StatelessWidget {
  const SpeechTestPage({required this.payload, super.key});

  static const String routeName = '/speech';

  final SpeechRoutePayload payload;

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
                  speechAssessment: const SpeechAssessment(
                    wordsPerMinute: 0,
                    pauseCount: 0,
                    errorRate: 1,
                    score: 0,
                    transcript: '',
                  ),
                  faceAssessment: _resolvedFaceAssessment(),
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
    final String expectedPhrase = l10n.t('speech_expected_phrase');

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('speech_title'))),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: BlocBuilder<SpeechTestBloc, SpeechTestState>(
          builder: (BuildContext context, SpeechTestState state) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.t('speech_subtitle')),
                const SizedBox(height: 16),
                Text(expectedPhrase, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 24),
                if (state.status == SpeechTestStatus.success && state.assessment != null) ...<Widget>[
                  _MetricRow(label: l10n.t('speech_wpm'), value: state.assessment!.wordsPerMinute.toStringAsFixed(1)),
                  _MetricRow(label: l10n.t('speech_pauses'), value: '${state.assessment!.pauseCount}'),
                  _MetricRow(label: l10n.t('speech_error_rate'), value: '${(state.assessment!.errorRate * 100).toStringAsFixed(0)}%'),
                  _MetricRow(label: l10n.t('speech_score'), value: state.assessment!.score.toStringAsFixed(0)),
                ] else if (state.status == SpeechTestStatus.failure) ...<Widget>[
                  Text(state.errorMessage ?? l10n.t('generic_error')),
                ] else if (state.status == SpeechTestStatus.loading) ...<Widget>[
                  const Center(child: CircularProgressIndicator()),
                ],
                const Spacer(),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    FilledButton(
                      onPressed: state.status == SpeechTestStatus.loading
                          ? null
                          : () => context.read<SpeechTestBloc>().add(SpeechTestStarted(expectedPhrase)),
                      child: Text(l10n.t('speech_start')),
                    ),
                    OutlinedButton(
                      onPressed: () => context.read<SpeechTestBloc>().add(const SpeechTestRetried()),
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
                              speechAssessment: state.assessment!,
                              faceAssessment: _resolvedFaceAssessment(),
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

  FaceAssessment _resolvedFaceAssessment() {
    return payload.faceAssessment ??
        const FaceAssessment(
          predictedLabel: 'inconclusive',
          confidence: 0,
          score: 0,
          controlledFailure: true,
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
