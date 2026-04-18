import 'dart:math';

import 'package:flutter/material.dart';

enum PhraseWordState { neutral, partial, matched }

class PhraseHighlightView extends StatelessWidget {
  const PhraseHighlightView({
    required this.targetText,
    required this.spokenText,
    super.key,
  });

  final String targetText;
  final String spokenText;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final List<_TokenMatch> matches = _PhraseMatcher.match(targetText: targetText, spokenText: spokenText);

    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: matches
            .map(
              (_TokenMatch token) => Text(
                token.original,
                style: theme.textTheme.headlineSmall?.copyWith(
                  height: 1.28,
                  fontWeight: FontWeight.w700,
                  color: _colorForState(token.state, colors),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Color _colorForState(PhraseWordState state, ColorScheme colors) {
    switch (state) {
      case PhraseWordState.matched:
        return const Color(0xFF58CC02);
      case PhraseWordState.partial:
        return const Color(0xFFE8A648);
      case PhraseWordState.neutral:
        return colors.onSurface;
    }
  }
}

class _PhraseMatcher {
  static List<_TokenMatch> match({required String targetText, required String spokenText}) {
    final List<_WordToken> target = _tokenize(targetText);
    final List<_WordToken> spoken = _dedupeConsecutive(_tokenize(spokenText));

    final Set<int> exactTargetIndices = _longestCommonSubsequenceTargets(target, spoken);
    final List<_TokenMatch> result = List<_TokenMatch>.generate(
      target.length,
      (int index) => _TokenMatch(
        original: target[index].original,
        state: exactTargetIndices.contains(index) ? PhraseWordState.matched : PhraseWordState.neutral,
      ),
    );

    if (spoken.isEmpty || target.isEmpty) {
      return result;
    }

    final int? partialIndex = _findPartialCandidate(target: target, spoken: spoken, exactTargetIndices: exactTargetIndices);
    if (partialIndex != null && result[partialIndex].state == PhraseWordState.neutral) {
      result[partialIndex] = _TokenMatch(original: result[partialIndex].original, state: PhraseWordState.partial);
    }

    return result;
  }

  static List<_WordToken> _tokenize(String text) {
    return text
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .map((String word) {
          final String normalized = word.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '').trim();
          return _WordToken(original: word, normalized: normalized);
        })
        .where((token) => token.normalized.isNotEmpty)
        .toList();
  }

  static List<_WordToken> _dedupeConsecutive(List<_WordToken> tokens) {
    if (tokens.isEmpty) return tokens;
    final List<_WordToken> deduped = <_WordToken>[tokens.first];
    for (int i = 1; i < tokens.length; i++) {
      if (tokens[i].normalized != tokens[i - 1].normalized) {
        deduped.add(tokens[i]);
      }
    }
    return deduped;
  }

  static Set<int> _longestCommonSubsequenceTargets(List<_WordToken> target, List<_WordToken> spoken) {
    final int m = target.length;
    final int n = spoken.length;
    final List<List<int>> dp = List<List<int>>.generate(
      m + 1,
      (_) => List<int>.filled(n + 1, 0),
    );

    for (int i = 1; i <= m; i++) {
      for (int j = 1; j <= n; j++) {
        if (target[i - 1].normalized == spoken[j - 1].normalized) {
          dp[i][j] = dp[i - 1][j - 1] + 1;
        } else {
          dp[i][j] = max(dp[i - 1][j], dp[i][j - 1]);
        }
      }
    }

    final Set<int> indices = <int>{};
    int i = m;
    int j = n;
    while (i > 0 && j > 0) {
      if (target[i - 1].normalized == spoken[j - 1].normalized) {
        indices.add(i - 1);
        i--;
        j--;
      } else if (dp[i - 1][j] >= dp[i][j - 1]) {
        i--;
      } else {
        j--;
      }
    }

    return indices;
  }

  static int? _findPartialCandidate({
    required List<_WordToken> target,
    required List<_WordToken> spoken,
    required Set<int> exactTargetIndices,
  }) {
    if (spoken.isEmpty) {
      return null;
    }

    final String lastSpoken = spoken.last.normalized;
    if (lastSpoken.isEmpty) {
      return null;
    }

    for (int i = 0; i < target.length; i++) {
      if (exactTargetIndices.contains(i)) {
        continue;
      }
      if (_isPartialMatch(target[i].normalized, lastSpoken)) {
        return i;
      }
    }
    return null;
  }

  static bool _isPartialMatch(String target, String spoken) {
    if (target == spoken) {
      return false;
    }
    if (target.length < 3 || spoken.length < 2) {
      return false;
    }
    if (target.startsWith(spoken) && spoken.length >= max(2, (target.length * 0.45).floor())) {
      return true;
    }

    final int distance = _levenshtein(target, spoken);
    final int longest = max(target.length, spoken.length);
    return distance <= 1 && longest >= 5;
  }

  static int _levenshtein(String a, String b) {
    final List<int> prev = List<int>.generate(b.length + 1, (int index) => index);
    final List<int> curr = List<int>.filled(b.length + 1, 0);

    for (int i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final int cost = a[i - 1] == b[j - 1] ? 0 : 1;
        curr[j] = min(
          min(curr[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      for (int j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }

    return prev[b.length];
  }
}

class _WordToken {
  const _WordToken({required this.original, required this.normalized});

  final String original;
  final String normalized;
}

class _TokenMatch {
  const _TokenMatch({required this.original, required this.state});

  final String original;
  final PhraseWordState state;
}
