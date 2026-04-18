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
    final bool isRecording = status == SpeechUiStatus.recording;
    final bool isProcessing = status == SpeechUiStatus.processing;
    final bool isSuccess = status == SpeechUiStatus.success;
    final bool isError = status == SpeechUiStatus.error;

    return SizedBox(
      height: size,
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: isSuccess
              ? Icon(Icons.check_circle_rounded, key: const ValueKey<String>('success'), size: size * 0.36, color: Colors.green.shade600)
              : isError
                  ? Icon(Icons.error_rounded, key: const ValueKey<String>('error'), size: size * 0.36, color: scheme.error)
                  : _VoiceBars(
                      key: ValueKey<String>(isRecording ? 'recording' : 'processing'),
                      level: isRecording ? audioLevel : 0.26,
                      color: isProcessing ? scheme.outline : scheme.primary,
                      maxHeight: size * 0.8,
                    ),
        ),
      ),
    );
  }
}

class _VoiceBars extends StatelessWidget {
  const _VoiceBars({required this.level, required this.color, required this.maxHeight, super.key});

  final double level;
  final Color color;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final double normalizedLevel = level.clamp(0, 1).toDouble();
    final List<double> multipliers = <double>[0.2, 0.3, 0.42, 0.58, 0.75, 0.9, 1, 0.9, 0.75, 0.58, 0.42, 0.3, 0.2];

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
                width: 7,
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
