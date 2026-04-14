import 'package:equatable/equatable.dart';

enum SpeakPromptType { phrase, personalQuestion }

enum SpeakProfileFieldKey { firstName, lastName, age, birthYear }

class SpeakPrompt extends Equatable {
  const SpeakPrompt({
    required this.id,
    required this.type,
    required this.visibleText,
    required this.expectedAnswer,
    required this.maxDurationSeconds,
    required this.allowRetry,
    this.profileFieldKey,
  });

  final String id;
  final SpeakPromptType type;
  final String visibleText;
  final String expectedAnswer;
  final int maxDurationSeconds;
  final bool allowRetry;
  final SpeakProfileFieldKey? profileFieldKey;

  @override
  List<Object?> get props => <Object?>[
        id,
        type,
        visibleText,
        expectedAnswer,
        maxDurationSeconds,
        allowRetry,
        profileFieldKey,
      ];
}
