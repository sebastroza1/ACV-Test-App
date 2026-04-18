import 'dart:math';

import 'package:flutter/material.dart';

class RecordingVisualizer extends StatelessWidget {
  const RecordingVisualizer({required this.level, super.key});

  final double level;

  @override
  Widget build(BuildContext context) {
    final Color color = Theme.of(context).colorScheme.primary;
    final double normalized = level.clamp(0, 1).toDouble();
    final List<double> bars = <double>[0.45, 0.62, 0.82, 1, 0.82, 0.62, 0.45];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 280, minHeight: 130),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: color.withValues(alpha: 0.08 + (normalized * 0.1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: bars
            .map((double multiplier) => _Bar(
                  color: color,
                  height: _barHeight(level: normalized, multiplier: multiplier),
                  alpha: 0.35 + (normalized * 0.65),
                ))
            .toList(),
      ),
    );
  }

  double _barHeight({required double level, required double multiplier}) {
    const double minHeight = 24;
    const double maxHeight = 100;
    final double computed = minHeight + ((maxHeight - minHeight) * level * multiplier);
    return min(maxHeight, max(minHeight, computed));
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.color, required this.height, required this.alpha});

  final Color color;
  final double height;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        tween: Tween<double>(begin: 24, end: height),
        builder: (BuildContext context, double value, Widget? child) {
          return Container(
            width: 14,
            height: value,
            decoration: BoxDecoration(
              color: color.withValues(alpha: alpha),
              borderRadius: BorderRadius.circular(999),
            ),
          );
        },
      ),
    );
  }
}
