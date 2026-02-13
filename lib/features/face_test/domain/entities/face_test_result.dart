import 'package:equatable/equatable.dart';

class FaceTestResult extends Equatable {
  final double asymmetry;
  final double score;

  const FaceTestResult({required this.asymmetry, required this.score});

  @override
  List<Object?> get props => [asymmetry, score];
}
