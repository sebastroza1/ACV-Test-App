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
          listener: (BuildContext context, ArmTestState state) {
            if (state.phase == ArmUiPhase.moduleResult && state.finalAssessment != null) {
              Navigator.of(context).pushNamed(
                ResultPage.routeName,
                arguments: ResultRoutePayload(
                  speechAssessment: payload.speechAssessment,
                  faceAssessment: payload.faceAssessment,
                  armAssessment: state.finalAssessment!,
                ),
              );
            }
          },
          builder: (BuildContext context, ArmTestState state) {
            final AppLocalizations l10n = AppLocalizations.of(context);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (state.phase != ArmUiPhase.selectFirstSide) _TopSkipActions(l10n: l10n),
                    if (state.phase == ArmUiPhase.selectFirstSide)
                      Expanded(child: _FirstSideSelector(l10n: l10n, state: state))
                    else
                      Expanded(child: _ExerciseBody(l10n: l10n, state: state)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FirstSideSelector extends StatelessWidget {
  const _FirstSideSelector({required this.l10n, required this.state});

  final AppLocalizations l10n;
  final ArmTestState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(l10n.t('arm.selectFirstSide.title'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        RadioListTile<ArmSide>(
          value: ArmSide.right,
          groupValue: state.selectedFirstSide,
          title: Text(l10n.t('arm.selectFirstSide.right')),
          onChanged: (ArmSide? value) {
            if (value != null) context.read<ArmTestBloc>().add(ArmFirstSideSelected(value));
          },
        ),
        RadioListTile<ArmSide>(
          value: ArmSide.left,
          groupValue: state.selectedFirstSide,
          title: Text(l10n.t('arm.selectFirstSide.left')),
          onChanged: (ArmSide? value) {
            if (value != null) context.read<ArmTestBloc>().add(ArmFirstSideSelected(value));
          },
        ),
        const Spacer(),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.grey.shade700),
            onPressed: () => context.read<ArmTestBloc>().add(const ArmSkipModulePressed()),
            child: Text(l10n.t('arm.skipModule')),
          ),
        ),
      ],
    );
  }
}

class _TopSkipActions extends StatelessWidget {
  const _TopSkipActions({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.grey.shade700,
              side: BorderSide(color: Colors.grey.shade500),
            ),
            onPressed: () => context.read<ArmTestBloc>().add(const ArmSkipSidePressed()),
            child: Text(l10n.t('arm.skipSide')),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.grey.shade700,
              side: BorderSide(color: Colors.grey.shade500),
            ),
            onPressed: () => context.read<ArmTestBloc>().add(const ArmSkipExercisePressed()),
            child: Text(l10n.t('arm.skipExercise')),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.grey.shade700),
            onPressed: () => context.read<ArmTestBloc>().add(const ArmSkipModulePressed()),
            child: Text(l10n.t('arm.skipModule')),
          ),
        ],
      ),
    );
  }
}

class _ExerciseBody extends StatelessWidget {
  const _ExerciseBody({required this.l10n, required this.state});

  final AppLocalizations l10n;
  final ArmTestState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(_message(l10n, state), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(_instruction(l10n, state), style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 12),
        LinearProgressIndicator(value: state.phase == ArmUiPhase.measuring || state.phase == ArmUiPhase.calibrating ? state.progress : 0),
        const SizedBox(height: 8),
        Text('${l10n.t('arm.measuring')} ${state.secondsRemaining}s'),
        const SizedBox(height: 12),
        _ExerciseVisual(type: state.currentExercise),
        const SizedBox(height: 12),
        if (state.phase == ArmUiPhase.sideResult) _ArmSideResultCard(l10n: l10n, state: state),
        const Spacer(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            FilledButton(
              onPressed: state.phase == ArmUiPhase.sideIntro ? () => context.read<ArmTestBloc>().add(const ArmStartSidePressed()) : null,
              child: Text(l10n.t('arm.start')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => context.read<ArmTestBloc>().add(const ArmNoMobilityPressed()),
              child: Text(l10n.t('arm.noMobility')),
            ),
            if (state.phase == ArmUiPhase.sideResult)
              FilledButton.tonal(
                onPressed: () => context.read<ArmTestBloc>().add(const ArmContinuePressed()),
                child: Text(l10n.t('module_continue')),
              ),
          ],
        ),
      ],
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

  String _instruction(AppLocalizations l10n, ArmTestState state) {
    if (state.phase == ArmUiPhase.sideIntro) return l10n.t('arm.instruction.holdPhone');
    if (state.phase == ArmUiPhase.calibrating) return l10n.t('arm.instruction.calibrating');
    if (state.currentExercise == ArmExerciseType.pronatorDrift) return l10n.t('arm.pronatorDrift.instruction');
    if (state.currentExercise == ArmExerciseType.optionalPronationSupination) return l10n.t('arm.optional.instruction');
    return l10n.t('arm.armDrift.instruction');
  }
}

class _ArmSideResultCard extends StatelessWidget {
  const _ArmSideResultCard({required this.l10n, required this.state});

  final AppLocalizations l10n;
  final ArmTestState state;

  @override
  Widget build(BuildContext context) {
    final ArmSideSession? session = state.currentSide == ArmSide.left ? state.left : state.right;
    if (session == null) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.t('arm.result.title'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (session.noMobilityReported)
              Text(l10n.t('arm.result.noMobility'))
            else if (session.sideSkipped)
              Text(l10n.t('arm.result.skipped'))
            else ...<Widget>[
              _ResultLine(label: l10n.t('arm.result.driftMax'), value: (session.armDrift?.driftAngleMax ?? 0).toStringAsFixed(1)),
              _ResultLine(label: l10n.t('arm.result.pronationMax'), value: (session.pronator?.pronationAngleMax ?? 0).toStringAsFixed(1)),
              _ResultLine(label: l10n.t('arm.result.samples'), value: '${(session.armDrift?.sampleCount ?? 0) + (session.pronator?.sampleCount ?? 0)}'),
            ],
          ],
        ),
      ),
    );
  }
}

class _ResultLine extends StatelessWidget {
  const _ResultLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[Text(label), Text(value)],
      ),
    );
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
    return Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        width: 120,
        height: 120,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.blue.withValues(alpha: 0.15)),
        child: Icon(icon, size: 56),
      ),
    );
  }
}
