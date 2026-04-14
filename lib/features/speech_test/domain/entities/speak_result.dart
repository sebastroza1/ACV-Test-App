import 'package:equatable/equatable.dart';

import 'speak_evaluation.dart';
import 'speak_score.dart';

class SpeakResult extends Equatable {
  const SpeakResult({
    required this.score,
    required this.riskLabel,
    required this.summary,
    required this.evaluations,
    required this.flags,
  });

  final SpeakScore score;
  final String riskLabel;
  final String summary;
  final List<SpeakEvaluation> evaluations;
  final List<String> flags;

  @override
  List<Object?> get props => <Object?>[score, riskLabel, summary, evaluations, flags];
}
