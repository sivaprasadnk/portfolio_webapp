import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_code_studio_mobile/models/qr_studio_models.dart';

class DynamicAppBackground extends StatefulWidget {
  const DynamicAppBackground({
    super.key,
    required this.bgStyle,
    required this.isDark,
    required this.scaffoldBg,
    required this.accent,
    required this.secondaryAccent,
    required this.child,
  });

  final DynamicBackgroundStyle bgStyle;
  final bool isDark;
  final Color scaffoldBg;
  final Color accent;
  final Color secondaryAccent;
  final Widget child;

  @override
  State<DynamicAppBackground> createState() => _DynamicAppBackgroundState();
}

class _DynamicAppBackgroundState extends State<DynamicAppBackground>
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
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(color: widget.scaffoldBg),
        ),
        if (widget.bgStyle != DynamicBackgroundStyle.minimal)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _DynamicBackgroundPainter(
                      style: widget.bgStyle,
                      progress: _controller.value,
                      isDark: widget.isDark,
                      accent: widget.accent,
                      secondaryAccent: widget.secondaryAccent,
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

class _DynamicBackgroundPainter extends CustomPainter {
  _DynamicBackgroundPainter({
    required this.style,
    required this.progress,
    required this.isDark,
    required this.accent,
    required this.secondaryAccent,
  });

  final DynamicBackgroundStyle style;
  final double progress;
  final bool isDark;
  final Color accent;
  final Color secondaryAccent;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress * 2 * math.pi;

    switch (style) {
      case DynamicBackgroundStyle.aurora:
        _paintAurora(canvas, size, t);
      case DynamicBackgroundStyle.cyberGrid:
        _paintCyberGrid(canvas, size, t);
      case DynamicBackgroundStyle.starfield:
        _paintStarfield(canvas, size, t);
      case DynamicBackgroundStyle.neonWaves:
        _paintNeonWaves(canvas, size, t);
      case DynamicBackgroundStyle.particles:
        _paintConstellation(canvas, size, t);
      case DynamicBackgroundStyle.xmasSnow:
        _paintXmasSnow(canvas, size, t);
      case DynamicBackgroundStyle.minimal:
        break;
    }
  }

  void _paintAurora(Canvas canvas, Size size, double t) {
    final alpha1 = isDark ? 0.25 : 0.16;
    final alpha2 = isDark ? 0.20 : 0.14;

    final c1 = Offset(
      size.width * (0.22 + 0.18 * math.sin(t)),
      size.height * (0.18 + 0.12 * math.cos(t)),
    );
    final c2 = Offset(
      size.width * (0.78 + 0.16 * math.cos(t * 0.8)),
      size.height * (0.75 + 0.14 * math.sin(t * 1.1)),
    );
    final c3 = Offset(
      size.width * (0.50 + 0.22 * math.sin(t * 1.3 + 1.2)),
      size.height * (0.48 + 0.16 * math.cos(t * 0.9)),
    );

    _drawRadialOrb(canvas, c1, size.shortestSide * 0.58, accent, alpha1);
    _drawRadialOrb(
      canvas,
      c2,
      size.shortestSide * 0.64,
      secondaryAccent,
      alpha2,
    );
    _drawRadialOrb(
      canvas,
      c3,
      size.shortestSide * 0.45,
      Color.lerp(accent, secondaryAccent, 0.5) ?? accent,
      alpha2 * 0.75,
    );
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

  void _paintCyberGrid(Canvas canvas, Size size, double t) {
    const step = 42.0;
    final shift = progress * step;
    final linePaint = Paint()
      ..color = accent.withValues(alpha: isDark ? 0.11 : 0.08)
      ..strokeWidth = 1;

    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = (shift % step) - step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    final scanY = progress * size.height;
    final scanRect = Rect.fromLTWH(0, scanY - 50, size.width, 100);
    final scanPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accent.withValues(alpha: 0),
          accent.withValues(alpha: isDark ? 0.16 : 0.10),
          accent.withValues(alpha: 0),
        ],
      ).createShader(scanRect);
    canvas.drawRect(scanRect, scanPaint);
  }

  void _paintStarfield(Canvas canvas, Size size, double t) {
    _paintAurora(canvas, size, t * 0.5);
    final starPaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 48; i++) {
      final seed = i * 73.19;
      final baseX = (math.sin(seed) * 0.5 + 0.5) * size.width;
      final baseY = (((math.cos(seed * 1.3) * 0.5 + 0.5) +
                  progress * (0.2 + (i % 3) * 0.1)) %
              1.0) *
          size.height;
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 2 + i));
      final r = 1.2 + (i % 3) * 0.9;
      starPaint.color = (i.isEven ? accent : secondaryAccent)
          .withValues(alpha: (isDark ? 0.65 : 0.45) * twinkle);
      canvas.drawCircle(Offset(baseX, baseY), r, starPaint);
    }
  }

  void _paintNeonWaves(Canvas canvas, Size size, double t) {
    for (var w = 0; w < 3; w++) {
      final path = Path();
      final baseY = size.height * (0.28 + w * 0.24);
      final amp = 26.0 + w * 10.0;
      final phase = t + w * 1.4;
      path.moveTo(0, baseY);
      for (double x = 0; x <= size.width; x += 16) {
        final y = baseY +
            math.sin((x / size.width) * 2 * math.pi + phase) * amp +
            math.cos((x / size.width) * 4 * math.pi - phase) * (amp * 0.4);
        path.lineTo(x, y);
      }
      final color = w.isEven ? accent : secondaryAccent;
      final strokePaint = Paint()
        ..color = color.withValues(alpha: isDark ? 0.28 : 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      canvas.drawPath(path, strokePaint);
    }
  }

  void _paintConstellation(Canvas canvas, Size size, double t) {
    final points = <Offset>[];
    for (var i = 0; i < 20; i++) {
      final angle = (i * 1.7) + t * (i.isEven ? 1 : -1) * 0.5;
      final px = size.width * (0.1 + 0.8 * ((i * 37 % 100) / 100.0)) +
          math.cos(angle) * 24;
      final py = size.height * (0.1 + 0.8 * ((i * 61 % 100) / 100.0)) +
          math.sin(angle) * 24;
      points.add(Offset(px, py));
    }

    final linePaint = Paint()..strokeWidth = 1.0;
    final dotPaint = Paint()..style = PaintingStyle.fill;
    final maxDist = size.shortestSide * 0.34;

    for (var i = 0; i < points.length; i++) {
      for (var j = i + 1; j < points.length; j++) {
        final d = (points[i] - points[j]).distance;
        if (d < maxDist) {
          final alpha = (1.0 - (d / maxDist)) * (isDark ? 0.22 : 0.15);
          linePaint.color = accent.withValues(alpha: alpha);
          canvas.drawLine(points[i], points[j], linePaint);
        }
      }
      dotPaint.color = (i.isEven ? accent : secondaryAccent)
          .withValues(alpha: isDark ? 0.55 : 0.40);
      canvas.drawCircle(points[i], 3.0, dotPaint);
    }
  }

  void _paintXmasSnow(Canvas canvas, Size size, double t) {
    // Soft winter aurora & festive corner glow.
    _drawRadialOrb(
      canvas,
      Offset(size.width * 0.20, size.height * 0.14),
      size.shortestSide * 0.62,
      accent,
      isDark ? 0.16 : 0.09,
    );
    _drawRadialOrb(
      canvas,
      Offset(size.width * 0.82, size.height * 0.82),
      size.shortestSide * 0.65,
      secondaryAccent,
      isDark ? 0.15 : 0.09,
    );

    final snowColor = isDark ? Colors.white : const Color(0xFF64748B);
    final frostColor = isDark ? const Color(0xFFBAE6FD) : const Color(0xFF38BDF8);
    final flakePaint = Paint()..style = PaintingStyle.fill;
    final haloPaint = Paint()..style = PaintingStyle.fill;

    // 1. Layered falling snow particles (integer speed multipliers for seamless looping).
    for (var i = 0; i < 48; i++) {
      final seed = i * 41.73;
      final layer = i % 3; // 0: far, 1: mid, 2: near
      final speed = layer + 1; // 1, 2, or 3 full wraps per cycle
      final baseX = ((math.sin(seed) * 0.5 + 0.5) * 1.1 - 0.05) * size.width;
      final swayAmp = 10.0 + layer * 8.0;
      final swayFreq = (i % 2) + 1;
      final x = baseX + math.sin(t * swayFreq + seed) * swayAmp;

      final baseY = (math.cos(seed * 1.37) * 0.5 + 0.5);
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
      final baseX = (0.06 + 0.88 * ((i * 29 + 13) % 100) / 100.0) * size.width;
      final x = baseX + math.sin(t + seed) * 18.0;
      final baseY = ((i * 53 + 17) % 100) / 100.0;
      final y = ((baseY + progress * speed) % 1.0) * (size.height + 40) - 20;

      final crystalRadius = 5.5 + (i % 3) * 2.5;
      final rotation = t * (i.isEven ? 1 : -1) + seed;
      final alpha = isDark ? 0.42 : 0.32;

      crystalPaint
        ..color = (i % 3 == 0 ? frostColor : snowColor).withValues(alpha: alpha)
        ..strokeWidth = 1.15;
      _drawSnowflakeCrystal(canvas, Offset(x, y), crystalRadius, rotation, crystalPaint);
    }

    // 3. Subtle festive 4-point starlight sparkles.
    final sparklePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.2;

    for (var i = 0; i < 12; i++) {
      final seed = i * 53.19;
      final px = (0.08 + 0.84 * (math.sin(seed) * 0.5 + 0.5)) * size.width;
      final py = (0.08 + 0.84 * (math.cos(seed * 1.4) * 0.5 + 0.5)) * size.height;
      final twinkle = 0.25 + 0.75 * (0.5 + 0.5 * math.sin(t * 2 + i * 1.1));
      final color = i.isEven ? accent : secondaryAccent;
      sparklePaint.color = color.withValues(alpha: (isDark ? 0.48 : 0.32) * twinkle);

      final arm = 3.2 + (i % 2) * 1.6;
      canvas.drawLine(Offset(px - arm, py), Offset(px + arm, py), sparklePaint);
      canvas.drawLine(Offset(px, py - arm), Offset(px, py + arm), sparklePaint);
    }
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

      // Small crystalline side ticks near the outer third of each branch.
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
  bool shouldRepaint(covariant _DynamicBackgroundPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.style != style ||
        oldDelegate.isDark != isDark ||
        oldDelegate.accent != accent ||
        oldDelegate.secondaryAccent != secondaryAccent;
  }
}

class ScannerOverlayPainter extends CustomPainter {
  ScannerOverlayPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const double margin = 28;
    const double corner = 24;
    const left = margin;
    const top = margin;
    final right = size.width - margin;
    final bottom = size.height - margin;

    canvas.drawLine(const Offset(left, top + corner), const Offset(left, top), paint);
    canvas.drawLine(const Offset(left, top), const Offset(left + corner, top), paint);

    canvas.drawLine(Offset(right - corner, top), Offset(right, top), paint);
    canvas.drawLine(Offset(right, top), Offset(right, top + corner), paint);

    canvas.drawLine(Offset(left, bottom - corner), Offset(left, bottom), paint);
    canvas.drawLine(Offset(left, bottom), Offset(left + corner, bottom), paint);

    canvas.drawLine(
      Offset(right - corner, bottom),
      Offset(right, bottom),
      paint,
    );
    canvas.drawLine(
      Offset(right, bottom - corner),
      Offset(right, bottom),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant ScannerOverlayPainter oldDelegate) =>
      oldDelegate.color != color;
}
