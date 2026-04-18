import 'package:flutter/material.dart';

class SpeakActionHeader extends StatelessWidget {
  const SpeakActionHeader({
    required this.progressText,
    required this.progressValue,
    required this.onSkip,
    required this.skipText,
    super.key,
  });

  final String progressText;
  final double progressValue;
  final VoidCallback onSkip;
  final String skipText;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                progressText,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(onPressed: onSkip, child: Text(skipText)),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(value: progressValue.clamp(0, 1).toDouble()),
      ],
    );
  }
}
