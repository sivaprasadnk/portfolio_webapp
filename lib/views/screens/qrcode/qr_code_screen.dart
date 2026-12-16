import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr/qr.dart';
import 'package:spnk/utils/extensions/context_extension.dart';
import 'package:spnk/utils/string_constants.dart';
import 'package:spnk/views/screens/qrcode/qr_dynamic_background.dart';
import 'package:spnk/views/screens/qrcode/qr_payload_codec.dart';
import 'package:spnk/views/screens/qrcode/qr_studio_models.dart';
import 'package:spnk/views/screens/qrcode/qr_studio_painter.dart';
import 'package:spnk/views/screens/qrcode/qr_web_helper.dart';
import 'package:url_launcher/url_launcher.dart';

class QrCodeScreen extends StatefulWidget {
  const QrCodeScreen({super.key});

  static const routeName = '/qrcode';

  @override
  State<QrCodeScreen> createState() => _QrCodeScreenState();
}

enum _QrTab { generate, scan, history }

enum _HistoryFilter { all, favorites, generated, scanned }

class _QrCodeScreenState extends State<QrCodeScreen> {
  static const String _prefsStorageKey = 'spnk_qr_studio_prefs_v1';
  static const String _historyStorageKey = 'spnk_qr_studio_history_v1';

  static const List<Color> _fgColorOptions = [
    Color(0xFF000000),
    Color(0xFF0F172A),
    Color(0xFF4F46E5),
    Color(0xFF0284C7),
    Color(0xFF059669),
    Color(0xFFE11D48),
    Color(0xFF7C3AED),
    Color(0xFFD97706),
  ];

  static const List<Color> _bgColorOptions = [
    Color(0xFFFFFFFF),
    Color(0xFFF8FAFC),
    Color(0xFFFEFCE8),
    Color(0xFFECFDF5),
    Color(0xFFF0F9FF),
    Color(0xFFFDF2F8),
  ];

  final QrPlatformHelper _platformHelper = createQrPlatformHelper();

  // Preferences & History
  QrStudioPreferences _prefs = const QrStudioPreferences();
  List<QrHistoryEntry> _history = <QrHistoryEntry>[];
  _HistoryFilter _historyFilter = _HistoryFilter.all;

  // Navigation
  _QrTab _activeTab = _QrTab.generate;
  bool _isDownloading = false;
  bool _showCustomize = false;

  // Smart Template state
  QrTemplateType _template = QrTemplateType.textUrl;
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _wifiSsidCtrl = TextEditingController();
  final TextEditingController _wifiPassCtrl = TextEditingController();
  String _wifiSecurity = 'WPA';
  bool _wifiHidden = false;
  final TextEditingController _upiIdCtrl = TextEditingController();
  final TextEditingController _upiNameCtrl = TextEditingController();
  final TextEditingController _upiAmountCtrl = TextEditingController();
  final TextEditingController _upiNoteCtrl = TextEditingController();
  final TextEditingController _vcardNameCtrl = TextEditingController();
  final TextEditingController _vcardPhoneCtrl = TextEditingController();
  final TextEditingController _vcardEmailCtrl = TextEditingController();
  final TextEditingController _vcardOrgCtrl = TextEditingController();
  final TextEditingController _waPhoneCtrl = TextEditingController();
  final TextEditingController _waMsgCtrl = TextEditingController();
  final TextEditingController _emailToCtrl = TextEditingController();
  final TextEditingController _emailSubjectCtrl = TextEditingController();
  final TextEditingController _emailBodyCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _smsPhoneCtrl = TextEditingController();
  final TextEditingController _smsMsgCtrl = TextEditingController();
  final TextEditingController _geoLatCtrl = TextEditingController();
  final TextEditingController _geoLngCtrl = TextEditingController();
  final TextEditingController _geoLabelCtrl = TextEditingController();
  final TextEditingController _frameLabelCtrl = TextEditingController();

  String _qrData = '';

  // QR Customization state
  QrModuleStyle _moduleStyle = QrModuleStyle.square;
  QrEyeStyle _eyeStyle = QrEyeStyle.square;
  QrGradientMode _gradientMode = QrGradientMode.none;
  Color _fgColor = _fgColorOptions.first;
  Color _fgGradientEnd = const Color(0xFF059669);
  Color _bgColor = _bgColorOptions.first;
  int _errorCorrectLevel = QrErrorCorrectLevel.M;
  QrCenterBadgePreset _centerBadge = QrCenterBadgePreset.none;
  ui.Image? _customLogoImage;

  // Scanner state
  late final String _cameraViewType;
  bool _isCameraRunning = false;
  bool _isStartingCamera = false;
  bool _useFrontCamera = false;
  String? _cameraError;
  ParsedQrContent? _scannedContent;
  Timer? _scanTimer;

  @override
  void initState() {
    super.initState();
    _loadPersistedState();
    _cameraViewType = _platformHelper.registerCameraView();
    final tabParam = Uri.base.queryParameters['tab']?.toLowerCase();
    if (tabParam == 'scan' || tabParam == 'scanner') {
      _activeTab = _QrTab.scan;
    } else if (tabParam == 'history') {
      _activeTab = _QrTab.history;
    }

    for (final ctrl in [
      _textController,
      _wifiSsidCtrl,
      _wifiPassCtrl,
      _upiIdCtrl,
      _upiNameCtrl,
      _upiAmountCtrl,
      _upiNoteCtrl,
      _vcardNameCtrl,
      _vcardPhoneCtrl,
      _vcardEmailCtrl,
      _vcardOrgCtrl,
      _waPhoneCtrl,
      _waMsgCtrl,
      _emailToCtrl,
      _emailSubjectCtrl,
      _emailBodyCtrl,
      _phoneCtrl,
      _smsPhoneCtrl,
      _smsMsgCtrl,
      _geoLatCtrl,
      _geoLngCtrl,
      _geoLabelCtrl,
    ]) {
      ctrl.addListener(_recomputeQrData);
    }
    _frameLabelCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  void _loadPersistedState() {
    final rawPrefs = _platformHelper.loadStorageValue(_prefsStorageKey);
    if (rawPrefs != null && rawPrefs.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPrefs);
        if (decoded is Map<String, dynamic>) {
          _prefs = QrStudioPreferences.fromJson(decoded);
        }
      } catch (_) {}
    }

