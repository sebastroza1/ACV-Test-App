import '../entities/speak_prompt.dart';

class ProfileFactMatcher {
  const ProfileFactMatcher();

  bool matches({required SpeakProfileFieldKey field, required String expected, required String recognized}) {
    return switch (field) {
      SpeakProfileFieldKey.firstName => _nameMatch(expected, recognized),
      SpeakProfileFieldKey.lastName => _nameMatch(expected, recognized),
      SpeakProfileFieldKey.age => _matchAge(expected, recognized),
      SpeakProfileFieldKey.birthYear => _matchBirthYear(expected, recognized),
    };
  }

  int? extractPrimaryNumber(String input) {
    final RegExpMatch? match = RegExp(r'\d{1,4}').firstMatch(input);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  double similarity(String a, String b) => _stringSimilarity(_normalize(a), _normalize(b));

  bool _nameMatch(String expected, String recognized) {
    final String a = _normalize(expected);
    final String b = _normalize(recognized);
    if (_stringSimilarity(a, b) >= 0.8) {
      return true;
    }
    return _phoneticCode(a) == _phoneticCode(b);
  }

  bool _matchAge(String expected, String recognized) {
    final int? expectedAge = int.tryParse(expected.trim());
    final int? recognizedAge = extractPrimaryNumber(recognized);
    if (expectedAge == null || recognizedAge == null) {
      return false;
    }
    return (expectedAge - recognizedAge).abs() <= 1;
  }

  bool _matchBirthYear(String expected, String recognized) {
    final int? expectedYear = int.tryParse(expected.trim());
    final RegExpMatch? match = RegExp(r'\b(19|20)\d{2}\b').firstMatch(recognized);
    final int? recognizedYear = match == null ? null : int.tryParse(match.group(0)!);
    return expectedYear != null && recognizedYear != null && expectedYear == recognizedYear;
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
    accents.forEach((String k, String v) => normalized = normalized.replaceAll(k, v));
    return normalized.replaceAll(RegExp(r'[^a-z0-9\s]'), '').replaceAll(RegExp(r'\s+'), ' ');
  }

  String _phoneticCode(String input) {
    if (input.isEmpty) return '';
    final String first = input[0];
    final String tail = input.substring(1).replaceAll(RegExp(r'[aeiouhwy\s]'), '');
    String code = first + tail;
    code = code
        .replaceAll(RegExp(r'[bfpv]'), '1')
        .replaceAll(RegExp(r'[cgjkqsxz]'), '2')
        .replaceAll(RegExp(r'[dt]'), '3')
        .replaceAll('l', '4')
        .replaceAll(RegExp(r'[mn]'), '5')
        .replaceAll('r', '6');
    return code.padRight(4, '0').substring(0, 4);
  }

  double _stringSimilarity(String a, String b) {
    if (a.isEmpty || b.isEmpty) return 0;
    if (a == b) return 1;
    final int distance = _levenshtein(a, b);
    final int maxLen = a.length > b.length ? a.length : b.length;
    return (1 - (distance / maxLen)).clamp(0, 1).toDouble();
  }

  int _levenshtein(String s, String t) {
    final List<List<int>> matrix = List<List<int>>.generate(s.length + 1, (int i) => List<int>.filled(t.length + 1, 0));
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
