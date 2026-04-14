import 'package:equatable/equatable.dart';

class SpeakScore extends Equatable {
  const SpeakScore({
    required this.phraseRepetitionScore,
    required this.personalResponseScore,
    required this.fluencyScore,
    required this.intelligibilityScore,
    required this.finalScore,
  });

  final double phraseRepetitionScore;
  final double personalResponseScore;
  final double fluencyScore;
  final double intelligibilityScore;
  final double finalScore;

  @override
  List<Object?> get props => <Object?>[
        phraseRepetitionScore,
        personalResponseScore,
        fluencyScore,
        intelligibilityScore,
        finalScore,
      ];
}
