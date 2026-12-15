import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Animated Xmas Snow falling background with festive Xmas Eve glow for
/// the web QR Code Studio screen.
class QrXmasSnowBackground extends StatefulWidget {
  const QrXmasSnowBackground({
    super.key,
    required this.isDark,
    required this.child,
  });

  final bool isDark;
  final Widget child;

  static const Color darkBg = Color(0xFF071412);
  static const Color lightBg = Color(0xFFF3F8FA);
  static const Color festiveAccent = Color(0xFFEF4444);
  static const Color festiveSecondary = Color(0xFF10B981);

  @override
  State<QrXmasSnowBackground> createState() => _QrXmasSnowBackgroundState();
}

class _QrXmasSnowBackgroundState extends State<QrXmasSnowBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaffoldBg =
        widget.isDark ? QrXmasSnowBackground.darkBg : QrXmasSnowBackground.lightBg;

    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(color: scaffoldBg),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return CustomPaint(
                  painter: _QrXmasSnowPainter(
                    progress: _controller.value,
                    isDark: widget.isDark,
                  ),
                );
              },
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _QrXmasSnowPainter extends CustomPainter {
  _QrXmasSnowPainter({
    required this.progress,
    required this.isDark,
  });

  final double progress;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress * 2 * math.pi;

    // Soft winter aurora & festive corner glow.
    _drawRadialOrb(
      canvas,
      Offset(size.width * 0.20, size.height * 0.14),
      size.shortestSide * 0.62,
      QrXmasSnowBackground.festiveAccent,
      isDark ? 0.16 : 0.09,
    );
    _drawRadialOrb(
      canvas,
      Offset(size.width * 0.82, size.height * 0.82),
      size.shortestSide * 0.65,
      QrXmasSnowBackground.festiveSecondary,
      isDark ? 0.15 : 0.09,
    );

    final snowColor = isDark ? Colors.white : const Color(0xFF64748B);
    final frostColor =
        isDark ? const Color(0xFFBAE6FD) : const Color(0xFF38BDF8);
    final flakePaint = Paint()..style = PaintingStyle.fill;
    final haloPaint = Paint()..style = PaintingStyle.fill;

    // 1. Layered falling snow particles (integer speed multipliers for seamless looping).
    for (var i = 0; i < 48; i++) {
      final seed = i * 41.73;
      final layer = i % 3;
      final speed = layer + 1;
      final baseX = ((math.sin(seed) * 0.5 + 0.5) * 1.1 - 0.05) * size.width;
      final swayAmp = 10.0 + layer * 8.0;
      final swayFreq = (i % 2) + 1;
      final x = baseX + math.sin(t * swayFreq + seed) * swayAmp;

      final baseY = math.cos(seed * 1.37) * 0.5 + 0.5;
      final yNorm = (baseY + progress * speed) % 1.0;
      final y = yNorm * (size.height + 32) - 16;

      final radius = 1.2 + layer * 1.15 + (i % 2) * 0.4;
      final alpha = (isDark ? 0.34 : 0.26) + layer * (isDark ? 0.18 : 0.12);
      final color = (i % 4 == 0) ? frostColor : snowColor;

      if (layer == 2) {
        haloPaint.color = color.withValues(alpha: alpha * 0.25);
        canvas.drawCircle(Offset(x, y), radius * 2.2, haloPaint);
      }
      flakePaint.color = color.withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), radius, flakePaint);
    }

    // 2. Hero 6-pointed crystalline snowflakes gently rotating as they fall.
    final crystalPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 10; i++) {
      final seed = i * 89.41 + 7.5;
      final speed = (i % 2) + 1;
      final baseX =
          (0.06 + 0.88 * ((i * 29 + 13) % 100) / 100.0) * size.width;
      final x = baseX + math.sin(t + seed) * 18.0;
      final baseY = ((i * 53 + 17) % 100) / 100.0;
      final y = ((baseY + progress * speed) % 1.0) * (size.height + 40) - 20;

      final crystalRadius = 5.5 + (i % 3) * 2.5;
      final rotation = t * (i.isEven ? 1 : -1) + seed;
      final alpha = isDark ? 0.42 : 0.32;

      crystalPaint
        ..color =
            (i % 3 == 0 ? frostColor : snowColor).withValues(alpha: alpha)
        ..strokeWidth = 1.15;
      _drawSnowflakeCrystal(
        canvas,
        Offset(x, y),
        crystalRadius,
        rotation,
        crystalPaint,
      );
    }

    // 3. Subtle festive 4-point starlight sparkles.
    final sparklePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.2;

    for (var i = 0; i < 12; i++) {
      final seed = i * 53.19;
      final px = (0.08 + 0.84 * (math.sin(seed) * 0.5 + 0.5)) * size.width;
      final py =
          (0.08 + 0.84 * (math.cos(seed * 1.4) * 0.5 + 0.5)) * size.height;
      final twinkle = 0.25 + 0.75 * (0.5 + 0.5 * math.sin(t * 2 + i * 1.1));
      final color = i.isEven
          ? QrXmasSnowBackground.festiveAccent
          : QrXmasSnowBackground.festiveSecondary;
      sparklePaint.color =
          color.withValues(alpha: (isDark ? 0.48 : 0.32) * twinkle);

      final arm = 3.2 + (i % 2) * 1.6;
      canvas.drawLine(Offset(px - arm, py), Offset(px + arm, py), sparklePaint);
      canvas.drawLine(Offset(px, py - arm), Offset(px, py + arm), sparklePaint);
    }
  }

  void _drawRadialOrb(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double maxAlpha,
  ) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: maxAlpha),
          color.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  void _drawSnowflakeCrystal(
    Canvas canvas,
    Offset center,
    double radius,
    double rotation,
    Paint paint,
  ) {
    for (var arm = 0; arm < 6; arm++) {
      final angle = rotation + arm * (math.pi / 3);
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);
      final tip = Offset(center.dx + cosA * radius, center.dy + sinA * radius);
      canvas.drawLine(center, tip, paint);

      final branchBase = Offset(
        center.dx + cosA * radius * 0.62,
        center.dy + sinA * radius * 0.62,
      );
      final tickLen = radius * 0.32;
      for (final sign in const [-1, 1]) {
        final tickAngle = angle + sign * (math.pi / 4);
        canvas.drawLine(
          branchBase,
          Offset(
            branchBase.dx + math.cos(tickAngle) * tickLen,
            branchBase.dy + math.sin(tickAngle) * tickLen,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrXmasSnowPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.isDark != isDark;
  }
}
