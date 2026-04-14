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
    if (match != null) {
      return int.tryParse(match.group(0)!);
    }
    return _parseNumberWord(_normalize(input));
  }

  int? _extractFourDigitYear(String input) {
    final RegExpMatch? match = RegExp(r'\b(19|20)\d{2}\b').firstMatch(input);
    return match == null ? null : int.tryParse(match.group(0)!);
  }


  int? _parseNumberWord(String value) {
    final List<String> parts = value.split(RegExp(r'\s+')).where((String e) => e.isNotEmpty).toList();
    if (parts.isEmpty) {
      return null;
    }

    const Map<String, int> numbers = <String, int>{
      'zero': 0,
      'one': 1,
      'two': 2,
      'three': 3,
      'four': 4,
      'five': 5,
      'six': 6,
      'seven': 7,
      'eight': 8,
      'nine': 9,
      'ten': 10,
      'eleven': 11,
      'twelve': 12,
      'thirteen': 13,
      'fourteen': 14,
      'fifteen': 15,
      'sixteen': 16,
      'seventeen': 17,
      'eighteen': 18,
      'nineteen': 19,
      'twenty': 20,
      'thirty': 30,
      'forty': 40,
      'fifty': 50,
      'sixty': 60,
      'seventy': 70,
      'eighty': 80,
      'ninety': 90,
      'cien': 100,
      'ciento': 100,
      'uno': 1,
      'dos': 2,
      'tres': 3,
      'cuatro': 4,
      'cinco': 5,
      'seis': 6,
      'siete': 7,
      'ocho': 8,
      'nueve': 9,
      'diez': 10,
      'once': 11,
      'doce': 12,
      'trece': 13,
      'catorce': 14,
      'quince': 15,
      'dieciseis': 16,
      'diecisiete': 17,
      'dieciocho': 18,
      'diecinueve': 19,
      'veinte': 20,
      'treinta': 30,
      'cuarenta': 40,
      'cincuenta': 50,
      'sesenta': 60,
      'setenta': 70,
      'ochenta': 80,
      'noventa': 90,
    };

    int total = 0;
    for (final String part in parts) {
      final String token = part.replaceAll('-', '');
      final int? valueToken = numbers[token];
      if (valueToken == null) {
        continue;
      }
      total += valueToken;
    }
    return total == 0 ? null : total;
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
