import 'package:equatable/equatable.dart';

enum ArmSide { left, right }

class ArmSideSummary extends Equatable {
  const ArmSideSummary({
    required this.side,
    required this.sideSkipped,
    required this.noMobilityReported,
    required this.driftMax,
    required this.pronationMax,
    required this.stdDev,
  });

  final ArmSide side;
  final bool sideSkipped;
  final bool noMobilityReported;
  final double driftMax;
  final double pronationMax;
  final double stdDev;

  @override
  List<Object?> get props => <Object?>[side, sideSkipped, noMobilityReported, driftMax, pronationMax, stdDev];
}

class ArmAssessment extends Equatable {
  const ArmAssessment({
    required this.symmetry,
    required this.startDelayMs,
    required this.stability,
    required this.score,
    this.left,
    this.right,
    this.moduleSkipped = false,
    this.recommendationMessage = '',
  });

  final double symmetry;
  final int startDelayMs;
  final double stability;
  final double score;
  final ArmSideSummary? left;
  final ArmSideSummary? right;
  final bool moduleSkipped;
  final String recommendationMessage;

  @override
  List<Object?> get props => <Object?>[symmetry, startDelayMs, stability, score, left, right, moduleSkipped, recommendationMessage];
}
