import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SpeakRecordButton extends StatelessWidget {
  const SpeakRecordButton({
    required this.onTap,
    required this.visible,
    super.key,
  });

  final VoidCallback onTap;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeInCubic,
      child: visible
          ? TweenAnimationBuilder<double>(
              key: const ValueKey<String>('speak_mic_button'),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              tween: Tween<double>(begin: 0.94, end: 1),
              builder: (BuildContext context, double scale, Widget? child) {
                return Transform.scale(scale: scale, child: child);
              },
              child: Material(
                color: Colors.transparent,
                child: InkResponse(
                  radius: 72,
                  splashColor: primary.withValues(alpha: 0.2),
                  highlightColor: primary.withValues(alpha: 0.1),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onTap();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 122,
                    height: 122,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          primary,
                          primary.withValues(alpha: 0.82),
                        ],
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: primary.withValues(alpha: 0.32),
                          blurRadius: 30,
                          spreadRadius: 7,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.mic_rounded, size: 58, color: Colors.white),
                  ),
                ),
              ),
            )
          : const SizedBox(
              key: ValueKey<String>('speak_mic_button_hidden'),
              height: 122,
            ),
    );
  }
}
