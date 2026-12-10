import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';
import 'package:qr_code_studio_mobile/models/qr_studio_models.dart';

class QrStudioMatrixPainter extends CustomPainter {
  QrStudioMatrixPainter({
    required this.qrImage,
    required this.foregroundColor,
    required this.backgroundColor,
    this.gradientEndColor,
    this.gradientMode = QrGradientMode.none,
    this.moduleStyle = QrModuleStyle.square,
    this.eyeStyle = QrEyeStyle.square,
    this.centerBadge = QrCenterBadgePreset.none,
    this.customLogoImage,
    this.quietZoneModules = 2,
  });

  final QrImage qrImage;
  final Color foregroundColor;
  final Color backgroundColor;
  final Color? gradientEndColor;
  final QrGradientMode gradientMode;
  final QrModuleStyle moduleStyle;
  final QrEyeStyle eyeStyle;
  final QrCenterBadgePreset centerBadge;
  final ui.Image? customLogoImage;
  final int quietZoneModules;

  bool get _hasActiveCenterOverlay =>
      centerBadge != QrCenterBadgePreset.none &&
      (centerBadge != QrCenterBadgePreset.customImage ||
          customLogoImage != null);

  bool _isInFinderPattern(int row, int col, int moduleCount) {
    final inTopLeft = row < 7 && col < 7;
    final inTopRight = row < 7 && col >= moduleCount - 7;
    final inBottomLeft = row >= moduleCount - 7 && col < 7;
    return inTopLeft || inTopRight || inBottomLeft;
  }

  bool _isInCenterLogoCutout(int row, int col, int moduleCount) {
    if (!_hasActiveCenterOverlay) return false;
    final center = (moduleCount - 1) / 2.0;
    // Clear ~21% width in center (safe within H 30% Reed-Solomon error correction)
    final halfSpan = (moduleCount * 0.105).clamp(2.2, 5.5);
    return (row - center).abs() <= halfSpan && (col - center).abs() <= halfSpan;
  }

