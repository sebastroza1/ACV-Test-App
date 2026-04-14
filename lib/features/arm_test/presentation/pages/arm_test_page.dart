import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../result_test/presentation/pages/result_page.dart';
import '../../../face_test/domain/entities/face_assessment.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';
import '../../domain/entities/arm_assessment.dart';
import '../bloc/arm_test_bloc.dart';


class ArmRoutePayload {
  const ArmRoutePayload({required this.speechAssessment, required this.faceAssessment});

  final SpeechAssessment speechAssessment;
  final FaceAssessment faceAssessment;
}

class ArmTestPage extends StatelessWidget {
  const ArmTestPage({required this.payload, super.key});

  static const String routeName = '/arm';

  final ArmRoutePayload payload;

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
                ResultPage.routeName,
                arguments: ResultRoutePayload(
                  speechAssessment: payload.speechAssessment,
                  faceAssessment: payload.faceAssessment,
                  armAssessment: const ArmAssessment(
                    symmetry: 0,
                    startDelayMs: 0,
                    stability: 10,
                    score: 0,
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
      appBar: AppBar(title: Text(l10n.t('arm_title'))),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: BlocBuilder<ArmTestBloc, ArmTestState>(
          builder: (BuildContext context, ArmTestState state) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.t('arm_subtitle')),
                const SizedBox(height: 24),
                if (state.status == ArmTestStatus.loading)
                  const Center(child: CircularProgressIndicator())
                else if (state.assessment != null) ...<Widget>[
                  _MetricRow(label: l10n.t('arm_symmetry'), value: '${(state.assessment!.symmetry * 100).toStringAsFixed(0)}%'),
                  _MetricRow(label: l10n.t('arm_delay'), value: '${state.assessment!.startDelayMs} ms'),
                  _MetricRow(label: l10n.t('arm_stability'), value: state.assessment!.stability.toStringAsFixed(2)),
                  _MetricRow(label: l10n.t('arm_score'), value: state.assessment!.score.toStringAsFixed(0)),
                ] else if (state.status == ArmTestStatus.failure)
                  Text(state.errorMessage ?? l10n.t('generic_error')),
                const Spacer(),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    FilledButton(
                      onPressed: state.status == ArmTestStatus.loading
                          ? null
                          : () => context.read<ArmTestBloc>().add(const ArmTestStarted()),
                      child: Text(l10n.t('arm_start')),
                    ),
                    OutlinedButton(
                      onPressed: () => context.read<ArmTestBloc>().add(const ArmTestRetried()),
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
                            ResultPage.routeName,
                            arguments: ResultRoutePayload(
                              speechAssessment: payload.speechAssessment,
                              faceAssessment: payload.faceAssessment,
                              armAssessment: state.assessment!,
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
