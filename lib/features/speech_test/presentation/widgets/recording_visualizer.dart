import 'dart:math';

import 'package:flutter/material.dart';

class RecordingVisualizer extends StatelessWidget {
  const RecordingVisualizer({required this.level, super.key});

  final double level;

  @override
  Widget build(BuildContext context) {
    final Color color = Theme.of(context).colorScheme.primary;
    final double normalized = level.clamp(0, 1).toDouble();
    final List<double> bars = <double>[0.36, 0.5, 0.68, 0.85, 1, 0.85, 0.68, 0.5, 0.36];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 360, minHeight: 188),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(36),
        gradient: LinearGradient(
          colors: <Color>[
            color.withValues(alpha: 0.22 + (normalized * 0.1)),
            color.withValues(alpha: 0.08 + (normalized * 0.1)),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: bars
                .map(
                  (double multiplier) => _Bar(
                    color: color,
                    height: _barHeight(level: normalized, multiplier: multiplier),
                    alpha: 0.4 + (normalized * 0.6),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          Container(
            height: 8,
            width: 220,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: (0.12 + (normalized * 0.88)).clamp(0, 1).toDouble(),
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _barHeight({required double level, required double multiplier}) {
    const double minHeight = 32;
    const double maxHeight = 136;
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
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        tween: Tween<double>(begin: 32, end: height),
        builder: (BuildContext context, double value, Widget? child) {
          return Container(
            width: 16,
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
