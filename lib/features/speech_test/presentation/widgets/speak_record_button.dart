import 'package:flutter/material.dart';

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
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      child: visible
          ? GestureDetector(
              key: const ValueKey<String>('speak_mic_button'),
              onTap: onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primary,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: primary.withValues(alpha: 0.28),
                      blurRadius: 24,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: const Icon(Icons.mic_rounded, size: 56, color: Colors.white),
              ),
            )
          : const SizedBox(key: ValueKey<String>('speak_mic_button_hidden'), height: 110),
    );
  }
}
