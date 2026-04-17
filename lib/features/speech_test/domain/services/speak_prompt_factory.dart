import '../../../user_profile/domain/entities/user_profile.dart';
import '../entities/speak_prompt.dart';

class SpeakPromptFactory {
  const SpeakPromptFactory();

  List<SpeakPrompt> build({required UserProfile? profile, required String localeTag}) {
    final bool isEnglish = localeTag == 'en-US';

    final List<SpeakPrompt> prompts = <SpeakPrompt>[
      SpeakPrompt(
        id: 'phrase_1',
        type: SpeakPromptType.phrase,
        visibleText: 'speak_phrase_visible_1',
        expectedAnswer: isEnglish ? 'My voice is clear today' : 'Mi voz es clara hoy',
        questionPromptKey: 'speak_prompt_repeat_phrase',
        maxDurationSeconds: 6,
        allowRetry: true,
      ),
      SpeakPrompt(
        id: 'phrase_2',
        type: SpeakPromptType.phrase,
        visibleText: 'speak_phrase_visible_2',
        expectedAnswer: isEnglish ? 'I can repeat this phrase' : 'Puedo repetir esta frase',
        questionPromptKey: 'speak_prompt_repeat_phrase',
        maxDurationSeconds: 6,
        allowRetry: true,
      ),
    ];

    if (profile == null) {
      return prompts;
    }

    if (profile.firstName.trim().isNotEmpty) {
      prompts.add(
        SpeakPrompt(
          id: 'question_first_name',
          type: SpeakPromptType.personalQuestion,
          visibleText: 'speak_question_first_name',
          expectedAnswer: profile.firstName,
          profileFieldKey: SpeakProfileFieldKey.firstName,
          questionPromptKey: 'speak_prompt_personal_question',
          maxDurationSeconds: 6,
          allowRetry: true,
        ),
      );
    }
    if (profile.lastName.trim().isNotEmpty) {
      prompts.add(
        SpeakPrompt(
          id: 'question_last_name',
          type: SpeakPromptType.personalQuestion,
          visibleText: 'speak_question_last_name',
          expectedAnswer: profile.lastName,
          profileFieldKey: SpeakProfileFieldKey.lastName,
          questionPromptKey: 'speak_prompt_personal_question',
          maxDurationSeconds: 6,
          allowRetry: true,
        ),
      );
    }
    if (profile.age != null) {
      prompts.add(
        SpeakPrompt(
          id: 'question_age',
          type: SpeakPromptType.personalQuestion,
          visibleText: 'speak_question_age',
          expectedAnswer: '${profile.age}',
          profileFieldKey: SpeakProfileFieldKey.age,
          questionPromptKey: 'speak_prompt_personal_question',
          maxDurationSeconds: 6,
          allowRetry: true,
        ),
      );
    }
    prompts.add(
      SpeakPrompt(
        id: 'question_birth_year',
        type: SpeakPromptType.personalQuestion,
        visibleText: 'speak_question_birth_year',
        expectedAnswer: '${profile.birthDate.year}',
        profileFieldKey: SpeakProfileFieldKey.birthYear,
        questionPromptKey: 'speak_prompt_personal_question',
        maxDurationSeconds: 6,
        allowRetry: true,
      ),
    );

    return prompts;
  }
}
