import 'package:equatable/equatable.dart';

class SpeakEvaluation extends Equatable {
  const SpeakEvaluation({
    required this.promptId,
    required this.transcriptSimilarity,
    required this.responseMatched,
    required this.fluencyPenalty,
    required this.intelligibilityPenalty,
    required this.flags,
    required this.wordsAccuracy,
    required this.hasResponse,
  });

  final String promptId;
  final double transcriptSimilarity;
  final bool responseMatched;
  final double fluencyPenalty;
  final double intelligibilityPenalty;
  final List<String> flags;
  final double wordsAccuracy;
  final bool hasResponse;

  @override
  List<Object?> get props => <Object?>[
        promptId,
        transcriptSimilarity,
        responseMatched,
        fluencyPenalty,
        intelligibilityPenalty,
        flags,
        wordsAccuracy,
        hasResponse,
      ];
}
