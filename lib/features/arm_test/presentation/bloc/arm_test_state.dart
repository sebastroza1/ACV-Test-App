part of 'arm_test_bloc.dart';

enum ArmUiPhase { selectFirstSide, sideIntro, calibrating, countdown, measuring, sideResult, moduleResult, error }
enum ArmExerciseType { armDrift, pronatorDrift, optionalPronationSupination }

class ArmExerciseResult extends Equatable {
  const ArmExerciseResult({
    required this.exerciseType,
    required this.completed,
    required this.skipped,
    required this.invalid,
    required this.invalidReason,
    required this.noMobilityReported,
    required this.durationSeconds,
    required this.sampleCount,
    required this.samplingRateEstimate,
    required this.driftAngleMean,
    required this.driftAngleMax,
    required this.pronationAngleMean,
    required this.pronationAngleMax,
    required this.angleStdDev,
    required this.percentTimeAbove3Deg,
    required this.percentTimeAbove5Deg,
    required this.timeToStable,
    required this.angularVelocityMean,
    required this.angularVelocityStd,
    required this.movementCycles,
    required this.rangeOfMotion,
    required this.movementRegularity,
  });

  factory ArmExerciseResult.skipped(ArmExerciseType type) => ArmExerciseResult(
      exerciseType: type, completed: false, skipped: true, invalid: false, invalidReason: '', noMobilityReported: false, durationSeconds: 0, sampleCount: 0, samplingRateEstimate: 0, driftAngleMean: 0, driftAngleMax: 0, pronationAngleMean: 0, pronationAngleMax: 0, angleStdDev: 0, percentTimeAbove3Deg: 0, percentTimeAbove5Deg: 0, timeToStable: 0, angularVelocityMean: 0, angularVelocityStd: 0, movementCycles: 0, rangeOfMotion: 0, movementRegularity: 0);

  final ArmExerciseType exerciseType;
  final bool completed;
  final bool skipped;
  final bool invalid;
  final String invalidReason;
  final bool noMobilityReported;
  final int durationSeconds;
  final int sampleCount;
  final double samplingRateEstimate;
  final double driftAngleMean;
  final double driftAngleMax;
  final double pronationAngleMean;
  final double pronationAngleMax;
  final double angleStdDev;
  final double percentTimeAbove3Deg;
  final double percentTimeAbove5Deg;
  final double timeToStable;
  final double angularVelocityMean;
  final double angularVelocityStd;
  final int movementCycles;
  final double rangeOfMotion;
  final double movementRegularity;

  @override
  List<Object?> get props => <Object?>[exerciseType, completed, skipped, invalid, invalidReason, noMobilityReported, durationSeconds, sampleCount, samplingRateEstimate, driftAngleMean, driftAngleMax, pronationAngleMean, pronationAngleMax, angleStdDev, percentTimeAbove3Deg, percentTimeAbove5Deg, timeToStable, angularVelocityMean, angularVelocityStd, movementCycles, rangeOfMotion, movementRegularity];
}

class ArmSideSession extends Equatable {
  const ArmSideSession({required this.side, this.sideSkipped = false, this.noMobilityReported = false, this.armDrift, this.pronator, this.optional});
  final ArmSide side;
  final bool sideSkipped;
  final bool noMobilityReported;
  final ArmExerciseResult? armDrift;
  final ArmExerciseResult? pronator;
  final ArmExerciseResult? optional;

  ArmSideSession copyWith({bool? sideSkipped, bool? noMobilityReported, ArmExerciseResult? armDrift, ArmExerciseResult? pronator, ArmExerciseResult? optional}) => ArmSideSession(
    side: side,
    sideSkipped: sideSkipped ?? this.sideSkipped,
    noMobilityReported: noMobilityReported ?? this.noMobilityReported,
    armDrift: armDrift ?? this.armDrift,
    pronator: pronator ?? this.pronator,
    optional: optional ?? this.optional,
  );

  @override
  List<Object?> get props => <Object?>[side, sideSkipped, noMobilityReported, armDrift, pronator, optional];
}

class ArmTestState extends Equatable {
  const ArmTestState({
    this.phase = ArmUiPhase.selectFirstSide,
    this.selectedFirstSide,
    this.currentSide,
    this.currentExercise,
    this.voiceEnabled = true,
    this.secondsRemaining = 0,
    this.progress = 0,
    this.moduleSkipped = false,
    this.left,
    this.right,
    this.finalAssessment,
    this.messageKey,
    this.errorMessage,
  });

  final ArmUiPhase phase;
  final ArmSide? selectedFirstSide;
  final ArmSide? currentSide;
  final ArmExerciseType? currentExercise;
  final bool voiceEnabled;
  final int secondsRemaining;
  final double progress;
  final bool moduleSkipped;
  final ArmSideSession? left;
  final ArmSideSession? right;
  final ArmAssessment? finalAssessment;
  final String? messageKey;
  final String? errorMessage;

  ArmTestState copyWith({ArmUiPhase? phase, ArmSide? selectedFirstSide, ArmSide? currentSide, ArmExerciseType? currentExercise, bool? voiceEnabled, int? secondsRemaining, double? progress, bool? moduleSkipped, ArmSideSession? left, ArmSideSession? right, ArmAssessment? finalAssessment, String? messageKey, String? errorMessage}) => ArmTestState(
    phase: phase ?? this.phase,
    selectedFirstSide: selectedFirstSide ?? this.selectedFirstSide,
    currentSide: currentSide ?? this.currentSide,
    currentExercise: currentExercise ?? this.currentExercise,
    voiceEnabled: voiceEnabled ?? this.voiceEnabled,
    secondsRemaining: secondsRemaining ?? this.secondsRemaining,
    progress: progress ?? this.progress,
    moduleSkipped: moduleSkipped ?? this.moduleSkipped,
    left: left ?? this.left,
    right: right ?? this.right,
    finalAssessment: finalAssessment ?? this.finalAssessment,
    messageKey: messageKey ?? this.messageKey,
    errorMessage: errorMessage ?? this.errorMessage,
  );

  @override
  List<Object?> get props => <Object?>[phase, selectedFirstSide, currentSide, currentExercise, voiceEnabled, secondsRemaining, progress, moduleSkipped, left, right, finalAssessment, messageKey, errorMessage];
}
