import 'package:equatable/equatable.dart';

enum ProfileRiskLevel { low, medium, high, veryHigh }

enum ProfileRiskColor { green, yellow, orange, red }

class RiskContribution extends Equatable {
  const RiskContribution({
    required this.factorKey,
    required this.points,
  });

  final String factorKey;
  final int points;

  @override
  List<Object?> get props => <Object?>[factorKey, points];
}

class ProfileRiskAssessment extends Equatable {
  const ProfileRiskAssessment({
    required this.score,
    required this.level,
    required this.color,
    required this.topContributors,
  });

  final int score;
  final ProfileRiskLevel level;
  final ProfileRiskColor color;
  final List<RiskContribution> topContributors;

  bool get hasHighProfileRisk =>
      level == ProfileRiskLevel.high || level == ProfileRiskLevel.veryHigh;

  @override
  List<Object?> get props => <Object?>[score, level, color, topContributors];
}
