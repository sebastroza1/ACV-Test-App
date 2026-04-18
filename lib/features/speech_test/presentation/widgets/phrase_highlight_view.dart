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
    final List<_TokenMatch> tokens = _buildMatches(targetText: targetText, spokenText: spokenText);

    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: tokens
            .map((token) => Text(
                  token.original,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: _colorForState(token.state, colors),
                  ),
                ))
            .toList(),
      ),
    );
  }

  List<_TokenMatch> _buildMatches({required String targetText, required String spokenText}) {
    final List<String> targetWords = targetText.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final List<String> spokenWords = spokenText.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();

    int spokenIndex = 0;
    return targetWords.map((String original) {
      final String normalizedTarget = _normalize(original);
      PhraseWordState state = PhraseWordState.neutral;

      while (spokenIndex < spokenWords.length) {
        final String spoken = _normalize(spokenWords[spokenIndex]);
        if (spoken.isEmpty) {
          spokenIndex++;
          continue;
        }
        if (spoken == normalizedTarget) {
          state = PhraseWordState.matched;
          spokenIndex++;
          break;
        }
        if (normalizedTarget.startsWith(spoken) || spoken.startsWith(normalizedTarget)) {
          state = PhraseWordState.partial;
          break;
        }
        spokenIndex++;
      }

      return _TokenMatch(original: original, state: state);
    }).toList();
  }

  String _normalize(String input) {
    return input.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '').trim();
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

class _TokenMatch {
  const _TokenMatch({required this.original, required this.state});

  final String original;
  final PhraseWordState state;
}
