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
    this.bgStyle = DynamicBackgroundStyle.aurora,
    this.bgPalette = BackgroundPalette.themeDefault,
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
        orElse: () => DynamicBackgroundStyle.aurora,
      ),
      bgPalette: BackgroundPalette.values.firstWhere(
        (v) => v.name == (json['bgPalette'] as String?),
        orElse: () => BackgroundPalette.themeDefault,
      ),
      scanAllBarcodes: json['scanAllBarcodes'] as bool? ?? true,
      hapticOnScan: json['hapticOnScan'] as bool? ?? true,
      autoCopyOnScan: json['autoCopyOnScan'] as bool? ?? false,
    );
  }
}
