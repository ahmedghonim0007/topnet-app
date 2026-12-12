import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hasatelnet/format.dart';
import 'package:hasatelnet/theme.dart';

/// دايرة النسبة اللي في الرئيسية: نسبة المستهلك من إجمالي الباقة.
class QuotaGauge extends StatelessWidget {
  final double value; // 0..1
  final String centerLabel;
  final String centerValue;
  final String caption;
  final double size;
  final bool animate;

  const QuotaGauge({
    super.key,
    required this.value,
    required this.centerValue,
    required this.centerLabel,
    this.caption = '',
    this.size = 240,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: animate ? const Duration(milliseconds: 900) : Duration.zero,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _GaugePainter(value: v),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(centerValue,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontFamily: 'Almarai',
                        fontSize: size * 0.19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        height: 1.1,
                      )),
                  const SizedBox(height: 2),
                  Text(centerLabel,
                      style: TextStyle(
                        fontFamily: 'Almarai',
                        fontSize: size * 0.058,
                        color: AppColors.textSecondary,
                      )),
                  if (caption.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(caption,
                          style: TextStyle(
                            fontFamily: 'Almarai',
                            fontSize: size * 0.05,
                            color: AppColors.cyan,
                          )),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double value;
  _GaugePainter({required this.value});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 14;
    final stroke = size.width * 0.075;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.surfaceHigh;
    canvas.drawCircle(center, radius, bg);

    if (value <= 0.001) return;

    final sweep = 2 * math.pi * value;
    final gradient = SweepGradient(
      startAngle: -math.pi / 2,
      endAngle: -math.pi / 2 + 2 * math.pi,
      colors: const [AppColors.violet, AppColors.cyan, AppColors.teal],
      stops: const [0.0, 0.6, 1.0],
      transform: const GradientRotation(-math.pi / 2),
    ).createShader(rect);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = gradient;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, arc);

    final dotAngle = -math.pi / 2 + sweep;
    final dot = Offset(center.dx + radius * math.cos(dotAngle), center.dy + radius * math.sin(dotAngle));
    canvas.drawCircle(dot, stroke * 0.34, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) => oldDelegate.value != value;
}

/// شريط نسبة بسيط للاستهلاك.
class UsageBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  const UsageBar({super.key, required this.value, this.color = AppColors.cyan, this.height = 8});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: height,
        backgroundColor: AppColors.surfaceHigh,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}

String gaugeCaption(int used, int total) {
  if (total <= 0) return 'مفيش باقة متحددة';
  return '${fmtBytes(used)} من ${fmtGb(total)} جيجا';
}
