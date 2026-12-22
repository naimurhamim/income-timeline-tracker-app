import 'package:flutter/material.dart';

/// Pure-Dart custom painter for the Privacy Mode eye toggle so it works
/// inside Shorebird OTA patches without adding unbundled Material font glyphs.
class PrivacyEyeIcon extends StatelessWidget {
  const PrivacyEyeIcon({
    super.key,
    required this.hidden,
    required this.color,
    this.size = 18,
  });

  final bool hidden;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _PrivacyEyePainter(hidden: hidden, color: color),
    );
  }
}

class _PrivacyEyePainter extends CustomPainter {
  const _PrivacyEyePainter({required this.hidden, required this.color});

  final bool hidden;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.shortestSide * 0.11).clamp(1.5, 2.4)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(w * 0.10, h * 0.50)
      ..quadraticBezierTo(w * 0.50, h * 0.14, w * 0.90, h * 0.50)
      ..quadraticBezierTo(w * 0.50, h * 0.86, w * 0.10, h * 0.50);
    canvas.drawPath(path, stroke);

    final pupilRadius = size.shortestSide * 0.14;
    if (hidden) {
      canvas.drawCircle(Offset(w * 0.50, h * 0.50), pupilRadius, stroke);
      canvas.drawLine(
        Offset(w * 0.18, h * 0.82),
        Offset(w * 0.82, h * 0.18),
        stroke,
      );
    } else {
      final fill = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(w * 0.50, h * 0.50), pupilRadius * 1.15, fill);
    }
  }

  @override
  bool shouldRepaint(covariant _PrivacyEyePainter oldDelegate) {
    return oldDelegate.hidden != hidden || oldDelegate.color != color;
  }
}
