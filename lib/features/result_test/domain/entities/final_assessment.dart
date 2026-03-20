import 'package:equatable/equatable.dart';

class FinalAssessment extends Equatable {
  const FinalAssessment({
    required this.finalScore,
    required this.category,
    required this.recommendationKey,
  });

  final double finalScore;
  final String category;
  final String recommendationKey;

  @override
  List<Object?> get props => <Object?>[finalScore, category, recommendationKey];
}