  Paint _buildForegroundPaint(Size size) {
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = moduleStyle != QrModuleStyle.square ||
          eyeStyle != QrEyeStyle.square ||
          gradientMode != QrGradientMode.none;

    final endColor = gradientEndColor;
    if (gradientMode == QrGradientMode.none || endColor == null) {
      paint.color = foregroundColor;
      return paint;
    }

    final rect = Offset.zero & size;
    if (gradientMode == QrGradientMode.linear) {
      paint.shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, size.height),
        [foregroundColor, endColor],
      );
    } else {
      paint.shader = ui.Gradient.radial(
        rect.center,
        size.width * 0.68,
        [foregroundColor, endColor],
      );
    }
    return paint;
  }

  void _drawFinderPattern(
    Canvas canvas,
    int startRow,
    int startCol,
    double cellSize,
    Paint fgPaint,
    Paint bgPaint,
  ) {
    final left = (startCol + quietZoneModules) * cellSize;
    final top = (startRow + quietZoneModules) * cellSize;

    final outerRect = Rect.fromLTWH(left, top, 7 * cellSize, 7 * cellSize);
    final middleRect = Rect.fromLTWH(
      left + cellSize,
      top + cellSize,
      5 * cellSize,
      5 * cellSize,
    );
    final innerRect = Rect.fromLTWH(
      left + 2 * cellSize,
      top + 2 * cellSize,
      3 * cellSize,
      3 * cellSize,
    );

    switch (eyeStyle) {
      case QrEyeStyle.square:
        canvas.drawRect(outerRect, fgPaint);
        canvas.drawRect(middleRect, bgPaint);
        canvas.drawRect(innerRect, fgPaint);
      case QrEyeStyle.rounded:
        canvas.drawRRect(
          RRect.fromRectAndRadius(outerRect, Radius.circular(cellSize * 1.8)),
          fgPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(middleRect, Radius.circular(cellSize * 1.2)),
          bgPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(innerRect, Radius.circular(cellSize * 0.7)),
          fgPaint,
        );
      case QrEyeStyle.circle:
        canvas.drawOval(outerRect, fgPaint);
        canvas.drawOval(middleRect, bgPaint);
        canvas.drawOval(innerRect, fgPaint);
    }
  }

  void _drawCenterOverlay(Canvas canvas, Size size, Paint fgPaint) {
    if (!_hasActiveCenterOverlay) return;

    final boxSize = size.width * 0.21;
    final center = Offset(size.width / 2, size.height / 2);
    final outerRect = Rect.fromCenter(
      center: center,
      width: boxSize + size.width * 0.032,
      height: boxSize + size.width * 0.032,
    );
    final badgeRect = Rect.fromCenter(
      center: center,
      width: boxSize,
      height: boxSize,
    );

    final quietPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(outerRect, Radius.circular(boxSize * 0.28)),
      quietPaint,
    );

    if (centerBadge == QrCenterBadgePreset.customImage &&
        customLogoImage != null) {
      final img = customLogoImage!;
      final rrect = RRect.fromRectAndRadius(
        badgeRect,
        Radius.circular(boxSize * 0.24),
      );
      canvas.save();
      canvas.clipRRect(rrect);
      final src = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );
      canvas.drawImageRect(
        img,
        src,
        badgeRect,
        Paint()..filterQuality = FilterQuality.high,
      );
      canvas.restore();

      final borderPaint = Paint()
        ..color = foregroundColor.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.006;
      canvas.drawRRect(rrect, borderPaint);
      return;
    }

    // Preset vector icon badge
    final badgeRRect = RRect.fromRectAndRadius(
      badgeRect,
      Radius.circular(boxSize * 0.26),
    );
    canvas.drawRRect(badgeRRect, fgPaint);

    final iconData = centerBadge.icon;
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(iconData.codePoint),
        style: TextStyle(
          fontSize: boxSize * 0.58,
          fontFamily: iconData.fontFamily,
          package: iconData.fontPackage,
          color: backgroundColor,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.fill;
    canvas.drawRect(Offset.zero & size, bgPaint);

    final moduleCount = qrImage.moduleCount;
    final totalModules = moduleCount + (quietZoneModules * 2);
    final cellSize = size.width / totalModules;
    final fgPaint = _buildForegroundPaint(size);

    _drawFinderPattern(canvas, 0, 0, cellSize, fgPaint, bgPaint);
    _drawFinderPattern(
      canvas,
      0,
      moduleCount - 7,
      cellSize,
      fgPaint,
      bgPaint,
    );
    _drawFinderPattern(
      canvas,
      moduleCount - 7,
      0,
      cellSize,
      fgPaint,
      bgPaint,
    );

    for (var row = 0; row < moduleCount; row++) {
      for (var col = 0; col < moduleCount; col++) {
        if (_isInFinderPattern(row, col, moduleCount)) continue;
        if (_isInCenterLogoCutout(row, col, moduleCount)) continue;
        if (qrImage.isDark(row, col)) {
          final left = (col + quietZoneModules) * cellSize;
          final top = (row + quietZoneModules) * cellSize;
          switch (moduleStyle) {
            case QrModuleStyle.square:
              canvas.drawRect(
                Rect.fromLTWH(left, top, cellSize + 0.35, cellSize + 0.35),
                fgPaint,
              );
            case QrModuleStyle.rounded:
              canvas.drawRRect(
                RRect.fromRectAndRadius(
                  Rect.fromLTWH(
                    left + cellSize * 0.06,
                    top + cellSize * 0.06,
                    cellSize * 0.88,
                    cellSize * 0.88,
                  ),
                  Radius.circular(cellSize * 0.32),
                ),
                fgPaint,
              );
            case QrModuleStyle.dots:
              canvas.drawCircle(
                Offset(left + cellSize / 2, top + cellSize / 2),
                cellSize * 0.44,
                fgPaint,
              );
          }
        }
      }
    }

    _drawCenterOverlay(canvas, size, fgPaint);
  }

  @override
  bool shouldRepaint(covariant QrStudioMatrixPainter oldDelegate) {
    return oldDelegate.qrImage != qrImage ||
        oldDelegate.foregroundColor != foregroundColor ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.gradientEndColor != gradientEndColor ||
        oldDelegate.gradientMode != gradientMode ||
        oldDelegate.moduleStyle != moduleStyle ||
        oldDelegate.eyeStyle != eyeStyle ||
        oldDelegate.centerBadge != centerBadge ||
        oldDelegate.customLogoImage != customLogoImage ||
        oldDelegate.quietZoneModules != quietZoneModules;
  }
}

