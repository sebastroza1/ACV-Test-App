import 'package:equatable/equatable.dart';

class FastResult extends Equatable {
  final double totalScore;
  final String category;
  final List<String> warnings;

  const FastResult({required this.totalScore, required this.category, required this.warnings});

  @override
  List<Object?> get props => [totalScore, category, warnings];
}
