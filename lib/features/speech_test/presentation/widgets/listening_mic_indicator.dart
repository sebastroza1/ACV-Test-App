import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../bloc/speech_test_bloc.dart';

class ListeningMicIndicator extends StatelessWidget {
  const ListeningMicIndicator({required this.status, required this.audioLevel, super.key});

  final SpeechUiStatus status;
  final double audioLevel;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    if (status == SpeechUiStatus.processing) {
      return const SizedBox(
        height: 108,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (status == SpeechUiStatus.success) {
      return SizedBox(
        height: 108,
        child: Center(
          child: Icon(Icons.check_circle_rounded, size: 52, color: scheme.primary),
        ),
      );
    }

    if (status == SpeechUiStatus.error) {
      return SizedBox(
        height: 108,
        child: Center(
          child: Icon(Icons.error_outline_rounded, size: 52, color: scheme.error),
        ),
      );
    }

    final bool isRecording = status == SpeechUiStatus.recording;
    return SizedBox(
      height: 120,
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            _VoiceBars(level: isRecording ? audioLevel : 0, color: scheme.primary),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: scheme.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.mic_rounded, color: Colors.white, size: 34),
            ),
          ],
        ),
      ),
    );
  }
}

class _VoiceBars extends StatelessWidget {
  const _VoiceBars({required this.level, required this.color});

  final double level;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double normalizedLevel = level.clamp(0, 1).toDouble();
    final List<double> multipliers = <double>[0.35, 0.55, 0.8, 1, 0.8, 0.55, 0.35];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: multipliers.asMap().entries.map((entry) {
        final int i = entry.key;
        final double phaseOffset = i * 0.45;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            tween: Tween<double>(
              begin: 8,
              end: _heightForBar(normalizedLevel, entry.value, phaseOffset),
            ),
            builder: (BuildContext context, double height, Widget? child) {
              return Container(
                width: 5,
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

  double _heightForBar(double level, double multiplier, double phaseOffset) {
    final double minHeight = 8;
    final double maxHeight = 46;
    final double wave = 0.85 + (0.15 * math.sin((DateTime.now().microsecondsSinceEpoch / 180000) + phaseOffset));
    final double value = minHeight + ((maxHeight - minHeight) * level * multiplier * wave);
    return value.clamp(minHeight, maxHeight).toDouble();
  }
}