    final rawHistory = _platformHelper.loadStorageValue(_historyStorageKey);
    if (rawHistory != null && rawHistory.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawHistory);
        if (decoded is List) {
          _history = decoded
              .whereType<Map<String, dynamic>>()
              .map(QrHistoryEntry.fromJson)
              .toList();
        }
      } catch (_) {}
    }
  }

  void _updatePrefs(QrStudioPreferences next) {
    setState(() => _prefs = next);
    try {
      _platformHelper.saveStorageValue(
        _prefsStorageKey,
        jsonEncode(next.toJson()),
      );
    } catch (_) {}
  }

  void _saveHistory(List<QrHistoryEntry> entries) {
    setState(() => _history = entries);
    try {
      _platformHelper.saveStorageValue(
        _historyStorageKey,
        jsonEncode(entries.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  void _recordHistory(
    String data, {
    required QrHistorySource source,
    bool favorite = false,
  }) {
    if (data.trim().isEmpty) return;
    final parsed = QrPayloadCodec.parse(data);
    final existingIdx =
        _history.indexWhere((e) => e.data == data && e.source == source);
    final nextList = List<QrHistoryEntry>.from(_history);
    if (existingIdx >= 0) {
      final prev = nextList.removeAt(existingIdx);
      nextList.insert(
        0,
        prev.copyWith(
          createdAt: DateTime.now(),
          isFavorite: favorite ? true : prev.isFavorite,
        ),
      );
    } else {
      nextList.insert(
        0,
        QrHistoryEntry(
          id: 'qr_${DateTime.now().microsecondsSinceEpoch}',
          data: data,
          source: source,
          kind: parsed.kind,
          summary: parsed.summaryTitle,
          createdAt: DateTime.now(),
          isFavorite: favorite,
        ),
      );
    }
    if (nextList.length > 80) {
      nextList.removeRange(80, nextList.length);
    }
    _saveHistory(nextList);
  }

  @override
  void dispose() {
    _stopCameraScanner(updateState: false);
    for (final ctrl in [
      _textController,
      _wifiSsidCtrl,
      _wifiPassCtrl,
      _upiIdCtrl,
      _upiNameCtrl,
      _upiAmountCtrl,
      _upiNoteCtrl,
      _vcardNameCtrl,
      _vcardPhoneCtrl,
      _vcardEmailCtrl,
      _vcardOrgCtrl,
      _waPhoneCtrl,
      _waMsgCtrl,
      _emailToCtrl,
      _emailSubjectCtrl,
      _emailBodyCtrl,
      _phoneCtrl,
      _smsPhoneCtrl,
      _smsMsgCtrl,
      _geoLatCtrl,
      _geoLngCtrl,
      _geoLabelCtrl,
      _frameLabelCtrl,
    ]) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _recomputeQrData() {
    final next = _buildPayloadForTemplate();
    if (next != _qrData) {
      setState(() => _qrData = next);
    }
  }

  String _buildPayloadForTemplate() {
    switch (_template) {
      case QrTemplateType.textUrl:
        return _textController.text.trim();
      case QrTemplateType.wifi:
        return QrPayloadCodec.buildWifiPayload(
          ssid: _wifiSsidCtrl.text,
          password: _wifiPassCtrl.text,
          security: _wifiSecurity,
          hidden: _wifiHidden,
        );
      case QrTemplateType.upi:
        return QrPayloadCodec.buildUpiPayload(
          upiId: _upiIdCtrl.text,
          payeeName: _upiNameCtrl.text,
          amount: _upiAmountCtrl.text,
          note: _upiNoteCtrl.text,
        );
      case QrTemplateType.vcard:
        return QrPayloadCodec.buildVCardPayload(
          fullName: _vcardNameCtrl.text,
          phone: _vcardPhoneCtrl.text,
          email: _vcardEmailCtrl.text,
          organization: _vcardOrgCtrl.text,
        );
      case QrTemplateType.whatsapp:
        return QrPayloadCodec.buildWhatsAppPayload(
          phone: _waPhoneCtrl.text,
          message: _waMsgCtrl.text,
        );
      case QrTemplateType.email:
        return QrPayloadCodec.buildEmailPayload(
          email: _emailToCtrl.text,
          subject: _emailSubjectCtrl.text,
          body: _emailBodyCtrl.text,
        );
      case QrTemplateType.phone:
        return QrPayloadCodec.buildPhonePayload(_phoneCtrl.text);
      case QrTemplateType.sms:
        return QrPayloadCodec.buildSmsPayload(
          phone: _smsPhoneCtrl.text,
          message: _smsMsgCtrl.text,
        );
      case QrTemplateType.location:
        return QrPayloadCodec.buildLocationPayload(
          latitude: _geoLatCtrl.text,
          longitude: _geoLngCtrl.text,
          label: _geoLabelCtrl.text,
        );
    }
  }

  QrImage? _buildQrImage(String data) {
    if (data.isEmpty) return null;
    try {
      final effectiveLevel = _centerBadge != QrCenterBadgePreset.none &&
              (_errorCorrectLevel == QrErrorCorrectLevel.L ||
                  _errorCorrectLevel == QrErrorCorrectLevel.M)
          ? QrErrorCorrectLevel.H
          : _errorCorrectLevel;
      final qrCode = QrCode.fromData(
        data: data,
        errorCorrectLevel: effectiveLevel,
      );
      return QrImage(qrCode);
    } catch (_) {
      return null;
    }
  }

  Future<void> _downloadQrPng(QrStudioTheme theme) async {
    if (_qrData.isEmpty || _isDownloading) return;
    final qrImage = _buildQrImage(_qrData);
    if (qrImage == null) {
      _showSnackBar(
        theme,
        'Text is too long for a QR code. Please shorten it.',
        isDestructive: true,
      );
      return;
    }

    setState(() => _isDownloading = true);
    try {
      final bytes = await renderQrStudioPngBytes(
        data: _qrData,
        errorCorrectLevel: _errorCorrectLevel,
        foregroundColor: _fgColor,
        backgroundColor: _bgColor,
        gradientEndColor: _fgGradientEnd,
        gradientMode: _gradientMode,
        moduleStyle: _moduleStyle,
        eyeStyle: _eyeStyle,
        centerBadge: _centerBadge,
        customLogoImage: _customLogoImage,
        frameLabel: _frameLabelCtrl.text.trim(),
      );
      if (bytes == null) {
        _showSnackBar(theme, 'Failed to render QR PNG.', isDestructive: true);
        return;
      }
      final fileName = 'qr_studio_${DateTime.now().millisecondsSinceEpoch}.png';
      final ok = await _platformHelper.downloadPngBytes(bytes, fileName);
      if (!mounted) return;
      if (ok) {
        _recordHistory(_qrData, source: QrHistorySource.generated);
        _showSnackBar(theme, 'QR code downloaded ($fileName)');
      } else {
        _showSnackBar(
          theme,
          'PNG download is available in the web browser.',
          isDestructive: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  Future<void> _pickCustomLogo(QrStudioTheme theme) async {
    final bytes = await _platformHelper.pickLogoImageBytes();
    if (bytes == null || bytes.isEmpty) return;
    try {
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 256,
        targetHeight: 256,
      );
      final frame = await codec.getNextFrame();
      if (!mounted) return;
      setState(() {
        _customLogoImage = frame.image;
        _centerBadge = QrCenterBadgePreset.customImage;
      });
    } catch (_) {
      _showSnackBar(theme, 'Could not decode selected image.',
          isDestructive: true);
    }
  }

  Future<void> _startCameraScanner(QrStudioTheme theme) async {
    if (_isStartingCamera) return;
    setState(() {
      _isStartingCamera = true;
      _cameraError = null;
    });

    final err = await _platformHelper.startCamera(
      viewType: _cameraViewType,
      useFrontCamera: _useFrontCamera,
    );

    if (!mounted) return;

    if (err != null) {
      setState(() {
        _isStartingCamera = false;
        _isCameraRunning = false;
        _cameraError = err;
      });
      return;
    }

    setState(() {
      _isStartingCamera = false;
      _isCameraRunning = true;
    });

    _scanTimer?.cancel();
    _scanTimer = Timer.periodic(const Duration(milliseconds: 350), (_) {
      if (!_isCameraRunning || !mounted) return;
      final decoded = _platformHelper.decodeCurrentVideoFrame(_cameraViewType);
      if (decoded != null && decoded.isNotEmpty) {
        _onCodeScanned(decoded, theme);
        _stopCameraScanner();
      }
    });
  }

  void _stopCameraScanner({bool updateState = true}) {
    _scanTimer?.cancel();
    _scanTimer = null;
    _platformHelper.stopCamera(_cameraViewType);
    if (updateState && mounted) {
      setState(() {
        _isCameraRunning = false;
        _isStartingCamera = false;
      });
    }
  }

  Future<void> _pickImageToScan(QrStudioTheme theme) async {
    final outcome = await _platformHelper.pickAndDecodeImage();
    if (!mounted) return;
    switch (outcome.status) {
      case QrImageScanStatus.found:
        _onCodeScanned(outcome.data ?? '', theme);
      case QrImageScanStatus.notFound:
        _showSnackBar(
          theme,
          'No QR code detected in the selected image.',
          isDestructive: true,
        );
      case QrImageScanStatus.cancelled:
        break;
      case QrImageScanStatus.error:
        _showSnackBar(
          theme,
          outcome.errorMessage ?? 'Failed to read image.',
          isDestructive: true,
        );
    }
  }

  void _onCodeScanned(String raw, QrStudioTheme theme) {
    final parsed = QrPayloadCodec.parse(raw);
    setState(() => _scannedContent = parsed);
    _recordHistory(raw, source: QrHistorySource.scanned);
    if (_prefs.autoCopyOnScan) {
      Clipboard.setData(ClipboardData(text: raw));
      _showSnackBar(theme, 'Scanned & copied to clipboard');
    }
  }

  void _showSnackBar(
    QrStudioTheme theme,
    String message, {
    bool isDestructive = false,
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        theme.buildSnackBar(message, isDestructive: isDestructive),
      );
  }

  Future<void> _copyText(
    QrStudioTheme theme,
    String text, {
    String label = 'Copied to clipboard',
  }) async {
    await Clipboard.setData(ClipboardData(text: text));
    _showSnackBar(theme, label);
  }

  Future<void> _launchActionUrl(QrStudioTheme theme, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      _showSnackBar(theme, 'Could not open link.', isDestructive: true);
    }
  }

  void _openThemeSettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final theme = QrStudioTheme(_prefs);
            final isDark = theme.isDark;
            final accent = theme.accent;
            final primaryText = theme.primaryText;

            void applyPrefs(QrStudioPreferences next) {
              _updatePrefs(next);
              setModalState(() {});
            }

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              decoration: BoxDecoration(
                color: theme.overlaySurface,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(theme.cardRadius),
                ),
                border: Border.all(color: theme.cardBorder, width: 1.2),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: primaryText.withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(Icons.palette_rounded, color: accent, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Theme & Settings',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: primaryText,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              applyPrefs(const QrStudioPreferences()),
                          icon: Icon(
                            Icons.restart_alt_rounded,
                            size: 16,
                            color: accent,
                          ),
                          label: Text(
                            'Reset',
                            style: TextStyle(color: accent, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'APPEARANCE MODE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                        color: primaryText.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _ChoicePill(
                            label: 'Dark Studio',
                            icon: Icons.dark_mode_rounded,
                            selected: isDark,
                            accent: accent,
                            primaryText: primaryText,
                            borderColor: theme.cardBorder,
                            onTap: () =>
                                applyPrefs(_prefs.copyWith(isDark: true)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ChoicePill(
                            label: 'Clean Light',
                            icon: Icons.light_mode_rounded,
                            selected: !isDark,
                            accent: accent,
                            primaryText: primaryText,
                            borderColor: theme.cardBorder,
                            onTap: () =>
                                applyPrefs(_prefs.copyWith(isDark: false)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'UI VISUAL STYLE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                        color: primaryText.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: AppVisualStyle.values.map((style) {
                        final selected = _prefs.visualStyle == style;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: style != AppVisualStyle.values.last ? 8 : 0,
                            ),
                            child: _ChoicePill(
                              label: style.label,
                              icon: style.icon,
                              selected: selected,
                              accent: accent,
                              primaryText: primaryText,
                              borderColor: theme.cardBorder,
                              onTap: () => applyPrefs(
                                _prefs.copyWith(visualStyle: style),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'DYNAMIC BACKGROUND',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                        color: primaryText.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: DynamicBackgroundStyle.values.map((bg) {
                        final selected = _prefs.bgStyle == bg;
                        return InkWell(
                          key: ValueKey('web_bg_style_${bg.name}'),
                          onTap: () =>
                              applyPrefs(_prefs.copyWith(bgStyle: bg)),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? accent.withValues(alpha: 0.18)
                                  : primaryText.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected ? accent : theme.cardBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  bg.icon,
                                  size: 15,
                                  color: selected
                                      ? accent
                                      : primaryText.withValues(alpha: 0.65),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  bg.label,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: selected
                                        ? FontWeight.bold
                                        : FontWeight.w600,
                                    color: primaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'BACKGROUND COLOR MOOD',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                        color: primaryText.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: BackgroundPalette.values.map((palette) {
                        final selected = _prefs.bgPalette == palette;
                        return InkWell(
                          key: ValueKey('web_bg_palette_${palette.name}'),
                          onTap: () =>
                              applyPrefs(_prefs.copyWith(bgPalette: palette)),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? palette.primaryGlow.withValues(alpha: 0.18)
                                  : primaryText.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: selected
                                    ? palette.primaryGlow
                                    : theme.cardBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [
                                        palette.primaryGlow,
                                        palette.secondaryGlow,
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  palette.label,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: selected
                                        ? FontWeight.bold
                                        : FontWeight.w600,
                                    color: primaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _prefs.autoCopyOnScan,
                      activeThumbColor: accent,
                      title: Text(
                        'Auto-Copy Scanned Code',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                      onChanged: (val) =>
                          applyPrefs(_prefs.copyWith(autoCopyOnScan: val)),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = context.isMobileDevice;
    final studioTheme = QrStudioTheme(_prefs);
    final accent = studioTheme.accent;
    final primaryText = studioTheme.primaryText;

    return DynamicAppBackground(
      bgStyle: _prefs.bgStyle,
      isDark: studioTheme.isDark,
      scaffoldBg: studioTheme.scaffoldBg,
      accent: accent,
      secondaryAccent: studioTheme.secondaryAccent,
      child: Theme(
        data: studioTheme.toThemeData(),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            automaticallyImplyLeading: false,
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.qr_code_2_rounded, size: 22, color: accent),
                const SizedBox(width: 8),
                Text(
                  'QR Code Studio',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: primaryText,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                key: const ValueKey('qr_web_brightness_btn'),
                tooltip:
                    studioTheme.isDark ? 'Switch to Light' : 'Switch to Dark',
                onPressed: () =>
                    _updatePrefs(_prefs.copyWith(isDark: !studioTheme.isDark)),
                icon: Icon(
                  studioTheme.isDark
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  size: 20,
                  color: primaryText.withValues(alpha: 0.8),
                ),
              ),
              IconButton(
                key: const ValueKey('qr_web_theme_settings_btn'),
                tooltip: 'Theme & Settings',
                onPressed: _openThemeSettingsSheet,
                icon: Icon(
                  Icons.palette_rounded,
                  size: 20,
                  color: accent,
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 920;
              final mainCard = ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(isMobile ? 16 : 24),
                  decoration: BoxDecoration(
                    color: studioTheme.cardSurface,
                    borderRadius:
                        BorderRadius.circular(studioTheme.cardRadius),
                    border: Border.all(
                      color: studioTheme.cardBorder,
                      width: 1.15,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildTabSelector(studioTheme),
                      const SizedBox(height: 20),
                      if (_activeTab == _QrTab.generate)
                        _buildGeneratorSection(studioTheme)
                      else if (_activeTab == _QrTab.scan)
                        _buildScannerSection(studioTheme)
                      else
                        _buildHistorySection(studioTheme),
                    ],
                  ),
                ),
              );
              final quickLinksCard = _buildQuickLinksCard(
                studioTheme,
                isMobile: isMobile,
              );

              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 14 : 24,
                    vertical: isMobile ? 12 : 24,
                  ),
                  child: isWide
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(child: mainCard),
                            const SizedBox(width: 24),
                            SizedBox(width: 320, child: quickLinksCard),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            mainCard,
                            const SizedBox(height: 20),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: quickLinksCard,
                            ),
                          ],
                        ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTabSelector(QrStudioTheme theme) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.primaryText.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.cardBorder),
      ),
      child: Row(
        children: [
          _buildTabButton(
            theme,
            tab: _QrTab.generate,
            icon: Icons.qr_code_rounded,
            label: 'Generator',
          ),
          const SizedBox(width: 6),
          _buildTabButton(
            theme,
            tab: _QrTab.scan,
            icon: Icons.qr_code_scanner_rounded,
            label: 'Scanner',
          ),
          const SizedBox(width: 6),
          _buildTabButton(
            theme,
            tab: _QrTab.history,
            icon: Icons.history_rounded,
            label: _history.isEmpty ? 'History' : 'History (${_history.length})',
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton(
    QrStudioTheme theme, {
    required _QrTab tab,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _activeTab == tab;
    return Expanded(
      child: InkWell(
        key: ValueKey('qr_web_tab_${tab.name}'),
        onTap: () {
          if (_activeTab == tab) return;
          if (_activeTab == _QrTab.scan && _isCameraRunning) {
            _stopCameraScanner();
          }
          setState(() => _activeTab = tab);
        },
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? theme.accent.withValues(alpha: theme.isDark ? 0.2 : 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? theme.accent : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? theme.accent
                    : theme.primaryText.withValues(alpha: 0.65),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: isSelected
                        ? (theme.isDark ? Colors.white : theme.accent)
                        : theme.primaryText.withValues(alpha: 0.72),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGeneratorSection(QrStudioTheme theme) {
    final qrImage = _buildQrImage(_qrData);
    final frameText = _frameLabelCtrl.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Smart Template Chips
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: QrTemplateType.values.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final tpl = QrTemplateType.values[index];
              final selected = _template == tpl;
              return ChoiceChip(
                key: ValueKey('web_template_${tpl.name}'),
                selected: selected,
                onSelected: (_) {
                  setState(() {
                    _template = tpl;
                    _recomputeQrData();
                  });
                },
                avatar: Icon(
                  tpl.icon,
                  size: 15,
                  color: selected
                      ? theme.onAccent
                      : theme.primaryText.withValues(alpha: 0.7),
                ),
                label: Text(tpl.label),
                selectedColor: theme.accent,
                backgroundColor: theme.primaryText.withValues(alpha: 0.05),
                side: BorderSide(
                  color: selected ? theme.accent : theme.cardBorder,
                ),
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? theme.onAccent : theme.primaryText,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),

        // Template Inputs
        _buildTemplateFields(theme),
        const SizedBox(height: 18),

        // QR Code Preview Box
        Center(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _bgColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 210,
                  height: 210,
                  child: qrImage == null
                      ? Center(
                          child: Text(
                            _qrData.isEmpty
                                ? 'Fill in fields above to generate QR'
                                : 'Payload too long for QR',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : CustomPaint(
                          painter: QrStudioMatrixPainter(
                            qrImage: qrImage,
                            foregroundColor: _fgColor,
                            backgroundColor: _bgColor,
                            gradientEndColor: _fgGradientEnd,
                            gradientMode: _gradientMode,
                            moduleStyle: _moduleStyle,
                            eyeStyle: _eyeStyle,
                            centerBadge: _centerBadge,
                            customLogoImage: _customLogoImage,
                          ),
                        ),
                ),
                if (frameText.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _fgColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      frameText,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                        color: _bgColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Customize toggle
        Center(
          child: TextButton.icon(
            onPressed: () => setState(() => _showCustomize = !_showCustomize),
            icon: Icon(
              _showCustomize ? Icons.tune_rounded : Icons.palette_outlined,
              size: 16,
              color: theme.accent,
            ),
            label: Text(
              _showCustomize ? 'Hide Customize' : 'Customize QR',
              style: TextStyle(
                color: theme.accent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),

        if (_showCustomize) ...[
          const SizedBox(height: 10),
          _buildCustomizationPanel(theme),
        ],

        const SizedBox(height: 16),

        // Action Buttons
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: qrImage == null || _isDownloading
                    ? null
                    : () => _downloadQrPng(theme),
                icon: _isDownloading
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.onAccent,
                        ),
                      )
                    : const Icon(Icons.download_rounded, size: 18),
                label: Text(_isDownloading ? 'Exporting...' : 'Download PNG'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Save to History',
              onPressed: qrImage == null
                  ? null
                  : () {
                      _recordHistory(
                        _qrData,
                        source: QrHistorySource.generated,
                        favorite: true,
                      );
                      _showSnackBar(theme, 'Saved to History & Favorites');
                    },
              icon: Icon(Icons.star_outline_rounded, color: theme.accent),
            ),
            const SizedBox(width: 4),
            IconButton.outlined(
              tooltip: 'Copy Payload',
              onPressed: _qrData.isEmpty
                  ? null
                  : () => _copyText(theme, _qrData, label: 'Payload copied'),
              icon: Icon(Icons.copy_rounded, color: theme.accent, size: 19),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTemplateFields(QrStudioTheme theme) {
    switch (_template) {
      case QrTemplateType.textUrl:
        return _styledField(
          theme,
          controller: _textController,
          label: 'Text or URL',
          hint: 'Enter text or paste a URL...',
          maxLines: 2,
          suffix: IconButton(
            tooltip: 'Paste',
            icon: Icon(Icons.content_paste_rounded,
                size: 18, color: theme.accent),
            onPressed: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              if (data?.text != null) {
                _textController.text = data!.text!;
              }
            },
          ),
        );
      case QrTemplateType.wifi:
        return Column(
          children: [
            _styledField(theme,
                controller: _wifiSsidCtrl,
                label: 'Wi-Fi Network (SSID)',
                hint: 'MyHomeWiFi'),
            const SizedBox(height: 8),
            _styledField(theme,
                controller: _wifiPassCtrl,
                label: 'Password',
                hint: 'Leave blank if Open'),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final sec in const ['WPA', 'WEP', 'nopass'])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(sec == 'nopass' ? 'Open' : sec),
                      selected: _wifiSecurity == sec,
                      onSelected: (_) {
                        setState(() {
                          _wifiSecurity = sec;
                          _recomputeQrData();
                        });
                      },
                    ),
                  ),
                const Spacer(),
                FilterChip(
                  label: const Text('Hidden'),
                  selected: _wifiHidden,
                  onSelected: (v) {
                    setState(() {
                      _wifiHidden = v;
                      _recomputeQrData();
                    });
                  },
                ),
              ],
            ),
          ],
        );
      case QrTemplateType.upi:
        return Column(
          children: [
            _styledField(theme,
                controller: _upiIdCtrl,
                label: 'UPI ID',
                hint: 'name@bank'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _styledField(theme,
                      controller: _upiNameCtrl,
                      label: 'Payee Name',
                      hint: 'Studio'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _styledField(theme,
                      controller: _upiAmountCtrl,
                      label: 'Amount (₹)',
                      hint: '199'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _styledField(theme,
                controller: _upiNoteCtrl,
                label: 'Note (Optional)',
                hint: 'Payment for...'),
          ],
        );
      case QrTemplateType.vcard:
        return Column(
          children: [
            _styledField(theme,
                controller: _vcardNameCtrl,
                label: 'Full Name',
                hint: 'Siva Prasad'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _styledField(theme,
                      controller: _vcardPhoneCtrl,
                      label: 'Phone',
                      hint: '+91 98765...'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _styledField(theme,
                      controller: _vcardEmailCtrl,
                      label: 'Email',
                      hint: 'hi@domain.com'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _styledField(theme,
                controller: _vcardOrgCtrl,
                label: 'Organization (Optional)',
                hint: 'Company'),
          ],
        );
      case QrTemplateType.whatsapp:
        return Column(
          children: [
            _styledField(theme,
                controller: _waPhoneCtrl,
                label: 'WhatsApp Number (with country code)',
                hint: '+919876543210'),
            const SizedBox(height: 8),
            _styledField(theme,
                controller: _waMsgCtrl,
                label: 'Pre-filled Message',
                hint: 'Hello!'),
          ],
        );
      case QrTemplateType.email:
        return Column(
          children: [
            _styledField(theme,
                controller: _emailToCtrl,
                label: 'Recipient Email',
                hint: 'hello@example.com'),
            const SizedBox(height: 8),
            _styledField(theme,
                controller: _emailSubjectCtrl,
                label: 'Subject',
                hint: 'Inquiry'),
            const SizedBox(height: 8),
            _styledField(theme,
                controller: _emailBodyCtrl, label: 'Body', hint: 'Message...'),
          ],
        );
      case QrTemplateType.phone:
        return _styledField(theme,
            controller: _phoneCtrl,
            label: 'Phone Number',
            hint: '+91 98765 43210');
      case QrTemplateType.sms:
        return Column(
          children: [
            _styledField(theme,
                controller: _smsPhoneCtrl,
                label: 'Phone Number',
                hint: '+91 98765 43210'),
            const SizedBox(height: 8),
            _styledField(theme,
                controller: _smsMsgCtrl, label: 'Message', hint: 'Text...'),
          ],
        );
      case QrTemplateType.location:
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _styledField(theme,
                      controller: _geoLatCtrl,
                      label: 'Latitude',
                      hint: '12.9716'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _styledField(theme,
                      controller: _geoLngCtrl,
                      label: 'Longitude',
                      hint: '77.5946'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _styledField(theme,
                controller: _geoLabelCtrl,
                label: 'Place Label (Optional)',
                hint: 'Bengaluru'),
          ],
        );
    }
  }

  Widget _styledField(
    QrStudioTheme theme, {
    required TextEditingController controller,
    required String label,
    required String hint,
    int maxLines = 1,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: TextStyle(color: theme.primaryText, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(
          color: theme.primaryText.withValues(alpha: 0.72),
          fontSize: 13,
        ),
        hintStyle: TextStyle(
          color: theme.primaryText.withValues(alpha: 0.35),
          fontSize: 13,
        ),
        suffixIcon: suffix,
        filled: true,
        fillColor: theme.primaryText.withValues(alpha: 0.04),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.accent, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildCustomizationPanel(QrStudioTheme theme) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.primaryText.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(theme, 'Module Style'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: QrModuleStyle.values.map((s) {
              return ChoiceChip(
                label: Text(s.label),
                selected: _moduleStyle == s,
                onSelected: (_) => setState(() => _moduleStyle = s),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          _sectionHeader(theme, 'Corner Eye Style'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: QrEyeStyle.values.map((s) {
              return ChoiceChip(
                label: Text(s.label),
                selected: _eyeStyle == s,
                onSelected: (_) => setState(() => _eyeStyle = s),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          _sectionHeader(theme, 'Gradient Mode'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: QrGradientMode.values.map((g) {
              return ChoiceChip(
                label: Text(g.label),
                selected: _gradientMode == g,
                onSelected: (_) => setState(() => _gradientMode = g),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          _sectionHeader(theme, 'Foreground Color'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _fgColorOptions.map((c) {
              final selected = _fgColor == c;
              return GestureDetector(
                onTap: () => setState(() => _fgColor = c),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? theme.accent : Colors.white24,
                      width: selected ? 2.5 : 1,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          if (_gradientMode != QrGradientMode.none) ...[
            const SizedBox(height: 12),
            _sectionHeader(theme, 'Gradient End Color'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _fgColorOptions.map((c) {
                final selected = _fgGradientEnd == c;
                return GestureDetector(
                  onTap: () => setState(() => _fgGradientEnd = c),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? theme.accent : Colors.white24,
                        width: selected ? 2.5 : 1,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 12),
          _sectionHeader(theme, 'Background Color'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _bgColorOptions.map((c) {
              final selected = _bgColor == c;
              return GestureDetector(
                onTap: () => setState(() => _bgColor = c),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? theme.accent : Colors.black26,
                      width: selected ? 2.5 : 1,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          _sectionHeader(theme, 'Center Badge / Logo'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: QrCenterBadgePreset.values.map((preset) {
              final selected = _centerBadge == preset;
              return ChoiceChip(
                avatar: Icon(preset.icon, size: 15),
                label: Text(preset.label),
                selected: selected,
                onSelected: (_) {
                  if (preset == QrCenterBadgePreset.customImage) {
                    _pickCustomLogo(theme);
                  } else {
                    setState(() => _centerBadge = preset);
                  }
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          _styledField(
            theme,
            controller: _frameLabelCtrl,
            label: 'Frame Caption (Optional)',
            hint: 'e.g. SCAN TO PAY',
          ),
          const SizedBox(height: 12),
          _sectionHeader(theme, 'Error Correction'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in const {
                'L (7%)': QrErrorCorrectLevel.L,
                'M (15%)': QrErrorCorrectLevel.M,
                'Q (25%)': QrErrorCorrectLevel.Q,
                'H (30%)': QrErrorCorrectLevel.H,
              }.entries)
                ChoiceChip(
                  label: Text(entry.key),
                  selected: _errorCorrectLevel == entry.value,
                  onSelected: (_) =>
                      setState(() => _errorCorrectLevel = entry.value),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(QrStudioTheme theme, String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.0,
        color: theme.primaryText.withValues(alpha: 0.65),
      ),
    );
  }

  Widget _buildScannerSection(QrStudioTheme theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 270,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_isCameraRunning) ...[
                _platformHelper.buildCameraPreview(_cameraViewType),
                IgnorePointer(
                  child: CustomPaint(
                    painter: ScannerOverlayPainter(color: theme.accent),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: IconButton.filled(
                    tooltip: 'Switch Camera',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                    ),
                    onPressed: () {
                      setState(() => _useFrontCamera = !_useFrontCamera);
                      _startCameraScanner(theme);
                    },
                    icon: const Icon(
                      Icons.cameraswitch_rounded,
                      color: Colors.white,
                    ),
                  ),
                ),
              ] else
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 48,
                          color: _cameraError != null
                              ? const Color(0xFFEF4444)
                              : theme.accent,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _cameraError ??
                              'Start camera or upload an image to decode any QR code',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _isStartingCamera
                    ? null
                    : () {
                        if (_isCameraRunning) {
                          _stopCameraScanner();
                        } else {
                          _startCameraScanner(theme);
                        }
                      },
                icon: Icon(
                  _isCameraRunning
                      ? Icons.stop_rounded
                      : Icons.videocam_rounded,
                  size: 18,
                ),
                label: Text(
                  _isStartingCamera
                      ? 'Starting...'
                      : (_isCameraRunning ? 'Stop Camera' : 'Start Camera'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickImageToScan(theme),
                icon: const Icon(Icons.image_search_rounded, size: 18),
                label: const Text('Upload Image'),
              ),
            ),
          ],
        ),
        if (_scannedContent != null) ...[
          const SizedBox(height: 18),
          _buildDecodedResultCard(theme, _scannedContent!),
        ],
      ],
    );
  }

  Widget _buildDecodedResultCard(QrStudioTheme theme, ParsedQrContent parsed) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.accent.withValues(alpha: theme.isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(parsed.kind.icon, color: theme.accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      parsed.kind.label.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                        color: theme.accent,
                      ),
                    ),
                    Text(
                      parsed.summaryTitle,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: theme.primaryText,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copy Raw',
                onPressed: () => _copyText(theme, parsed.raw),
                icon: Icon(Icons.copy_rounded, size: 18, color: theme.accent),
              ),
            ],
          ),
          if (parsed.fields.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final f in parsed.fields)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 90,
                      child: Text(
                        f.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: theme.primaryText.withValues(alpha: 0.62),
                        ),
                      ),
                    ),
                    Expanded(
                      child: SelectableText(
                        f.value,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (parsed.primaryActionUrl != null ||
              parsed.copyableSecret != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (parsed.primaryActionUrl != null)
                  FilledButton.icon(
                    onPressed: () =>
                        _launchActionUrl(theme, parsed.primaryActionUrl!),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text(parsed.primaryActionLabel ?? 'Open'),
                  ),
                if (parsed.copyableSecret != null)
                  OutlinedButton.icon(
                    onPressed: () => _copyText(
                      theme,
                      parsed.copyableSecret!,
                      label: '${parsed.copyableSecretLabel ?? 'Value'} copied',
                    ),
                    icon: const Icon(Icons.key_rounded, size: 16),
                    label: Text(parsed.copyableSecretLabel ?? 'Copy Secret'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHistorySection(QrStudioTheme theme) {
    final filtered = _history.where((entry) {
      switch (_historyFilter) {
        case _HistoryFilter.all:
          return true;
        case _HistoryFilter.favorites:
          return entry.isFavorite;
        case _HistoryFilter.generated:
          return entry.source == QrHistorySource.generated;
        case _HistoryFilter.scanned:
          return entry.source == QrHistorySource.scanned;
      }
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in _HistoryFilter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            f.name[0].toUpperCase() + f.name.substring(1),
                          ),
                          selected: _historyFilter == f,
                          onSelected: (_) => setState(() => _historyFilter = f),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_history.isNotEmpty)
              IconButton(
                tooltip: 'Clear History',
                onPressed: () => _confirmClearHistory(theme),
                icon: const Icon(
                  Icons.delete_sweep_rounded,
                  color: Color(0xFFEF4444),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Column(
              children: [
                Icon(
                  Icons.history_rounded,
                  size: 42,
                  color: theme.primaryText.withValues(alpha: 0.35),
                ),
                const SizedBox(height: 8),
                Text(
                  'No QR history yet',
                  style: TextStyle(
                    fontSize: 14,
                    color: theme.primaryText.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final entry = filtered[index];
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.primaryText.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.cardBorder),
                ),
                child: Row(
                  children: [
                    Icon(entry.kind.icon, color: theme.accent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _template = QrTemplateType.textUrl;
                            _textController.text = entry.data;
                            _qrData = entry.data;
                            _activeTab = _QrTab.generate;
                          });
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: theme.primaryText,
                              ),
                            ),
                            Text(
                              '${entry.source.label} • ${entry.kind.label}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: theme.primaryText.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Favorite',
                      onPressed: () {
                        final updated = _history.map((e) {
                          if (e.id == entry.id) {
                            return e.copyWith(isFavorite: !e.isFavorite);
                          }
                          return e;
                        }).toList();
                        _saveHistory(updated);
                      },
                      icon: Icon(
                        entry.isFavorite
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: entry.isFavorite
                            ? const Color(0xFFF59E0B)
                            : theme.primaryText.withValues(alpha: 0.5),
                        size: 20,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy',
                      onPressed: () => _copyText(theme, entry.data),
                      icon: Icon(
                        Icons.copy_rounded,
                        size: 18,
                        color: theme.primaryText.withValues(alpha: 0.7),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Delete',
                      onPressed: () => _confirmDeleteEntry(theme, entry),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Future<void> _confirmDeleteEntry(
    QrStudioTheme theme,
    QrHistoryEntry entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete QR Entry?'),
        content: Text('Remove "${entry.summary}" from history?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _saveHistory(_history.where((e) => e.id != entry.id).toList());
    }
  }

  Future<void> _confirmClearHistory(QrStudioTheme theme) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All History?'),
        content: const Text(
          'This will remove all saved and scanned QR codes from this browser.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _saveHistory(<QrHistoryEntry>[]);
    }
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.primaryText,
    required this.borderColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final Color primaryText;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.18)
              : primaryText.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? accent : borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? accent : primaryText.withValues(alpha: 0.65),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                  color: primaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickLinkApp {
  const _QuickLinkApp({
    required this.keyName,
    required this.title,
    required this.url,
    required this.icon,
    required this.color,
  });

  final String keyName;
  final String title;
  final String url;
  final IconData icon;
  final Color color;
}

extension _QrQuickLinksExtension on _QrCodeScreenState {
  static const List<_QuickLinkApp> _quickLinks = [
    _QuickLinkApp(
      keyName: 'qr_code_studio',
      title: 'QR Code Studio',
      url: qrCodePlayStoreLink,
      icon: Icons.qr_code_2_rounded,
      color: Color(0xFF38BDF8),
    ),
    _QuickLinkApp(
      keyName: 'sp_video_downloader',
      title: 'SP Video Downloader',
      url: spVideoDownloaderPlayStoreLink,
      icon: Icons.download_for_offline_rounded,
      color: Color(0xFF10B981),
    ),
    _QuickLinkApp(
      keyName: 'pdf_creator',
      title: 'PDF Creator',
      url: pdfCreatorPlayStoreLink,
      icon: Icons.picture_as_pdf_rounded,
      color: Color(0xFFF43F5E),
    ),
    _QuickLinkApp(
      keyName: 'moviezapp',
      title: 'MoviezApp',
      url: moviezAppPlayStoreLink,
      icon: Icons.local_movies_rounded,
      color: Color(0xFFA855F7),
    ),
  ];

  Widget _buildQuickLinksCard(
    QrStudioTheme theme, {
    required bool isMobile,
  }) {
    final primaryText = theme.primaryText;

    return Container(
      key: const ValueKey('qr_web_quick_links_card'),
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 16 : 20),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(theme.cardRadius),
        border: Border.all(
          color: theme.cardBorder,
          width: 1.15,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.apps_rounded, size: 18, color: theme.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Quick Links',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: primaryText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Explore our apps on Google Play',
            style: TextStyle(
              fontSize: 12,
              color: primaryText.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _quickLinks.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.05,
            ),
            itemBuilder: (context, index) {
              final app = _quickLinks[index];
              return _QuickLinkTile(
                key: ValueKey('qr_quick_link_${app.keyName}'),
                app: app,
                theme: theme,
                onTap: () => _launchActionUrl(theme, app.url),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QuickLinkTile extends StatelessWidget {
  const _QuickLinkTile({
    super.key,
    required this.app,
    required this.theme,
    required this.onTap,
  });

  final _QuickLinkApp app;
  final QrStudioTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primaryText = theme.primaryText;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: primaryText.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: theme.cardBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: app.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: app.color.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Icon(
                      app.icon,
                      size: 20,
                      color: app.color,
                    ),
                  ),
                  Icon(
                    Icons.open_in_new_rounded,
                    size: 14,
                    color: primaryText.withValues(alpha: 0.45),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    app.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: primaryText,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Play Store',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: app.color,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
