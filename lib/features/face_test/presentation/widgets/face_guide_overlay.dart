import 'package:flutter/material.dart';

class FaceGuideOverlay extends StatelessWidget {
  const FaceGuideOverlay({required this.isInsideGuide, super.key});

  final bool isInsideGuide;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GuidePainter(isInsideGuide: isInsideGuide),
      child: const SizedBox.expand(),
    );
  }
}

class _GuidePainter extends CustomPainter {
  const _GuidePainter({required this.isInsideGuide});

  final bool isInsideGuide;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint overlay = Paint()..color = Colors.black.withOpacity(0.35);
    canvas.drawRect(Offset.zero & size, overlay);

    final Rect oval = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width * 0.65,
      height: size.height * 0.6,
    );

    final Path path = Path()
      ..addRect(Offset.zero & size)
      ..addOval(oval)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, Paint()..color = Colors.black.withOpacity(0.45));

    canvas.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = isInsideGuide ? Colors.greenAccent : Colors.orangeAccent,
    );
  }

  @override
  bool shouldRepaint(covariant _GuidePainter oldDelegate) =>
      oldDelegate.isInsideGuide != isInsideGuide;
}
