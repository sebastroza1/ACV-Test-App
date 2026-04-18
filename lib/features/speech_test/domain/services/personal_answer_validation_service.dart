import '../entities/speak_prompt.dart';
import 'profile_fact_matcher.dart';

class PersonalAnswerValidationService {
  const PersonalAnswerValidationService({ProfileFactMatcher? matcher}) : _matcher = matcher ?? const ProfileFactMatcher();

  final ProfileFactMatcher _matcher;

  bool validateByField({
    required SpeakProfileFieldKey field,
    required String expected,
    required String recognized,
  }) {
    return _matcher.matches(field: field, expected: expected, recognized: recognized);
  }

  bool validateFirstName(String expected, String recognized) => _matcher.matches(field: SpeakProfileFieldKey.firstName, expected: expected, recognized: recognized);

  bool validateLastName(String expected, String recognized) => _matcher.matches(field: SpeakProfileFieldKey.lastName, expected: expected, recognized: recognized);

  bool validateAge(String expected, String recognized, {int tolerance = 1}) {
    final bool baseMatch = _matcher.matches(field: SpeakProfileFieldKey.age, expected: expected, recognized: recognized);
    if (baseMatch || tolerance <= 1) {
      return baseMatch;
    }
    final int? expectedAge = int.tryParse(expected.trim());
    final int? recognizedAge = _matcher.extractPrimaryNumber(recognized);
    if (expectedAge == null || recognizedAge == null) {
      return false;
    }
    return (expectedAge - recognizedAge).abs() <= tolerance;
  }

  bool validateBirthYear(String expected, String recognized) =>
      _matcher.matches(field: SpeakProfileFieldKey.birthYear, expected: expected, recognized: recognized);

  double similarity(String a, String b) => _matcher.similarity(a, b);
}
