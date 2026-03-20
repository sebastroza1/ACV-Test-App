import 'package:equatable/equatable.dart';

class ArmAssessment extends Equatable {
  const ArmAssessment({
    required this.symmetry,
    required this.startDelayMs,
    required this.stability,
    required this.score,
  });

  final double symmetry;
  final int startDelayMs;
  final double stability;
  final double score;

  @override
  List<Object?> get props => <Object?>[symmetry, startDelayMs, stability, score];
}
