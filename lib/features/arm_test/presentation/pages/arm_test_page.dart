import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../result_test/presentation/pages/result_page.dart';
import '../../domain/entities/arm_assessment.dart';
import '../bloc/arm_test_bloc.dart';
import '../models/arm_route_payload.dart';

class ArmTestPage extends StatelessWidget {
  const ArmTestPage({required this.payload, super.key});

  static const String routeName = '/arm';
  final ArmRoutePayload payload;

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: context.read<ArmTestBloc>()..add(const ArmModuleStarted()),
      child: Scaffold(
        appBar: AppBar(title: Text(AppLocalizations.of(context).t('arm_title'))),
        body: BlocConsumer<ArmTestBloc, ArmTestState>(
          listener: (context, state) {
            if (state.phase == ArmUiPhase.moduleResult && state.finalAssessment != null) {
              Navigator.of(context).pushNamed(ResultPage.routeName, arguments: ResultRoutePayload(speechAssessment: payload.speechAssessment, faceAssessment: payload.faceAssessment, armAssessment: state.finalAssessment!));
            }
          },
          builder: (context, state) {
            final l10n = AppLocalizations.of(context);
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (state.phase == ArmUiPhase.selectFirstSide) ...[
                  Text(l10n.t('arm.selectFirstSide.title')),
                  RadioListTile<ArmSide>(value: ArmSide.right, groupValue: state.selectedFirstSide, title: Text(l10n.t('arm.selectFirstSide.right')), onChanged: (v) => context.read<ArmTestBloc>().add(ArmFirstSideSelected(v!))),
                  RadioListTile<ArmSide>(value: ArmSide.left, groupValue: state.selectedFirstSide, title: Text(l10n.t('arm.selectFirstSide.left')), onChanged: (v) => context.read<ArmTestBloc>().add(ArmFirstSideSelected(v!))),
                  TextButton(onPressed: () => context.read<ArmTestBloc>().add(const ArmSkipModulePressed()), child: Text(l10n.t('arm.skipModule'))),
                ] else ...[
                  Text(_message(l10n, state)),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: state.phase == ArmUiPhase.measuring || state.phase == ArmUiPhase.calibrating ? state.progress : 0),
                  const SizedBox(height: 8),
                  Text('${l10n.t('arm.measuring')} ${state.secondsRemaining}s'),
                  const SizedBox(height: 12),
                  _ExerciseVisual(type: state.currentExercise),
                  const Spacer(),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    FilledButton(onPressed: state.phase == ArmUiPhase.sideIntro ? () => context.read<ArmTestBloc>().add(const ArmStartSidePressed()) : null, child: Text(l10n.t('arm.start'))),
                    OutlinedButton(onPressed: () => context.read<ArmTestBloc>().add(const ArmNoMobilityPressed()), child: Text(l10n.t('arm.noMobility'))),
                    OutlinedButton(onPressed: () => context.read<ArmTestBloc>().add(const ArmSkipSidePressed()), child: Text(l10n.t('arm.skipSide'))),
                    OutlinedButton(onPressed: () => context.read<ArmTestBloc>().add(const ArmSkipExercisePressed()), child: Text(l10n.t('arm.skipExercise'))),
                    TextButton(onPressed: () => context.read<ArmTestBloc>().add(const ArmSkipModulePressed()), child: Text(l10n.t('arm.skipModule'))),
                    if (state.phase == ArmUiPhase.sideResult) FilledButton.tonal(onPressed: () => context.read<ArmTestBloc>().add(const ArmContinuePressed()), child: Text(l10n.t('module_continue'))),
                  ]),
                ],
              ]),
            );
          },
        ),
      ),
    );
  }

  String _message(AppLocalizations l10n, ArmTestState state) {
    switch (state.phase) {
      case ArmUiPhase.sideIntro:
        return l10n.t('arm.sideIntro');
      case ArmUiPhase.calibrating:
        return l10n.t('arm.calibrating');
      case ArmUiPhase.countdown:
        return l10n.t('arm.countdown');
      case ArmUiPhase.measuring:
        return l10n.t('arm.measuring');
      case ArmUiPhase.sideResult:
        return l10n.t('arm.sideResult');
      default:
        return '';
    }
  }
}

class _ExerciseVisual extends StatelessWidget {
  const _ExerciseVisual({required this.type});
  final ArmExerciseType? type;

  @override
  Widget build(BuildContext context) {
    IconData icon = Icons.accessibility_new;
    if (type == ArmExerciseType.pronatorDrift) icon = Icons.pan_tool_alt_outlined;
    if (type == ArmExerciseType.optionalPronationSupination) icon = Icons.rotate_right;
    return Center(child: AnimatedContainer(duration: const Duration(milliseconds: 400), width: 120, height: 120, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.blue.withValues(alpha: 0.15)), child: Icon(icon, size: 56)));
  }
}
