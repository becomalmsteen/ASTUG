import 'package:flutter/material.dart';

/// Marcador em forma de ônibus visto de cima (alternativa ao ícone Material).
class BusMapMarker extends StatelessWidget {
  const BusMapMarker({
    super.key,
    this.size = 44,
    this.bodyColor = const Color(0xFFFFA726),
    this.windowColor = const Color(0xFF37474F),
  });

  final double size;
  final Color bodyColor;
  final Color windowColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BusPainter(
          bodyColor: bodyColor,
          windowColor: windowColor,
        ),
      ),
    );
  }
}

class _BusPainter extends CustomPainter {
  _BusPainter({required this.bodyColor, required this.windowColor});

  final Color bodyColor;
  final Color windowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.18, w * 0.84, h * 0.58),
      Radius.circular(w * 0.12),
    );
    final paint = Paint()
      ..color = bodyColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rect, paint);

    final stroke = Paint()
      ..color = windowColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.04;
    canvas.drawRRect(rect, stroke);

    final win = Paint()..color = windowColor.withValues(alpha: 0.9);
    final winW = w * 0.14;
    for (var i = 0; i < 4; i++) {
      final left = w * 0.18 + i * (winW + w * 0.04);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, h * 0.28, winW, h * 0.18),
          Radius.circular(w * 0.03),
        ),
        win,
      );
    }

    final axle = Paint()..color = windowColor;
    canvas.drawCircle(Offset(w * 0.28, h * 0.82), w * 0.09, axle);
    canvas.drawCircle(Offset(w * 0.72, h * 0.82), w * 0.09, axle);
    canvas.drawCircle(Offset(w * 0.28, h * 0.82), w * 0.05, Paint()..color = Colors.black45);
    canvas.drawCircle(Offset(w * 0.72, h * 0.82), w * 0.05, Paint()..color = Colors.black45);

    final nose = Path()
      ..moveTo(w * 0.5, h * 0.1)
      ..lineTo(w * 0.62, h * 0.2)
      ..lineTo(w * 0.38, h * 0.2)
      ..close();
    canvas.drawPath(
      nose,
      Paint()..color = Color.lerp(bodyColor, Colors.black, 0.12)!,
    );
  }

  @override
  bool shouldRepaint(covariant _BusPainter oldDelegate) =>
      oldDelegate.bodyColor != bodyColor || oldDelegate.windowColor != windowColor;
}
