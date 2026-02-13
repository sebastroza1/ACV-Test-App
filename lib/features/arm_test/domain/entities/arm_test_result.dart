import 'package:equatable/equatable.dart';

class ArmTestResult extends Equatable {
  final double symmetry;
  final double delayMs;
  final double stability;
  final double score;

  const ArmTestResult({
    required this.symmetry,
    required this.delayMs,
    required this.stability,
    required this.score,
  });

  @override
  List<Object?> get props => [symmetry, delayMs, stability, score];
}
