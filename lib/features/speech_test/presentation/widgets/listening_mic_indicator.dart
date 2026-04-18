import 'package:flutter/material.dart';

import '../bloc/speech_test_bloc.dart';

class ListeningMicIndicator extends StatelessWidget {
  const ListeningMicIndicator({
    required this.status,
    required this.audioLevel,
    this.size = 140,
    super.key,
  });

  final SpeechUiStatus status;
  final double audioLevel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: size,
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            _VoiceBars(
              level: status == SpeechUiStatus.recording ? audioLevel : 0.35,
              color: status == SpeechUiStatus.processing ? scheme.outline : scheme.primary,
              maxHeight: size * 0.66,
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: size * 0.36,
              height: size * 0.36,
              decoration: BoxDecoration(
                color: status == SpeechUiStatus.processing ? scheme.surfaceContainerHighest : scheme.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                status == SpeechUiStatus.processing ? Icons.hourglass_bottom_rounded : Icons.graphic_eq_rounded,
                color: status == SpeechUiStatus.processing ? scheme.onSurfaceVariant : Colors.white,
                size: size * 0.16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VoiceBars extends StatelessWidget {
  const _VoiceBars({required this.level, required this.color, required this.maxHeight});

  final double level;
  final Color color;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final double normalizedLevel = level.clamp(0, 1).toDouble();
    final List<double> multipliers = <double>[0.25, 0.38, 0.56, 0.76, 0.95, 1, 0.95, 0.76, 0.56, 0.38, 0.25];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: multipliers.asMap().entries.map((entry) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            tween: Tween<double>(
              begin: 8,
              end: _heightForBar(normalizedLevel, entry.value),
            ),
            builder: (BuildContext context, double height, Widget? child) {
              return Container(
                width: 6,
                height: height,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.25 + (normalizedLevel * 0.75)),
                  borderRadius: BorderRadius.circular(999),
                ),
              );
            },
          ),
        );
      }).toList(),
    );
  }

  double _heightForBar(double level, double multiplier) {
    final double minHeight = 12;
    final double value = minHeight + ((maxHeight - minHeight) * level * multiplier);
    return value.clamp(minHeight, maxHeight).toDouble();
  }
}
