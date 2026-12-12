import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hasatelnet/theme.dart';
import 'package:hasatelnet/widgets/brand_mark.dart';

/// شاشة الافتتاح: موشن باسم «توب نت» حوالي ٩ ثواني، وبعدها الدخول.
class SplashScreen extends StatefulWidget {
  final VoidCallback onDone;
  final Duration duration;
  /// لتصوير الشاشة في وضع العرض بس: يثبت الأنيميشن عند نسبة معينة.
  final double? startAt;
  const SplashScreen({
    super.key,
    required this.onDone,
    this.duration = const Duration(seconds: 9),
    this.startAt,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onDone();
      });
    final at = widget.startAt;
    if (at != null) {
      _c.value = at.clamp(0.0, 1.0);
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _interval(double begin, double end, {Curve curve = Curves.easeOutCubic}) =>
      CurvedAnimation(parent: _c, curve: Interval(begin, end, curve: curve));

  @override
  Widget build(BuildContext context) {
    final logoIn = _interval(0.02, 0.26);
    final nameIn = _interval(0.16, 0.40);
    final taglineIn = _interval(0.34, 0.56);
    final footerIn = _interval(0.55, 0.75);

    return Scaffold(
      backgroundColor: const Color(0xFF070B16),
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          return Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [Color(0xFF0A0F1E), Color(0xFF171041), Color(0xFF06131F)],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -140 + math.sin(t * math.pi * 2) * 26,
                right: -120 + math.cos(t * math.pi * 2) * 34,
                child: _Orb(color: const Color(0xFF7C3AED), size: 360, opacity: 0.34),
              ),
              Positioned(
                bottom: -160 + math.cos(t * math.pi * 2) * 30,
                left: -140 + math.sin(t * math.pi * 2) * 26,
                child: _Orb(color: const Color(0xFF22D3EE), size: 340, opacity: 0.26),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: Opacity(
                        opacity: footerIn.value.clamp(0.0, 1.0) * 0.9,
                        child: TextButton(
                          onPressed: widget.onDone,
                          child: const Text('تخطي',
                              style: TextStyle(fontFamily: 'Almarai', color: AppColors.textSecondary)),
                        ),
                      ),
                    ),
                    const Spacer(flex: 3),
                    Opacity(
                      opacity: logoIn.value.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.72 + 0.28 * logoIn.value,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(34),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.violet.withOpacity(0.45),
                                blurRadius: 46,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: const BrandMark(size: 132, radiusFactor: 0.26),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Opacity(
                      opacity: nameIn.value.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, 18 * (1 - nameIn.value)),
                        child: Text(
                          'توب نت',
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: 'Almarai',
                            fontSize: 52,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: 2 + 6 * (1 - nameIn.value),
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Opacity(
                      opacity: taglineIn.value.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, 12 * (1 - taglineIn.value)),
                        child: const Text(
                          'حصتك من النت… واضحة',
                          style: TextStyle(
                            fontFamily: 'Almarai',
                            fontSize: 17,
                            color: Color(0xFFB9C6DB),
                          ),
                        ),
                      ),
                    ),
                    const Spacer(flex: 2),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 64),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(
                          height: 3,
                          child: LinearProgressIndicator(
                            value: t,
                            backgroundColor: Colors.white.withOpacity(0.08),
                            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.cyan),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Opacity(
                      opacity: footerIn.value.clamp(0.0, 1.0) * 0.85,
                      child: const Text(
                        'إدارة نت البيت · شغال من غير إنترنت',
                        style: TextStyle(
                            fontFamily: 'Almarai', fontSize: 12, color: Color(0xFF7F8CA3)),
                      ),
                    ),
                    const Spacer(flex: 1),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  final Color color;
  final double size;
  final double opacity;
  const _Orb({required this.color, required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color.withOpacity(opacity), color.withOpacity(0)]),
      ),
    );
  }
}