/// Renders a high-resolution PNG of the customized QR code, including optional
/// gradient, center logo/badge, and bottom callout frame caption.
Future<Uint8List?> renderQrStudioPngBytes({
  required String data,
  required int errorCorrectLevel,
  required Color foregroundColor,
  required Color backgroundColor,
  Color? gradientEndColor,
  QrGradientMode gradientMode = QrGradientMode.none,
  QrModuleStyle moduleStyle = QrModuleStyle.square,
  QrEyeStyle eyeStyle = QrEyeStyle.square,
  QrCenterBadgePreset centerBadge = QrCenterBadgePreset.none,
  ui.Image? customLogoImage,
  String frameLabel = '',
  int qrSize = 1024,
}) async {
  if (data.isEmpty) return null;
  final effectiveEc = centerBadge != QrCenterBadgePreset.none
      ? QrErrorCorrectLevel.H
      : errorCorrectLevel;

  final qrCode = QrCode.fromData(
    data: data,
    errorCorrectLevel: effectiveEc,
  );
  final qrImage = QrImage(qrCode);

  final cleanCaption = frameLabel.trim();
  final bannerHeight = cleanCaption.isNotEmpty ? (qrSize * 0.14).round() : 0;
  final totalWidth = qrSize;
  final totalHeight = qrSize + bannerHeight;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, totalWidth.toDouble(), totalHeight.toDouble()),
  );

  // Fill full card background
  final bgPaint = Paint()..color = backgroundColor;
  canvas.drawRect(
    Rect.fromLTWH(0, 0, totalWidth.toDouble(), totalHeight.toDouble()),
    bgPaint,
  );

  final painter = QrStudioMatrixPainter(
    qrImage: qrImage,
    foregroundColor: foregroundColor,
    backgroundColor: backgroundColor,
    gradientEndColor: gradientEndColor,
    gradientMode: gradientMode,
    moduleStyle: moduleStyle,
    eyeStyle: eyeStyle,
    centerBadge: centerBadge,
    customLogoImage: customLogoImage,
    quietZoneModules: 4,
  );
  painter.paint(canvas, Size(qrSize.toDouble(), qrSize.toDouble()));

  if (cleanCaption.isNotEmpty) {
    final pillMarginH = qrSize * 0.12;
    final pillTop = qrSize - (qrSize * 0.015);
    final pillHeight = bannerHeight * 0.72;
    final pillRect = Rect.fromLTWH(
      pillMarginH,
      pillTop,
      totalWidth - pillMarginH * 2,
      pillHeight,
    );
    final pillPaint = Paint()..style = PaintingStyle.fill;
    if (gradientMode != QrGradientMode.none && gradientEndColor != null) {
      pillPaint.shader = ui.Gradient.linear(
        pillRect.topLeft,
        pillRect.bottomRight,
        [foregroundColor, gradientEndColor],
      );
    } else {
      pillPaint.color = foregroundColor;
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, Radius.circular(pillHeight / 2)),
      pillPaint,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: cleanCaption.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Rajdhani',
          fontSize: pillHeight * 0.50,
          fontWeight: FontWeight.w800,
          letterSpacing: 2.0,
          color: backgroundColor,
        ),
      ),
      maxLines: 1,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: pillRect.width - 32);

    tp.paint(
      canvas,
      Offset(
        pillRect.center.dx - tp.width / 2,
        pillRect.center.dy - tp.height / 2,
      ),
    );
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(totalWidth, totalHeight);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  return byteData?.buffer.asUint8List();
}
