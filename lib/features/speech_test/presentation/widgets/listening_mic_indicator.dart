import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../bloc/speech_test_bloc.dart';

class ListeningMicIndicator extends StatefulWidget {
  const ListeningMicIndicator({required this.status, super.key});

  final SpeechUiStatus status;

  @override
  State<ListeningMicIndicator> createState() => _ListeningMicIndicatorState();
}

class _ListeningMicIndicatorState extends State<ListeningMicIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant ListeningMicIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (widget.status == SpeechUiStatus.recording) {
      _controller.repeat();
      return;
    }
    _controller.stop();
    _controller.reset();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    if (widget.status == SpeechUiStatus.processing) {
      return const SizedBox(
        height: 108,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (widget.status == SpeechUiStatus.success) {
      return SizedBox(
        height: 108,
        child: Center(
          child: Icon(Icons.check_circle_rounded, size: 52, color: scheme.primary),
        ),
      );
    }

    if (widget.status == SpeechUiStatus.error) {
      return SizedBox(
        height: 108,
        child: Center(
          child: Icon(Icons.error_outline_rounded, size: 52, color: scheme.error),
        ),
      );
    }

    return SizedBox(
      height: 120,
      child: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (BuildContext context, Widget? child) {
            final double t = _controller.value;
            final double waveA = 1 + (t * 0.35);
            final double waveB = 1 + (((t + 0.45) % 1) * 0.35);
            final double glowOpacity = widget.status == SpeechUiStatus.recording
                ? (0.18 + (0.12 * math.sin(t * math.pi * 2))).clamp(0.08, 0.32)
                : 0.08;

            return Stack(
              alignment: Alignment.center,
              children: <Widget>[
                _PulseRing(scale: waveA, opacity: widget.status == SpeechUiStatus.recording ? (1 - t) * 0.45 : 0),
                _PulseRing(
                  scale: waveB,
                  opacity: widget.status == SpeechUiStatus.recording ? (1 - ((t + 0.45) % 1)) * 0.35 : 0,
                ),
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: glowOpacity),
                    shape: BoxShape.circle,
                  ),
                ),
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
            );
          },
        ),
      ),
    );
  }
}

class _PulseRing extends StatelessWidget {
  const _PulseRing({required this.scale, required this.opacity});

  final double scale;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    if (opacity <= 0) {
      return const SizedBox.shrink();
    }
    final Color color = Theme.of(context).colorScheme.primary.withValues(alpha: opacity);
    return Transform.scale(
      scale: scale,
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 3),
        ),
      ),
    );
  }
}
