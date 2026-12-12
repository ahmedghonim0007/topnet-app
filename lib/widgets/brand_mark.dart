import 'dart:math' as math;

import 'package:flutter/material.dart';

/// شعار «توب نت»: مربع متدرج، حلقة عدّاد، وبرق في النص. مرسوم بالكود عشان يبقى حاد في أي حجم.
class BrandMark extends StatelessWidget {
  final double size;
  final double radiusFactor;
  const BrandMark({super.key, this.size = 96, this.radiusFactor = 0.235});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * radiusFactor),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF431A8C), Color(0xFF4F46E5), Color(0xFF0EA5E9)],
        ),
      ),
      child: CustomPaint(painter: _MarkPainter()),
    );
  }
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final r = s * 0.30;
    final w = s * 0.082;
    final rect = Rect.fromCircle(center: center, radius: r);

    final faded = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = Colors.white.withOpacity(0.18);
    canvas.drawCircle(center, r, faded);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * 0.795, false, arc);

    final h = r * 1.12;
    final bw = h * 0.50;
    final path = Path()
      ..moveTo(center.dx + bw * 0.16, center.dy - h * 0.52)
      ..lineTo(center.dx - bw * 0.46, center.dy + h * 0.05)
      ..lineTo(center.dx - bw * 0.02, center.dy + h * 0.05)
      ..lineTo(center.dx - bw * 0.20, center.dy + h * 0.52)
      ..lineTo(center.dx + bw * 0.46, center.dy - h * 0.12)
      ..lineTo(center.dx + bw * 0.02, center.dy - h * 0.12)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
