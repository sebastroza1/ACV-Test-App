import '../entities/speak_prompt.dart';

class PersonalAnswerValidationService {
  const PersonalAnswerValidationService();

  bool validateByField({
    required SpeakProfileFieldKey field,
    required String expected,
    required String recognized,
  }) {
    return switch (field) {
      SpeakProfileFieldKey.firstName => validateFirstName(expected, recognized),
      SpeakProfileFieldKey.lastName => validateLastName(expected, recognized),
      SpeakProfileFieldKey.age => validateAge(expected, recognized),
      SpeakProfileFieldKey.birthYear => validateBirthYear(expected, recognized),
    };
  }

  bool validateFirstName(String expected, String recognized) =>
      _similarity(_normalize(expected), _normalize(recognized)) >= 0.8;

  bool validateLastName(String expected, String recognized) =>
      _similarity(_normalize(expected), _normalize(recognized)) >= 0.8;

  bool validateAge(String expected, String recognized, {int tolerance = 1}) {
    final int? expectedAge = int.tryParse(expected.trim());
    final int? recognizedAge = _extractFirstNumber(recognized);
    if (expectedAge == null || recognizedAge == null) {
      return false;
    }
    return (expectedAge - recognizedAge).abs() <= tolerance;
  }

  bool validateBirthYear(String expected, String recognized) {
    final int? expectedYear = int.tryParse(expected.trim());
    final int? recognizedYear = _extractFourDigitYear(recognized);
    if (expectedYear == null || recognizedYear == null) {
      return false;
    }
    return expectedYear == recognizedYear;
  }

  double similarity(String a, String b) => _similarity(_normalize(a), _normalize(b));

  int? _extractFirstNumber(String input) {
    final RegExpMatch? match = RegExp(r'\d{1,3}').firstMatch(input);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  int? _extractFourDigitYear(String input) {
    final RegExpMatch? match = RegExp(r'\b(19|20)\d{2}\b').firstMatch(input);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  String _normalize(String input) {
    String normalized = input.toLowerCase().trim();
    const Map<String, String> accents = <String, String>{
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    accents.forEach((String key, String value) => normalized = normalized.replaceAll(key, value));
    return normalized.replaceAll(RegExp(r'\s+'), ' ');
  }

  double _similarity(String a, String b) {
    if (a.isEmpty || b.isEmpty) return 0;
    if (a == b) return 1;
    final int distance = _levenshtein(a, b);
    final int maxLen = a.length > b.length ? a.length : b.length;
    return (1 - (distance / maxLen)).clamp(0, 1).toDouble();
  }

  int _levenshtein(String s, String t) {
    final List<List<int>> matrix = List<List<int>>.generate(
      s.length + 1,
      (int i) => List<int>.filled(t.length + 1, 0),
    );
    for (int i = 0; i <= s.length; i++) {
      matrix[i][0] = i;
    }
    for (int j = 0; j <= t.length; j++) {
      matrix[0][j] = j;
    }
    for (int i = 1; i <= s.length; i++) {
      for (int j = 1; j <= t.length; j++) {
        final int cost = s[i - 1] == t[j - 1] ? 0 : 1;
        matrix[i][j] = <int>[
          matrix[i - 1][j] + 1,
          matrix[i][j - 1] + 1,
          matrix[i - 1][j - 1] + cost,
        ].reduce((int a, int b) => a < b ? a : b);
      }
    }
    return matrix[s.length][t.length];
  }
}
