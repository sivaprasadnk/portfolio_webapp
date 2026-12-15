import 'package:flutter/material.dart';

enum AppVisualStyle {
  glass('Glass', Icons.auto_awesome_rounded),
  bento('Bento', Icons.grid_view_rounded),
  cyber('Cyber', Icons.terminal_rounded);

  const AppVisualStyle(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum DynamicBackgroundStyle {
  aurora('Aurora Orbs', Icons.blur_on_rounded),
  cyberGrid('Cyber Grid', Icons.grid_4x4_rounded),
  starfield('Cosmic Stars', Icons.auto_awesome_mosaic_rounded),
  neonWaves('Neon Waves', Icons.waves_rounded),
  particles('Constellation', Icons.hub_rounded),
  xmasSnow('Xmas Snow', Icons.ac_unit_rounded),
  minimal('Minimal Solid', Icons.check_box_outline_blank_rounded);

  const DynamicBackgroundStyle(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum BackgroundPalette {
  themeDefault(
    'Theme Auto',
    Color(0xFF0B0F19),
    Color(0xFFF3F6FC),
    Color(0xFF38BDF8),
    Color(0xFFA855F7),
  ),
  midnightCyan(
    'Midnight Cyan',
    Color(0xFF050B16),
    Color(0xFFEFF6FF),
    Color(0xFF00F0FF),
    Color(0xFF3B82F6),
  ),
  emeraldMatrix(
    'Emerald Matrix',
    Color(0xFF04120D),
    Color(0xFFECFDF5),
    Color(0xFF10B981),
    Color(0xFF06B6D4),
  ),
  royalAmethyst(
    'Royal Amethyst',
    Color(0xFF11071F),
    Color(0xFFF5F3FF),
    Color(0xFFA855F7),
    Color(0xFFEC4899),
  ),
  sunsetEmber(
    'Sunset Ember',
    Color(0xFF18080C),
    Color(0xFFFFF7ED),
    Color(0xFFF97316),
    Color(0xFFF43F5E),
  ),
  deepOcean(
    'Deep Ocean',
    Color(0xFF04101E),
    Color(0xFFF0F9FF),
    Color(0xFF0EA5E9),
    Color(0xFF2DD4BF),
  ),
  xmasEve(
    'Xmas Eve',
    Color(0xFF071412),
    Color(0xFFF3F8FA),
    Color(0xFFEF4444),
    Color(0xFF10B981),
  );

  const BackgroundPalette(
    this.label,
    this.darkBg,
    this.lightBg,
    this.primaryGlow,
    this.secondaryGlow,
  );

  final String label;
  final Color darkBg;
  final Color lightBg;
  final Color primaryGlow;
  final Color secondaryGlow;
}

enum QrModuleStyle {
  square('Square'),
  rounded('Rounded'),
  dots('Dots');

  const QrModuleStyle(this.label);
  final String label;
}

enum QrEyeStyle {
  square('Square'),
  rounded('Rounded'),
  circle('Circle');

  const QrEyeStyle(this.label);
  final String label;
}

enum QrGradientMode {
  none('Solid'),
  linear('Linear'),
  radial('Radial');

  const QrGradientMode(this.label);
  final String label;
}

enum QrCenterBadgePreset {
  none('None', Icons.block_rounded),
  upi('UPI ₹', Icons.currency_rupee_rounded),
  wifi('Wi-Fi', Icons.wifi_rounded),
  whatsapp('Chat', Icons.chat_bubble_rounded),
  link('Link', Icons.link_rounded),
  contact('Card', Icons.person_rounded),
  qr('QR', Icons.qr_code_2_rounded),
  customImage('Logo', Icons.add_photo_alternate_rounded);

  const QrCenterBadgePreset(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum QrTemplateType {
  textUrl('Text / URL', Icons.link_rounded),
  wifi('Wi-Fi', Icons.wifi_rounded),
  upi('UPI Pay', Icons.currency_rupee_rounded),
  vcard('Contact', Icons.contact_page_outlined),
  whatsapp('WhatsApp', Icons.chat_bubble_outline_rounded),
  email('Email', Icons.alternate_email_rounded),
  phone('Phone', Icons.call_outlined),
  sms('SMS', Icons.sms_outlined),
  location('Location', Icons.location_on_outlined);

  const QrTemplateType(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum QrHistorySource {
  generated('Generated'),
  scanned('Scanned');

  const QrHistorySource(this.label);
  final String label;
}

enum QrDetectedKind {
  wifi('Wi-Fi Network', Icons.wifi_rounded),
  upi('UPI Payment', Icons.currency_rupee_rounded),
  vcard('Contact Card', Icons.contact_page_rounded),
  whatsapp('WhatsApp Chat', Icons.chat_bubble_rounded),
  url('Website URL', Icons.language_rounded),
  email('Email', Icons.email_outlined),
  phone('Phone Number', Icons.call_rounded),
  sms('SMS Message', Icons.sms_rounded),
  geo('Map Location', Icons.place_rounded),
  barcode('Product / Code', Icons.view_week_rounded),
  text('Plain Text', Icons.notes_rounded);

  const QrDetectedKind(this.label, this.icon);
  final String label;
  final IconData icon;
}

class ParsedQrField {
  const ParsedQrField(this.label, this.value, {this.isSecret = false});

  final String label;
  final String value;
  final bool isSecret;
}

class ParsedQrContent {
  const ParsedQrContent({
    required this.kind,
    required this.raw,
    required this.summaryTitle,
    this.fields = const [],
    this.primaryActionUrl,
    this.primaryActionLabel,
    this.copyableSecret,
    this.copyableSecretLabel,
  });

  final QrDetectedKind kind;
  final String raw;
  final String summaryTitle;
  final List<ParsedQrField> fields;
  final String? primaryActionUrl;
  final String? primaryActionLabel;
  final String? copyableSecret;
  final String? copyableSecretLabel;
}

class QrHistoryEntry {
  const QrHistoryEntry({
    required this.id,
    required this.data,
    required this.source,
    required this.kind,
    required this.summary,
    required this.createdAt,
    this.formatLabel = 'QR Code',
    this.isFavorite = false,
  });

  final String id;
  final String data;
  final QrHistorySource source;
  final QrDetectedKind kind;
  final String summary;
  final DateTime createdAt;
  final String formatLabel;
  final bool isFavorite;

  QrHistoryEntry copyWith({
    bool? isFavorite,
    DateTime? createdAt,
  }) {
    return QrHistoryEntry(
      id: id,
      data: data,
      source: source,
      kind: kind,
      summary: summary,
      createdAt: createdAt ?? this.createdAt,
      formatLabel: formatLabel,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'data': data,
        'source': source.name,
        'kind': kind.name,
        'summary': summary,
        'createdAt': createdAt.toIso8601String(),
        'formatLabel': formatLabel,
        'isFavorite': isFavorite,
      };

  factory QrHistoryEntry.fromJson(Map<String, dynamic> json) {
    final sourceName = json['source'] as String? ?? 'scanned';
    final kindName = json['kind'] as String? ?? 'text';
    return QrHistoryEntry(
      id: json['id'] as String? ??
          'qr_${DateTime.now().millisecondsSinceEpoch}',
      data: json['data'] as String? ?? '',
      source: QrHistorySource.values.firstWhere(
        (s) => s.name == sourceName,
        orElse: () => QrHistorySource.scanned,
      ),
      kind: QrDetectedKind.values.firstWhere(
        (k) => k.name == kindName,
        orElse: () => QrDetectedKind.text,
      ),
      summary: json['summary'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      formatLabel: json['formatLabel'] as String? ?? 'QR Code',
      isFavorite: json['isFavorite'] as bool? ?? false,
    );
  }
}

class QrStudioPreferences {
  const QrStudioPreferences({
    this.isDark = true,
    this.visualStyle = AppVisualStyle.glass,
    this.bgStyle = DynamicBackgroundStyle.xmasSnow,
    this.bgPalette = BackgroundPalette.xmasEve,
    this.scanAllBarcodes = true,
    this.hapticOnScan = true,
    this.autoCopyOnScan = false,
  });

  final bool isDark;
  final AppVisualStyle visualStyle;
  final DynamicBackgroundStyle bgStyle;
  final BackgroundPalette bgPalette;
  final bool scanAllBarcodes;
  final bool hapticOnScan;
  final bool autoCopyOnScan;

  QrStudioPreferences copyWith({
    bool? isDark,
    AppVisualStyle? visualStyle,
    DynamicBackgroundStyle? bgStyle,
    BackgroundPalette? bgPalette,
    bool? scanAllBarcodes,
    bool? hapticOnScan,
    bool? autoCopyOnScan,
  }) {
    return QrStudioPreferences(
      isDark: isDark ?? this.isDark,
      visualStyle: visualStyle ?? this.visualStyle,
      bgStyle: bgStyle ?? this.bgStyle,
      bgPalette: bgPalette ?? this.bgPalette,
      scanAllBarcodes: scanAllBarcodes ?? this.scanAllBarcodes,
      hapticOnScan: hapticOnScan ?? this.hapticOnScan,
      autoCopyOnScan: autoCopyOnScan ?? this.autoCopyOnScan,
    );
  }

  Map<String, dynamic> toJson() => {
        'isDark': isDark,
        'visualStyle': visualStyle.name,
        'bgStyle': bgStyle.name,
        'bgPalette': bgPalette.name,
        'scanAllBarcodes': scanAllBarcodes,
        'hapticOnScan': hapticOnScan,
        'autoCopyOnScan': autoCopyOnScan,
      };

  factory QrStudioPreferences.fromJson(Map<String, dynamic> json) {
    return QrStudioPreferences(
      isDark: json['isDark'] as bool? ?? true,
      visualStyle: AppVisualStyle.values.firstWhere(
        (v) => v.name == (json['visualStyle'] as String?),
        orElse: () => AppVisualStyle.glass,
      ),
      bgStyle: DynamicBackgroundStyle.values.firstWhere(
        (v) => v.name == (json['bgStyle'] as String?),
        orElse: () => DynamicBackgroundStyle.xmasSnow,
      ),
      bgPalette: BackgroundPalette.values.firstWhere(
        (v) => v.name == (json['bgPalette'] as String?),
        orElse: () => BackgroundPalette.xmasEve,
      ),
      scanAllBarcodes: json['scanAllBarcodes'] as bool? ?? true,
      hapticOnScan: json['hapticOnScan'] as bool? ?? true,
      autoCopyOnScan: json['autoCopyOnScan'] as bool? ?? false,
    );
  }
}

class QrStudioTheme {
  const QrStudioTheme(this.prefs);

  final QrStudioPreferences prefs;

  bool get isDark => prefs.isDark;
  AppVisualStyle get visualStyle => prefs.visualStyle;
  DynamicBackgroundStyle get bgStyle => prefs.bgStyle;
  BackgroundPalette get bgPalette => prefs.bgPalette;

  Color get scaffoldBg {
    if (bgPalette != BackgroundPalette.themeDefault) {
      return isDark ? bgPalette.darkBg : bgPalette.lightBg;
    }
    switch (visualStyle) {
      case AppVisualStyle.glass:
        return isDark ? const Color(0xFF0B0F19) : const Color(0xFFF3F6FC);
      case AppVisualStyle.bento:
        return isDark ? const Color(0xFF09090B) : const Color(0xFFF7F7F5);
      case AppVisualStyle.cyber:
        return isDark ? const Color(0xFF050811) : const Color(0xFFEEF2F6);
    }
  }

  Color get primaryText {
    switch (visualStyle) {
      case AppVisualStyle.glass:
        return isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
      case AppVisualStyle.bento:
        return isDark ? const Color(0xFFFAFAFA) : const Color(0xFF18181B);
      case AppVisualStyle.cyber:
        return isDark ? const Color(0xFFE2F1FF) : const Color(0xFF0B1324);
    }
  }

  Color get accent {
    if (bgPalette != BackgroundPalette.themeDefault) {
      return bgPalette.primaryGlow;
    }
    switch (visualStyle) {
      case AppVisualStyle.glass:
        return isDark ? const Color(0xFF38BDF8) : const Color(0xFF4F46E5);
      case AppVisualStyle.bento:
        return isDark ? const Color(0xFF10B981) : const Color(0xFF18181B);
      case AppVisualStyle.cyber:
        return isDark ? const Color(0xFF00F0FF) : const Color(0xFF0077B6);
    }
  }

  Color get secondaryAccent {
    if (bgPalette != BackgroundPalette.themeDefault) {
      return bgPalette.secondaryGlow;
    }
    switch (visualStyle) {
      case AppVisualStyle.glass:
        return isDark ? const Color(0xFFA855F7) : const Color(0xFF06B6D4);
      case AppVisualStyle.bento:
        return isDark ? const Color(0xFFF59E0B) : const Color(0xFF6366F1);
      case AppVisualStyle.cyber:
        return isDark ? const Color(0xFFFF2A85) : const Color(0xFFD90429);
    }
  }

  Color get cardSurface {
    switch (visualStyle) {
      case AppVisualStyle.glass:
        return isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.82);
      case AppVisualStyle.bento:
        return isDark
            ? const Color(0xFF141418).withValues(alpha: 0.88)
            : const Color(0xFFFFFFFF).withValues(alpha: 0.92);
      case AppVisualStyle.cyber:
        return isDark
            ? const Color(0xFF0B1324).withValues(alpha: 0.88)
            : const Color(0xFFFFFFFF).withValues(alpha: 0.94);
    }
  }

  Color get cardBorder {
    switch (visualStyle) {
      case AppVisualStyle.glass:
        return isDark
            ? Colors.white.withValues(alpha: 0.14)
            : accent.withValues(alpha: 0.24);
      case AppVisualStyle.bento:
        return isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7);
      case AppVisualStyle.cyber:
        return accent.withValues(alpha: 0.45);
    }
  }

  double get cardRadius {
    switch (visualStyle) {
      case AppVisualStyle.glass:
        return 20;
      case AppVisualStyle.bento:
        return 24;
      case AppVisualStyle.cyber:
        return 8;
    }
  }

  double get buttonRadius => visualStyle == AppVisualStyle.cyber ? 8 : 12;

  double get snackBarRadius => visualStyle == AppVisualStyle.cyber ? 8 : 14;

  Color get onAccent =>
      ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
          ? Colors.white
          : const Color(0xFF090D16);

  /// Opaque surface color for elevated overlays (dialogs, sheets, snackbars)
  /// that preserves the active mode, visual style, and background mood tint.
  Color get overlaySurface {
    final elevatedBase = isDark
        ? Color.alphaBlend(
            Colors.white.withValues(alpha: 0.065),
            scaffoldBg,
          )
        : Color.alphaBlend(
            Colors.white.withValues(alpha: 0.82),
            scaffoldBg,
          );
    return Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.055 : 0.03),
      elevatedBase,
    );
  }

  ThemeData toThemeData() {
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final secondaryOnColor =
        ThemeData.estimateBrightnessForColor(secondaryAccent) == Brightness.dark
            ? Colors.white
            : const Color(0xFF090D16);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: scaffoldBg,
      primaryColor: primaryText,
      fontFamily: 'Rajdhani',
      hoverColor: Colors.transparent,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: accent,
        onPrimary: onAccent,
        secondary: secondaryAccent,
        onSecondary: secondaryOnColor,
        error: const Color(0xFFEF4444),
        onError: Colors.white,
        surface: overlaySurface,
        onSurface: primaryText,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: overlaySurface,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 10 : 6,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.5 : 0.16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: cardBorder, width: 1.2),
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'Rajdhani',
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: primaryText,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Rajdhani',
          fontSize: 14,
          height: 1.38,
          color: primaryText.withValues(alpha: 0.78),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: overlaySurface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Colors.black.withValues(alpha: isDark ? 0.62 : 0.38),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(cardRadius),
          ),
          side: BorderSide(color: cardBorder, width: 1.2),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: overlaySurface,
        elevation: isDark ? 8 : 4,
        actionTextColor: accent,
        closeIconColor: primaryText.withValues(alpha: 0.7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(snackBarRadius),
          side: BorderSide(color: cardBorder, width: 1.15),
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Rajdhani',
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: primaryText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryText.withValues(alpha: 0.76),
          textStyle: const TextStyle(
            fontFamily: 'Rajdhani',
            fontWeight: FontWeight.bold,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accent,
          side: BorderSide(color: accent.withValues(alpha: 0.55)),
          textStyle: const TextStyle(
            fontFamily: 'Rajdhani',
            fontWeight: FontWeight.bold,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          textStyle: const TextStyle(
            fontFamily: 'Rajdhani',
            fontWeight: FontWeight.bold,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
        ),
      ),
    );
  }

  SnackBar buildSnackBar(
    String message, {
    IconData? icon,
    bool isDestructive = false,
    Duration duration = const Duration(seconds: 2),
    SnackBarAction? action,
  }) {
    final badgeColor = isDestructive ? const Color(0xFFEF4444) : accent;
    final resolvedIcon = icon ??
        (isDestructive
            ? Icons.error_outline_rounded
            : Icons.check_circle_outline_rounded);
    final badgeRadius = visualStyle == AppVisualStyle.cyber ? 6.0 : 8.0;

    return SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: duration,
      backgroundColor: overlaySurface,
      elevation: isDark ? 8 : 4,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      padding: EdgeInsets.symmetric(
        horizontal: 13,
        vertical: action != null ? 6 : 10,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(snackBarRadius),
        side: BorderSide(
          color: isDestructive
              ? const Color(0xFFEF4444).withValues(alpha: isDark ? 0.48 : 0.36)
              : cardBorder,
          width: 1.15,
        ),
      ),
      action: action,
      content: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: isDark ? 0.16 : 0.12),
              borderRadius: BorderRadius.circular(badgeRadius),
              border: Border.all(
                color: badgeColor.withValues(alpha: 0.42),
              ),
            ),
            child: Icon(
              resolvedIcon,
              size: 16,
              color: badgeColor,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: 'Rajdhani',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: primaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
