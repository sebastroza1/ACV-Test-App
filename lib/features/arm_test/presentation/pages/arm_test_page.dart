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
        ArmExerciseAnimation(
          type: state.currentExercise,
          isMeasuring: state.phase == ArmUiPhase.measuring,
          progress: state.progress,
        ),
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

class ArmExerciseAnimation extends StatefulWidget {
  const ArmExerciseAnimation({
    required this.type,
    required this.isMeasuring,
    required this.progress,
    super.key,
  });

  final ArmExerciseType? type;
  final bool isMeasuring;
  final double progress;

  @override
  State<ArmExerciseAnimation> createState() => _ArmExerciseAnimationState();
}

class _ArmExerciseAnimationState extends State<ArmExerciseAnimation> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _motion;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1400),
      vsync: this,
    )..repeat(reverse: true);
    _motion = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 170,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: AnimatedBuilder(
            animation: _motion,
            builder: (BuildContext context, Widget? child) {
              return switch (widget.type) {
                ArmExerciseType.armDrift => _ArmDriftAnimation(
                    colors: colors,
                    value: _motion.value,
                    isMeasuring: widget.isMeasuring,
                    progress: widget.progress,
                  ),
                ArmExerciseType.pronatorDrift => _PronatorDriftAnimation(
                    colors: colors,
                    value: _motion.value,
                    isMeasuring: widget.isMeasuring,
                  ),
                ArmExerciseType.optionalPronationSupination => _OptionalPronationAnimation(
                    colors: colors,
                    value: _motion.value,
                    isMeasuring: widget.isMeasuring,
                  ),
                null => _PreparationAnimation(colors: colors, value: _motion.value),
              };
            },
          ),
        ),
      ),
    );
  }
}

class _ArmDriftAnimation extends StatelessWidget {
  const _ArmDriftAnimation({
    required this.colors,
    required this.value,
    required this.isMeasuring,
    required this.progress,
  });

  final ColorScheme colors;
  final double value;
  final bool isMeasuring;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final double driftOffset = isMeasuring ? value * 8 : 2;
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        Positioned(
          left: 24,
          right: 24,
          top: 58,
          child: LinearProgressIndicator(
            value: progress.clamp(0, 1).toDouble(),
            minHeight: 2,
            color: colors.primary.withValues(alpha: 0.45),
            backgroundColor: colors.outlineVariant,
          ),
        ),
        Positioned(
          right: 22,
          top: 68,
          child: Icon(Icons.arrow_downward_rounded, color: colors.error, size: 28),
        ),
        Transform.translate(
          offset: Offset(0, driftOffset),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 120,
                height: 20,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 8),
              _PhoneShape(colors: colors),
            ],
          ),
        ),
      ],
    );
  }
}

class _PronatorDriftAnimation extends StatelessWidget {
  const _PronatorDriftAnimation({
    required this.colors,
    required this.value,
    required this.isMeasuring,
  });

  final ColorScheme colors;
  final double value;
  final bool isMeasuring;

  @override
  Widget build(BuildContext context) {
    final double rotation = isMeasuring ? -0.15 + (value * 0.30) : 0;
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        Positioned(
          top: 16,
          right: 54,
          child: Icon(Icons.sync_rounded, color: colors.secondary, size: 30),
        ),
        Transform.rotate(
          angle: rotation,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 96,
                height: 24,
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 8),
              _PhoneShape(colors: colors),
            ],
          ),
        ),
      ],
    );
  }
}

class _OptionalPronationAnimation extends StatelessWidget {
  const _OptionalPronationAnimation({
    required this.colors,
    required this.value,
    required this.isMeasuring,
  });

  final ColorScheme colors;
  final double value;
  final bool isMeasuring;

  @override
  Widget build(BuildContext context) {
    final double rotation = isMeasuring ? -0.75 + (value * 1.50) : 0;
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        Positioned(
          top: 12,
          child: Icon(Icons.rotate_right_rounded, color: colors.tertiary, size: 34),
        ),
        Transform.rotate(
          angle: rotation,
          child: _PhoneShape(colors: colors, width: 56, height: 92),
        ),
      ],
    );
  }
}

class _PreparationAnimation extends StatelessWidget {
  const _PreparationAnimation({required this.colors, required this.value});

  final ColorScheme colors;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Transform.scale(
        scale: 1 + (value * 0.04),
        child: CircleAvatar(
          radius: 48,
          backgroundColor: colors.primaryContainer,
          child: Icon(Icons.accessibility_new_rounded, color: colors.onPrimaryContainer, size: 54),
        ),
      ),
    );
  }
}

class _PhoneShape extends StatelessWidget {
  const _PhoneShape({required this.colors, this.width = 42, this.height = 70});

  final ColorScheme colors;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.inverseSurface,
        borderRadius: BorderRadius.circular(10),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: colors.shadow.withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          margin: const EdgeInsets.only(top: 6),
          width: width * 0.38,
          height: 4,
          decoration: BoxDecoration(
            color: colors.onInverseSurface.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
      ),
    );
  }
}
