import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr/qr.dart';
import 'package:qr_code_studio_mobile/models/qr_studio_models.dart';
import 'package:qr_code_studio_mobile/screens/qr_privacy_policy_screen.dart';
import 'package:qr_code_studio_mobile/screens/qr_theme_settings_screen.dart';
import 'package:qr_code_studio_mobile/services/qr_local_storage_service.dart';
import 'package:qr_code_studio_mobile/services/qr_payload_codec.dart';
import 'package:qr_code_studio_mobile/widgets/dynamic_background.dart';
import 'package:qr_code_studio_mobile/widgets/qr_studio_painter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

export 'package:qr_code_studio_mobile/models/qr_studio_models.dart';
export 'package:qr_code_studio_mobile/screens/qr_privacy_policy_screen.dart';
export 'package:qr_code_studio_mobile/screens/qr_theme_settings_screen.dart';
export 'package:qr_code_studio_mobile/services/qr_local_storage_service.dart';
export 'package:qr_code_studio_mobile/services/qr_payload_codec.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const QrCodeStudioApp());
}

class QrCodeStudioApp extends StatefulWidget {
  const QrCodeStudioApp({
    super.key,
    this.storageService,
    this.enablePlatformSideEffects = true,
    this.urlLauncherOverride,
  });

  final QrLocalStorageService? storageService;
  final bool enablePlatformSideEffects;
  final Future<bool> Function(Uri uri)? urlLauncherOverride;

  @override
  State<QrCodeStudioApp> createState() => _QrCodeStudioAppState();
}

class _QrCodeStudioAppState extends State<QrCodeStudioApp> {
  late final QrLocalStorageService _storage;
  final ValueNotifier<QrStudioPreferences> _prefsNotifier =
      ValueNotifier<QrStudioPreferences>(const QrStudioPreferences());

  QrStudioPreferences get _prefs => _prefsNotifier.value;

  @override
  void initState() {
    super.initState();
    _storage = widget.storageService ?? QrLocalStorageService();
    _loadSavedPrefs();
  }

  @override
  void dispose() {
    _prefsNotifier.dispose();
    super.dispose();
  }

  Future<void> _loadSavedPrefs() async {
    final loaded = await _storage.loadPreferences();
    if (!mounted) return;
    setState(() => _prefsNotifier.value = loaded);
  }

  void _updatePrefs(QrStudioPreferences next) {
    setState(() => _prefsNotifier.value = next);
    unawaited(_storage.savePreferences(next));
  }

  @override
  Widget build(BuildContext context) {
    final studioTheme = QrStudioTheme(_prefs);
    return MaterialApp(
      title: 'QR Code Studio',
      debugShowCheckedModeBanner: false,
      theme: studioTheme.toThemeData(),
      home: QrCodeMobileScreen(
        storageService: _storage,
        prefs: _prefs,
        prefsListenable: _prefsNotifier,
        onUpdatePrefs: _updatePrefs,
        enablePlatformSideEffects: widget.enablePlatformSideEffects,
        urlLauncherOverride: widget.urlLauncherOverride,
        scaffoldBg: studioTheme.scaffoldBg,
        primaryText: studioTheme.primaryText,
        accent: studioTheme.accent,
        secondaryAccent: studioTheme.secondaryAccent,
        cardSurface: studioTheme.cardSurface,
        cardBorder: studioTheme.cardBorder,
        cardRadius: studioTheme.cardRadius,
      ),
    );
  }
}

enum _QrTab { generate, scan, history }

enum _HistoryFilter {
  all('All'),
  favorites('Favorites'),
  scanned('Scanned'),
  generated('Generated');

  const _HistoryFilter(this.label);
  final String label;
}

class QrCodeMobileScreen extends StatefulWidget {
  const QrCodeMobileScreen({
    super.key,
    required this.storageService,
    required this.prefs,
    required this.prefsListenable,
    required this.onUpdatePrefs,
    required this.enablePlatformSideEffects,
    this.urlLauncherOverride,
    required this.scaffoldBg,
    required this.primaryText,
    required this.accent,
    required this.secondaryAccent,
    required this.cardSurface,
    required this.cardBorder,
    required this.cardRadius,
  });

  final QrLocalStorageService storageService;
  final QrStudioPreferences prefs;
  final ValueListenable<QrStudioPreferences> prefsListenable;
  final ValueChanged<QrStudioPreferences> onUpdatePrefs;
  final bool enablePlatformSideEffects;
  final Future<bool> Function(Uri uri)? urlLauncherOverride;
  final Color scaffoldBg;
  final Color primaryText;
  final Color accent;
  final Color secondaryAccent;
  final Color cardSurface;
  final Color cardBorder;
  final double cardRadius;

  @override
  State<QrCodeMobileScreen> createState() => _QrCodeMobileScreenState();
}

class _QrCodeMobileScreenState extends State<QrCodeMobileScreen> {
  static const String _packageId = 'dev.sivaprasadnk.qr_code_studio_mobile';
  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=$_packageId';
  static const MethodChannel _shareIntentChannel = MethodChannel(
    'dev.sivaprasadnk.qr_code_studio_mobile/share_intent',
  );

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

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ImagePicker _imagePicker = ImagePicker();

  // Plain text / URL controller
  final TextEditingController _textController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();

  // Structured Template Controllers
  QrTemplateType _activeTemplate = QrTemplateType.textUrl;
  final TextEditingController _wifiSsidCtrl = TextEditingController();
  final TextEditingController _wifiPassCtrl = TextEditingController();
  String _wifiSecurity = 'WPA';
  bool _wifiHidden = false;
  bool _wifiObscurePass = true;

  final TextEditingController _upiIdCtrl = TextEditingController();
  final TextEditingController _upiNameCtrl = TextEditingController();
  final TextEditingController _upiAmountCtrl = TextEditingController();
  final TextEditingController _upiNoteCtrl = TextEditingController();

  final TextEditingController _vcardNameCtrl = TextEditingController();
  final TextEditingController _vcardPhoneCtrl = TextEditingController();
  final TextEditingController _vcardEmailCtrl = TextEditingController();
  final TextEditingController _vcardOrgCtrl = TextEditingController();
  final TextEditingController _vcardWebCtrl = TextEditingController();

  final TextEditingController _waPhoneCtrl = TextEditingController();
  final TextEditingController _waMsgCtrl = TextEditingController();

  final TextEditingController _emailToCtrl = TextEditingController();
  final TextEditingController _emailSubCtrl = TextEditingController();
  final TextEditingController _emailBodyCtrl = TextEditingController();

  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _smsPhoneCtrl = TextEditingController();
  final TextEditingController _smsBodyCtrl = TextEditingController();

  final TextEditingController _geoLatCtrl = TextEditingController();
  final TextEditingController _geoLngCtrl = TextEditingController();
  final TextEditingController _geoLabelCtrl = TextEditingController();

  // Customization & Frame Label
  final TextEditingController _frameLabelCtrl = TextEditingController();
  QrModuleStyle _moduleStyle = QrModuleStyle.square;
  QrEyeStyle _eyeStyle = QrEyeStyle.square;
  QrGradientMode _gradientMode = QrGradientMode.none;
  Color _fgColor = _fgColorOptions.first;
  Color _fgGradientEndColor = const Color(0xFF0284C7);
  Color _bgColor = _bgColorOptions.first;
  int _errorCorrectLevel = QrErrorCorrectLevel.M;
  QrCenterBadgePreset _centerBadge = QrCenterBadgePreset.none;
  ui.Image? _customLogoImage;
  String _frameLabel = '';

  // Navigation & Operation state
  _QrTab _activeTab = _QrTab.generate;
  String _qrData = '';
  bool _isInputFocused = false;
  bool _isSaving = false;
  bool _isSharing = false;

  // Version & In-App Update state
  String _appVersion = '1.0.6+14';
  bool _isCheckingUpdate = false;
  String _updateStatusText = 'Check Google Play for latest version';

  // In-session review prompt state (asks at most once per session)
  bool _hasPromptedReviewThisSession = false;
  Timer? _sessionReviewTimer;

  // Scanner state
  MobileScannerController? _scannerController;
  bool _isCameraRunning = false;
  bool _torchEnabled = false;
  double _zoomScale = 0.0;
  double _baseZoomScale = 0.0;
  String? _cameraError;
  String? _scannedResult;
  String _scannedFormatLabel = 'QR Code';
  bool _scannedIsNonQrBarcode = false;

  // Local History & Favorites state
  List<QrHistoryEntry> _historyEntries = const [];
  _HistoryFilter _historyFilter = _HistoryFilter.all;
  final TextEditingController _historySearchCtrl = TextEditingController();
  String _historyQuery = '';

  bool get _isDark => widget.prefs.isDark;
  QrStudioTheme get _studioTheme => QrStudioTheme(widget.prefs);

  List<TextEditingController> get _allTemplateControllers => [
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
        _vcardWebCtrl,
        _waPhoneCtrl,
        _waMsgCtrl,
        _emailToCtrl,
        _emailSubCtrl,
        _emailBodyCtrl,
        _phoneCtrl,
        _smsPhoneCtrl,
        _smsBodyCtrl,
        _geoLatCtrl,
        _geoLngCtrl,
        _geoLabelCtrl,
      ];

  @override
  void initState() {
    super.initState();
    for (final c in _allTemplateControllers) {
      c.addListener(_recomputeQrData);
    }
    _frameLabelCtrl.addListener(() {
      if (_frameLabel != _frameLabelCtrl.text) {
        setState(() => _frameLabel = _frameLabelCtrl.text);
      }
    });
    _historySearchCtrl.addListener(() {
      final q = _historySearchCtrl.text.trim();
      if (q != _historyQuery) {
        setState(() => _historyQuery = q);
      }
    });
    _inputFocusNode.addListener(_onFocusChanged);
    _loadInitialHistory();

    if (widget.enablePlatformSideEffects) {
      _loadPackageVersion();
      _setupShareIntentChannel();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkForPlayStoreUpdate(silentOnUpToDate: true);
      });
    }
  }

  @override
  void didUpdateWidget(covariant QrCodeMobileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.prefs.scanAllBarcodes != widget.prefs.scanAllBarcodes) {
      if (_isCameraRunning) {
        unawaited(_startCameraScanner(recreateController: true));
      } else {
        unawaited(_scannerController?.dispose() ?? Future<void>.value());
        _scannerController = null;
      }
    }
  }

  Future<void> _loadInitialHistory() async {
    final loaded = await widget.storageService.loadHistory();
    if (!mounted) return;
    setState(() => _historyEntries = loaded);
  }

  void _setupShareIntentChannel() {
    _shareIntentChannel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedPayload' && call.arguments is Map) {
        await _consumeSharedPayload(
          Map<dynamic, dynamic>.from(call.arguments as Map),
        );
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final initial = await _shareIntentChannel
            .invokeMethod<Map<dynamic, dynamic>>('getInitialSharedPayload');
        if (initial != null) {
          await _consumeSharedPayload(initial);
        }
      } catch (_) {}
    });
  }

  Future<void> _consumeSharedPayload(Map<dynamic, dynamic> payload) async {
    final type = (payload['type'] as String?) ?? '';
    final value = (payload['value'] as String?) ?? '';
    if (value.isEmpty || !mounted) return;

    if (type == 'text') {
      setState(() {
        _activeTab = _QrTab.generate;
        _activeTemplate = QrTemplateType.textUrl;
        _textController.text = value;
      });
      await _recordHistory(
        data: value,
        source: QrHistorySource.generated,
        formatLabel: 'QR Code',
      );
      _showSnack('Generated QR from shared text');
    } else if (type == 'image') {
      _switchTab(_QrTab.scan);
      await _analyzeImagePath(value, fromShare: true);
    }
  }

  void _onFocusChanged() {
    if (mounted && _isInputFocused != _inputFocusNode.hasFocus) {
      setState(() => _isInputFocused = _inputFocusNode.hasFocus);
    }
  }

  void _recomputeQrData() {
    final computed = switch (_activeTemplate) {
      QrTemplateType.textUrl => _textController.text.trim(),
      QrTemplateType.wifi => QrPayloadCodec.buildWifiPayload(
          ssid: _wifiSsidCtrl.text,
          password: _wifiPassCtrl.text,
          security: _wifiSecurity,
          hidden: _wifiHidden,
        ),
      QrTemplateType.upi => QrPayloadCodec.buildUpiPayload(
          upiId: _upiIdCtrl.text,
          payeeName: _upiNameCtrl.text,
          amount: _upiAmountCtrl.text,
          note: _upiNoteCtrl.text,
        ),
      QrTemplateType.vcard => QrPayloadCodec.buildVCardPayload(
          fullName: _vcardNameCtrl.text,
          phone: _vcardPhoneCtrl.text,
          email: _vcardEmailCtrl.text,
          organization: _vcardOrgCtrl.text,
          website: _vcardWebCtrl.text,
        ),
      QrTemplateType.whatsapp => QrPayloadCodec.buildWhatsAppPayload(
          phone: _waPhoneCtrl.text,
          message: _waMsgCtrl.text,
        ),
      QrTemplateType.email => QrPayloadCodec.buildEmailPayload(
          email: _emailToCtrl.text,
          subject: _emailSubCtrl.text,
          body: _emailBodyCtrl.text,
        ),
      QrTemplateType.phone => QrPayloadCodec.buildPhonePayload(_phoneCtrl.text),
      QrTemplateType.sms => QrPayloadCodec.buildSmsPayload(
          phone: _smsPhoneCtrl.text,
          message: _smsBodyCtrl.text,
        ),
      QrTemplateType.location => QrPayloadCodec.buildLocationPayload(
          latitude: _geoLatCtrl.text,
          longitude: _geoLngCtrl.text,
          label: _geoLabelCtrl.text,
        ),
    };

    if (computed != _qrData && mounted) {
      setState(() => _qrData = computed);
    }
  }

  void _selectTemplate(QrTemplateType next) {
    if (_activeTemplate == next) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _activeTemplate = next;
    });
    _recomputeQrData();
  }

  Future<void> _recordHistory({
    required String data,
    required QrHistorySource source,
    String formatLabel = 'QR Code',
    bool isNonQrBarcode = false,
    bool markFavorite = false,
  }) async {
    final trimmed = data.trim();
    if (trimmed.isEmpty) return;

    final parsed = QrPayloadCodec.parse(
      trimmed,
      isNonQrBarcode: isNonQrBarcode,
      formatLabel: formatLabel,
    );

    final existingIdx = _historyEntries.indexWhere((e) => e.data == trimmed);
    final updated = List<QrHistoryEntry>.of(_historyEntries);

    if (existingIdx >= 0) {
      final prev = updated.removeAt(existingIdx);
      updated.insert(
        0,
        prev.copyWith(
          createdAt: DateTime.now(),
          isFavorite: markFavorite ? true : prev.isFavorite,
        ),
      );
    } else {
      updated.insert(
        0,
        QrHistoryEntry(
          id: 'qr_${DateTime.now().microsecondsSinceEpoch}',
          data: trimmed,
          source: source,
          kind: parsed.kind,
          summary: parsed.summaryTitle,
          createdAt: DateTime.now(),
          formatLabel: formatLabel,
          isFavorite: markFavorite,
        ),
      );
    }

    if (mounted) {
      setState(() => _historyEntries = updated);
    }
    await widget.storageService.saveHistory(updated);
  }

  Future<void> _toggleHistoryFavorite(String entryId) async {
    final updated = _historyEntries
        .map(
          (e) => e.id == entryId ? e.copyWith(isFavorite: !e.isFavorite) : e,
        )
        .toList();
    setState(() => _historyEntries = updated);
    await widget.storageService.saveHistory(updated);
  }

  Future<void> _deleteHistoryEntry(String entryId) async {
    final updated = _historyEntries.where((e) => e.id != entryId).toList();
    setState(() => _historyEntries = updated);
    await widget.storageService.saveHistory(updated);
  }

  Future<void> _clearHistory({bool keepFavorites = true}) async {
    final updated = keepFavorites
        ? _historyEntries.where((e) => e.isFavorite).toList()
        : <QrHistoryEntry>[];
    setState(() => _historyEntries = updated);
    await widget.storageService.saveHistory(updated);
    _showSnack(
      keepFavorites ? 'Cleared non-favorite history' : 'Cleared all history',
    );
  }

  bool _isDataFavorited(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    return _historyEntries.any((e) => e.data == trimmed && e.isFavorite);
  }

  Future<void> _toggleCurrentDataFavorite(
    String raw, {
    required QrHistorySource source,
    String formatLabel = 'QR Code',
  }) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    final idx = _historyEntries.indexWhere((e) => e.data == trimmed);
    if (idx >= 0) {
      await _toggleHistoryFavorite(_historyEntries[idx].id);
    } else {
      await _recordHistory(
        data: trimmed,
        source: source,
        formatLabel: formatLabel,
        markFavorite: true,
      );
    }
  }

  Future<void> _loadPackageVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _appVersion = info.buildNumber.isNotEmpty
            ? '${info.version}+${info.buildNumber}'
            : info.version;
      });
    } catch (_) {}
  }

  Future<void> _checkForPlayStoreUpdate({bool silentOnUpToDate = false}) async {
    if (_isCheckingUpdate) return;
    if (kIsWeb || !Platform.isAndroid) {
      if (!silentOnUpToDate) {
        _showSnack('In-app updates are supported on Android via Google Play.');
      }
      return;
    }

    setState(() {
      _isCheckingUpdate = true;
      _updateStatusText = 'Checking Google Play for updates...';
    });

    try {
      final updateInfo = await InAppUpdate.checkForUpdate();
      if (!mounted) return;

      if (updateInfo.installStatus == InstallStatus.downloaded) {
        setState(() {
          _updateStatusText = 'Update downloaded! Installing now...';
        });
        if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
          Navigator.of(context).pop();
        }
        _showSnack('Installing downloaded update...');
        await InAppUpdate.completeFlexibleUpdate();
        return;
      }

      final isUpdateAvailable = updateInfo.updateAvailability ==
              UpdateAvailability.updateAvailable ||
          updateInfo.updateAvailability ==
              UpdateAvailability.developerTriggeredUpdateInProgress;

      if (isUpdateAvailable) {
        final newVer = updateInfo.availableVersionCode != null
            ? ' (build ${updateInfo.availableVersionCode})'
            : '';
        setState(() {
          _updateStatusText =
              'Update available$newVer! Downloading & installing...';
        });
        if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
          Navigator.of(context).pop();
        }
        _showSnack('Update found$newVer! Downloading & installing...');

        if (updateInfo.immediateUpdateAllowed ||
            updateInfo.updateAvailability ==
                UpdateAvailability.developerTriggeredUpdateInProgress) {
          final immediateResult = await InAppUpdate.performImmediateUpdate();
          if (immediateResult != AppUpdateResult.success &&
              updateInfo.flexibleUpdateAllowed &&
              mounted) {
            final flexResult = await InAppUpdate.startFlexibleUpdate();
            if (flexResult == AppUpdateResult.success && mounted) {
              setState(() {
                _updateStatusText = 'Update downloaded! Installing...';
              });
              await InAppUpdate.completeFlexibleUpdate();
            }
          }
        } else if (updateInfo.flexibleUpdateAllowed) {
          final flexResult = await InAppUpdate.startFlexibleUpdate();
          if (flexResult == AppUpdateResult.success && mounted) {
            setState(() {
              _updateStatusText = 'Update downloaded! Installing...';
            });
            await InAppUpdate.completeFlexibleUpdate();
          }
        } else {
          await _openPlayStoreListing();
        }
      } else {
        setState(() {
          _updateStatusText = 'Up to date (v$_appVersion)';
        });
        if (!silentOnUpToDate) {
          _showSnack('You are on the latest version (v$_appVersion)');
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _updateStatusText = 'Tap to check on Google Play (v$_appVersion)';
      });
      if (!silentOnUpToDate) {
        if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
          Navigator.of(context).pop();
        }
        _showSnack(
          'Current version: v$_appVersion. Check Google Play for updates.',
          icon: Icons.system_update_rounded,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Update on Play Store',
            textColor: widget.accent,
            onPressed: _openPlayStoreListing,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCheckingUpdate = false);
      }
    }
  }

  Future<bool> _openPlayStoreListing({bool forReview = false}) async {
    final marketUri = Uri.parse('market://details?id=$_packageId');
    final webUri = Uri.parse(
      forReview ? '$_playStoreUrl&showAllReviews=true' : _playStoreUrl,
    );

    final override = widget.urlLauncherOverride;
    if (override != null) {
      return override(webUri);
    }

    try {
      if (!kIsWeb && Platform.isAndroid) {
        final ok = await launchUrl(
          marketUri,
          mode: LaunchMode.externalApplication,
        );
        if (ok) return true;
      }
      return await launchUrl(webUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        _showSnack('Could not open Google Play Store.');
      }
      return false;
    }
  }

  void _scheduleSessionReviewPrompt() {
    if (_hasPromptedReviewThisSession || _sessionReviewTimer != null) return;
    _sessionReviewTimer = Timer(const Duration(milliseconds: 900), () {
      _sessionReviewTimer = null;
      if (!mounted || _hasPromptedReviewThisSession) return;
      final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
      final isDrawerOpen = _scaffoldKey.currentState?.isDrawerOpen ?? false;
      final lifecycleState = WidgetsBinding.instance.lifecycleState;
      final isAppResumed =
          lifecycleState == null || lifecycleState == AppLifecycleState.resumed;
      if (!isCurrentRoute ||
          isDrawerOpen ||
          !isAppResumed ||
          _isCameraRunning ||
          _isSaving ||
          _isSharing) {
        return;
      }
      FocusManager.instance.primaryFocus?.unfocus();
      unawaited(_confirmAndRateApp());
    });
  }

  Future<void> _confirmAndRateApp() async {
    _hasPromptedReviewThisSession = true;
    _sessionReviewTimer?.cancel();
    _sessionReviewTimer = null;

    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }

    final studioTheme = _studioTheme;
    final accent = widget.accent;
    final primaryText = widget.primaryText;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        key: const ValueKey('rate_app_confirm_dialog'),
        backgroundColor: studioTheme.overlaySurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(widget.cardRadius),
          side: BorderSide(color: widget.cardBorder, width: 1.2),
        ),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(studioTheme.buttonRadius),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                ),
              ),
              child: const Icon(
                Icons.star_rounded,
                color: Color(0xFFF59E0B),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Rate QR Code Studio?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryText,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                5,
                (_) => const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 3),
                  child: Icon(
                    Icons.star_rounded,
                    color: Color(0xFFF59E0B),
                    size: 26,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Enjoying QR Code Studio? Would you like to open Google Play Store to add a rating and review?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.38,
                color: primaryText.withValues(alpha: 0.78),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            key: const ValueKey('rate_app_cancel_btn'),
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(
              'Not Now',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: primaryText.withValues(alpha: 0.75),
              ),
            ),
          ),
          FilledButton.icon(
            key: const ValueKey('rate_app_confirm_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: studioTheme.onAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(studioTheme.buttonRadius),
              ),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            icon: const Icon(Icons.rate_review_rounded, size: 17),
            label: const Text(
              'Add Review',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _openPlayStoreListing(forReview: true);
    }
  }

  @override
  void dispose() {
    _sessionReviewTimer?.cancel();
    _stopCameraScanner();
    _scannerController?.dispose();
    _customLogoImage?.dispose();
    _inputFocusNode.removeListener(_onFocusChanged);
    _inputFocusNode.dispose();
    for (final c in _allTemplateControllers) {
      c.removeListener(_recomputeQrData);
      c.dispose();
    }
    _frameLabelCtrl.dispose();
    _historySearchCtrl.dispose();
    super.dispose();
  }

  void _switchTab(_QrTab tab) {
    if (_activeTab == tab) return;
    if (tab != _QrTab.scan) {
      _stopCameraScanner();
    }
    setState(() => _activeTab = tab);
  }

  void _resetCustomization() {
    setState(() {
      _moduleStyle = QrModuleStyle.square;
      _eyeStyle = QrEyeStyle.square;
      _gradientMode = QrGradientMode.none;
      _fgColor = _fgColorOptions.first;
      _fgGradientEndColor = const Color(0xFF0284C7);
      _bgColor = _bgColorOptions.first;
      _errorCorrectLevel = QrErrorCorrectLevel.M;
      _centerBadge = QrCenterBadgePreset.none;
      _frameLabelCtrl.clear();
      _frameLabel = '';
    });
  }

  Future<void> _pickCustomCenterLogo({VoidCallback? onUpdated}) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _customLogoImage?.dispose();
        _customLogoImage = frame.image;
        _centerBadge = QrCenterBadgePreset.customImage;
        _errorCorrectLevel = QrErrorCorrectLevel.H;
      });
      onUpdated?.call();
      _showSnack('Custom center logo applied');
    } catch (e) {
      _showSnack('Could not load logo image: $e');
    }
  }

  List<BarcodeFormat> get _effectiveScannerFormats =>
      widget.prefs.scanAllBarcodes
          ? const [BarcodeFormat.all]
          : const [BarcodeFormat.qrCode];

  String _formatBarcodeTypeName(BarcodeFormat fmt) {
    return switch (fmt) {
      BarcodeFormat.qrCode => 'QR Code',
      BarcodeFormat.ean13 => 'EAN-13',
      BarcodeFormat.ean8 => 'EAN-8',
      BarcodeFormat.upcA => 'UPC-A',
      BarcodeFormat.upcE => 'UPC-E',
      BarcodeFormat.code128 => 'Code 128',
      BarcodeFormat.code39 => 'Code 39',
      BarcodeFormat.code93 => 'Code 93',
      BarcodeFormat.dataMatrix => 'DataMatrix',
      BarcodeFormat.pdf417 => 'PDF417',
      BarcodeFormat.aztec => 'Aztec',
      BarcodeFormat.codabar => 'Codabar',
      BarcodeFormat.itf14 => 'ITF-14',
      _ => 'Barcode',
    };
  }

  Future<void> _startCameraScanner({bool recreateController = false}) async {
    if (recreateController) {
      await _stopCameraScanner();
      await _scannerController?.dispose();
      _scannerController = null;
    }
    _scannerController ??= MobileScannerController(
      autoStart: true,
      formats: _effectiveScannerFormats,
      detectionSpeed: DetectionSpeed.normal,
    );
    if (!mounted) return;
    setState(() {
      _cameraError = null;
      _isCameraRunning = true;
      _torchEnabled = false;
      _zoomScale = 0.0;
    });
  }

  Future<void> _stopCameraScanner() async {
    if (mounted && _isCameraRunning) {
      setState(() {
        _isCameraRunning = false;
        _torchEnabled = false;
        _zoomScale = 0.0;
      });
    }
    try {
      await _scannerController?.stop();
    } catch (_) {}
  }

  void _setCameraZoom(double next) {
    final clamped = next.clamp(0.0, 1.0);
    if ((clamped - _zoomScale).abs() < 0.005 &&
        !(clamped == 0.0 && _zoomScale != 0.0) &&
        !(clamped == 1.0 && _zoomScale != 1.0)) {
      return;
    }
    setState(() => _zoomScale = clamped);
    final controller = _scannerController;
    if (controller != null) {
      unawaited(controller.setZoomScale(clamped).catchError((_) {}));
    }
  }

  void _onBarcodeDetect(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.isNotEmpty) {
        final fmtLabel = _formatBarcodeTypeName(barcode.format);
        final nonQr = barcode.format != BarcodeFormat.qrCode &&
            barcode.format != BarcodeFormat.unknown;
        _onCodeDetected(
          raw,
          formatLabel: fmtLabel,
          isNonQrBarcode: nonQr,
        );
        break;
      }
    }
  }

  void _onCodeDetected(
    String value, {
    String formatLabel = 'QR Code',
    bool isNonQrBarcode = false,
  }) {
    _stopCameraScanner();
    if (widget.prefs.hapticOnScan) {
      HapticFeedback.mediumImpact();
    }
    if (widget.prefs.autoCopyOnScan) {
      Clipboard.setData(ClipboardData(text: value));
    }

    setState(() {
      _scannedResult = value;
      _scannedFormatLabel = formatLabel;
      _scannedIsNonQrBarcode = isNonQrBarcode;
      _cameraError = null;
    });

    unawaited(
      _recordHistory(
        data: value,
        source: QrHistorySource.scanned,
        formatLabel: formatLabel,
        isNonQrBarcode: isNonQrBarcode,
      ),
    );

    _showSnack(
      widget.prefs.autoCopyOnScan
          ? '$formatLabel scanned & copied to clipboard'
          : '$formatLabel scanned successfully',
    );
    _scheduleSessionReviewPrompt();
  }

  Future<void> _scanFromGalleryImage() async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );
      if (file == null) return;
      await _analyzeImagePath(file.path);
    } catch (e) {
      if (mounted) {
        _showSnack('Could not scan image: $e');
      }
    }
  }

  Future<void> _analyzeImagePath(
    String imagePath, {
    bool fromShare = false,
  }) async {
    try {
      _scannerController ??= MobileScannerController(
        autoStart: false,
        formats: _effectiveScannerFormats,
        detectionSpeed: DetectionSpeed.normal,
      );
      final BarcodeCapture? capture = await _scannerController!.analyzeImage(
        imagePath,
        formats: _effectiveScannerFormats,
      );
      if (!mounted) return;

      if (capture != null && capture.barcodes.isNotEmpty) {
        final first = capture.barcodes.first;
        final code = first.rawValue;
        if (code != null && code.isNotEmpty) {
          final fmtLabel = _formatBarcodeTypeName(first.format);
          final nonQr = first.format != BarcodeFormat.qrCode &&
              first.format != BarcodeFormat.unknown;
          _onCodeDetected(
            code,
            formatLabel: fmtLabel,
            isNonQrBarcode: nonQr,
          );
          return;
        }
      }
      _showSnack(
        fromShare
            ? 'No QR code or barcode detected in shared image.'
            : 'No QR code or barcode detected in the selected image.',
      );
    } catch (e) {
      if (mounted) {
        _showSnack('Could not decode image: $e');
      }
    }
  }

  Future<Uint8List?> _renderCurrentQrPng({int size = 1024}) {
    return renderQrStudioPngBytes(
      data: _qrData,
      errorCorrectLevel: _errorCorrectLevel,
      foregroundColor: _fgColor,
      backgroundColor: _bgColor,
      gradientEndColor: _fgGradientEndColor,
      gradientMode: _gradientMode,
      moduleStyle: _moduleStyle,
      eyeStyle: _eyeStyle,
      centerBadge: _centerBadge,
      customLogoImage: _customLogoImage,
      frameLabel: _frameLabel,
      qrSize: size,
    );
  }

  Future<void> _saveQrToGallery() async {
    if (_qrData.isEmpty || _isSaving) return;
    setState(() => _isSaving = true);

    try {
      final pngBytes = await _renderCurrentQrPng();
      if (pngBytes == null) {
        _showSnack('Failed to render QR image.');
        return;
      }
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      await Gal.putImageBytes(pngBytes, name: 'qrcode_$timestamp');
      await _recordHistory(
        data: _qrData,
        source: QrHistorySource.generated,
      );
      if (!mounted) return;
      _showSnack('QR code saved to Gallery & History');
      _scheduleSessionReviewPrompt();
    } catch (_) {
      if (mounted) {
        _showSnack('Could not save QR code to Gallery.');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _shareQrImage([BuildContext? buttonContext]) async {
    if (_qrData.isEmpty || _isSharing) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSharing = true);

    try {
      final pngBytes = await _renderCurrentQrPng();
      if (pngBytes == null) {
        if (mounted) {
          setState(() => _isSharing = false);
          _showSnack('Failed to render QR image.');
        }
        return;
      }
      await _recordHistory(
        data: _qrData,
        source: QrHistorySource.generated,
      );
      final dir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${dir.path}/qrcode_$timestamp.png');
      await file.writeAsBytes(pngBytes, flush: true);

      Rect? shareOrigin;
      if (buttonContext != null && buttonContext.mounted) {
        final box = buttonContext.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) {
          shareOrigin = box.localToGlobal(Offset.zero) & box.size;
        }
      }

      if (mounted) {
        setState(() => _isSharing = false);
      }

      final shareResult = await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
              mimeType: 'image/png',
              name: 'qrcode_$timestamp.png',
            ),
          ],
          text: 'Shared via QR Code Studio - $_playStoreUrl',
          title: 'QR Code Studio',
          sharePositionOrigin: shareOrigin,
        ),
      );
      if (shareResult.status != ShareResultStatus.dismissed) {
        _scheduleSessionReviewPrompt();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isSharing = false);
        _showSnack('Could not share QR code.');
      }
    }
  }

  void _openPayloadInGenerator(String rawData) {
    setState(() {
      _activeTemplate = QrTemplateType.textUrl;
      _textController.text = rawData;
      _qrData = rawData.trim();
      _activeTab = _QrTab.generate;
    });
    _stopCameraScanner();
  }

  void _openThemeSettingsScreen() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QrThemeSettingsScreen(
          prefsListenable: widget.prefsListenable,
          onUpdatePrefs: widget.onUpdatePrefs,
        ),
      ),
    );
  }

  Future<void> _openCustomizeQrSheet(Color accent, Color primaryText) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final sheetBg = _studioTheme.overlaySurface;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            void syncState(VoidCallback fn) {
              setState(fn);
              setSheetState(() {});
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.78,
                  maxWidth: 540,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: sheetBg,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(widget.cardRadius),
                    ),
                    border: Border.all(color: widget.cardBorder, width: 1.2),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 10),
                        Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: primaryText.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                          child: Row(
                            children: [
                              Icon(
                                Icons.palette_outlined,
                                size: 20,
                                color: accent,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Customize QR Style',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: primaryText,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  _resetCustomization();
                                  setSheetState(() {});
                                },
                                child: Text(
                                  'Reset',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: accent,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Done',
                                onPressed: () => Navigator.of(sheetCtx).pop(),
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 20,
                                  color: primaryText.withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(color: widget.cardBorder, height: 1),
                        Flexible(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                            child: _buildCustomizationPanel(
                              accent,
                              primaryText,
                              onStateMutation: syncState,
                              onSheetRefresh: () => setSheetState(() {}),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openPortfolioWebsite() async {
    await _launchExternalUrl('https://sivaprasadnk.dev');
  }

  void _openPrivacyPolicy() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QrPrivacyPolicyScreen(
          prefsListenable: widget.prefsListenable,
        ),
      ),
    );
  }

  Future<void> _launchExternalUrl(String url) async {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed) ?? Uri.tryParse(Uri.encodeFull(trimmed));
    if (uri == null) {
      if (mounted) _showSnack('Invalid link format');
      return;
    }
    final override = widget.urlLauncherOverride;
    if (override != null) {
      await override(uri);
      return;
    }
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      if (mounted) _showSnack('No app found to open this link');
    }
  }

  void _showSnack(
    String message, {
    IconData? icon,
    bool? isDestructive,
    Duration duration = const Duration(seconds: 2),
    SnackBarAction? action,
  }) {
    if (!mounted) return;
    final lower = message.toLowerCase();
    final destructive = isDestructive ??
        (lower.startsWith('could not') ||
            lower.startsWith('failed') ||
            lower.startsWith('invalid') ||
            lower.startsWith('no '));

    final resolvedIcon = icon ??
        (destructive
            ? Icons.error_outline_rounded
            : lower.contains('copied')
                ? Icons.copy_rounded
                : lower.contains('saved')
                    ? Icons.download_done_rounded
                    : (lower.contains('removed') || lower.contains('cleared'))
                        ? Icons.delete_outline_rounded
                        : lower.contains('scanned')
                            ? Icons.qr_code_scanner_rounded
                            : (lower.contains('favorite') ||
                                    lower.contains('starred'))
                                ? Icons.star_rounded
                                : Icons.check_circle_outline_rounded);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        _studioTheme.buildSnackBar(
          message,
          icon: resolvedIcon,
          isDestructive: destructive,
          duration: duration,
          action: action,
        ),
      );
  }

  // ---------------------------------------------------------------------------
  // Build Methods
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final primaryText = widget.primaryText;

    return DynamicAppBackground(
      bgStyle: widget.prefs.bgStyle,
      isDark: _isDark,
      scaffoldBg: widget.scaffoldBg,
      accent: accent,
      secondaryAccent: widget.secondaryAccent,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: Colors.transparent,
        drawer: _buildAppDrawer(accent, primaryText),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: primaryText),
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.qr_code_2_rounded,
                  size: 22,
                  color: primaryText,
                ),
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
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Container(
                  width: double.infinity,
                  height: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: widget.cardSurface,
                    borderRadius: BorderRadius.circular(widget.cardRadius),
                    border: Border.all(
                      color: widget.cardBorder,
                      width: 1.1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildTabSelector(accent, primaryText),
                      const SizedBox(height: 14),
                      Expanded(
                        child: switch (_activeTab) {
                          _QrTab.generate =>
                            _buildGeneratorSection(accent, primaryText),
                          _QrTab.scan =>
                            _buildScannerSection(accent, primaryText),
                          _QrTab.history =>
                            _buildHistorySection(accent, primaryText),
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabSelector(Color accent, Color primaryText) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: primaryText.withValues(alpha: _isDark ? 0.06 : 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabPillButton(
              key: const ValueKey('tab_generate'),
              label: 'Generator',
              icon: Icons.qr_code_rounded,
              selected: _activeTab == _QrTab.generate,
              accent: accent,
              primaryText: primaryText,
              isDark: _isDark,
              onTap: () => _switchTab(_QrTab.generate),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _TabPillButton(
              key: const ValueKey('tab_scan'),
              label: 'Scanner',
              icon: Icons.qr_code_scanner_rounded,
              selected: _activeTab == _QrTab.scan,
              accent: accent,
              primaryText: primaryText,
              isDark: _isDark,
              onTap: () => _switchTab(_QrTab.scan),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _TabPillButton(
              key: const ValueKey('tab_history'),
              label: 'History',
              badgeCount: _historyEntries.length,
              icon: Icons.history_rounded,
              selected: _activeTab == _QrTab.history,
              accent: accent,
              primaryText: primaryText,
              isDark: _isDark,
              onTap: () => _switchTab(_QrTab.history),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Generator Tab (Smart Templates + Live Preview + Customizer)
  // ---------------------------------------------------------------------------

  Widget _buildGeneratorSection(Color accent, Color primaryText) {
    final effectiveEc = _centerBadge != QrCenterBadgePreset.none
        ? QrErrorCorrectLevel.H
        : _errorCorrectLevel;

    QrImage? qrImage;
    String? qrGenerationError;
    if (_qrData.isNotEmpty) {
      try {
        final code = QrCode.fromData(
          data: _qrData,
          errorCorrectLevel: effectiveEc,
        );
        qrImage = QrImage(code);
      } catch (_) {
        qrGenerationError = 'Text is too long to encode into a QR code.';
      }
    }

    final isSavedFav = _isDataFavorited(_qrData);

    Widget buildPreviewCard() {
      return Container(
        width: 232,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: qrImage != null ? _bgColor : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: widget.cardBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: qrImage != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 204,
                    height: 204,
                    child: CustomPaint(
                      size: const Size(204, 204),
                      painter: QrStudioMatrixPainter(
                        qrImage: qrImage,
                        foregroundColor: _fgColor,
                        backgroundColor: _bgColor,
                        gradientEndColor: _fgGradientEndColor,
                        gradientMode: _gradientMode,
                        moduleStyle: _moduleStyle,
                        eyeStyle: _eyeStyle,
                        centerBadge: _centerBadge,
                        customLogoImage: _customLogoImage,
                        quietZoneModules: 2,
                      ),
                    ),
                  ),
                  if (_frameLabel.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      key: const ValueKey('qr_preview_frame_banner'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        gradient: _gradientMode != QrGradientMode.none
                            ? LinearGradient(
                                colors: [_fgColor, _fgGradientEndColor],
                              )
                            : null,
                        color: _gradientMode == QrGradientMode.none
                            ? _fgColor
                            : null,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _frameLabel.trim().toUpperCase(),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                          color: _bgColor,
                        ),
                      ),
                    ),
                  ],
                ],
              )
            : SizedBox(
                height: 204,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      qrGenerationError ??
                          'Type any text above to generate QR',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
      );
    }

    Widget buildTemplateStrip() {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: QrTemplateType.values.map((tpl) {
            final selected = _activeTemplate == tpl;
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InkWell(
                key: ValueKey('template_chip_${tpl.name}'),
                onTap: () => _selectTemplate(tpl),
                borderRadius: BorderRadius.circular(999),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? accent.withValues(alpha: _isDark ? 0.22 : 0.14)
                        : primaryText.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected ? accent : widget.cardBorder,
                      width: selected ? 1.3 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tpl.icon,
                        size: 14,
                        color: selected
                            ? accent
                            : primaryText.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        tpl.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.w600,
                          color: selected
                              ? (_isDark ? Colors.white : accent)
                              : primaryText.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      );
    }

    Widget buildCustomizeButton() {
      return Center(
        child: TextButton.icon(
          key: const ValueKey('toggle_customize_btn'),
          onPressed: () => _openCustomizeQrSheet(accent, primaryText),
          style: TextButton.styleFrom(
            foregroundColor: accent,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          icon: const Icon(Icons.palette_outlined, size: 17),
          label: Text(
            'Customize QR',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ),
      );
    }

    Widget buildActionRow() {
      return Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed:
                  (qrImage != null && !_isSaving) ? _saveQrToGallery : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor:
                    _isDark ? const Color(0xFF090D16) : Colors.white,
                disabledBackgroundColor: accent.withValues(alpha: 0.25),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded, size: 20),
              label: Text(
                _isSaving ? 'Saving...' : 'Download QR (PNG)',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Builder(
            builder: (buttonContext) => IconButton.outlined(
              tooltip: 'Share QR Image',
              onPressed:
                  qrImage != null ? () => _shareQrImage(buttonContext) : null,
              style: IconButton.styleFrom(
                padding: const EdgeInsets.all(11),
                side: BorderSide(color: widget.cardBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _isSharing
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accent,
                      ),
                    )
                  : Icon(
                      Icons.share_rounded,
                      size: 18,
                      color: qrImage != null
                          ? primaryText
                          : primaryText.withValues(alpha: 0.35),
                    ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.outlined(
            key: const ValueKey('save_to_history_btn'),
            tooltip:
                isSavedFav ? 'Favorited in History' : 'Save to Favorites',
            onPressed: _qrData.isNotEmpty
                ? () async {
                    await _toggleCurrentDataFavorite(
                      _qrData,
                      source: QrHistorySource.generated,
                    );
                    _showSnack(
                      isSavedFav
                          ? 'Removed from Favorites'
                          : 'Saved QR to Favorites',
                    );
                  }
                : null,
            style: IconButton.styleFrom(
              padding: const EdgeInsets.all(11),
              side: BorderSide(
                color:
                    isSavedFav ? const Color(0xFFF59E0B) : widget.cardBorder,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: Icon(
              isSavedFav ? Icons.star_rounded : Icons.star_border_rounded,
              size: 19,
              color: isSavedFav
                  ? const Color(0xFFF59E0B)
                  : (_qrData.isNotEmpty
                      ? primaryText
                      : primaryText.withValues(alpha: 0.35)),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.outlined(
            tooltip: 'Copy payload',
            onPressed: _qrData.isNotEmpty
                ? () {
                    Clipboard.setData(ClipboardData(text: _qrData));
                    unawaited(
                      _recordHistory(
                        data: _qrData,
                        source: QrHistorySource.generated,
                      ),
                    );
                    _showSnack('Payload copied to clipboard');
                    _scheduleSessionReviewPrompt();
                  }
                : null,
            style: IconButton.styleFrom(
              padding: const EdgeInsets.all(11),
              side: BorderSide(color: widget.cardBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: Icon(
              Icons.copy_rounded,
              size: 18,
              color: _qrData.isNotEmpty
                  ? primaryText
                  : primaryText.withValues(alpha: 0.35),
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // When soft keyboard shrinks available card height below 360dp,
        // fallback cleanly so active text inputs never overflow.
        if (constraints.maxHeight < 360) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                buildTemplateStrip(),
                const SizedBox(height: 10),
                _buildActiveTemplateForm(accent, primaryText),
                const SizedBox(height: 12),
                Center(child: buildPreviewCard()),
                const SizedBox(height: 8),
                buildCustomizeButton(),
                const SizedBox(height: 8),
                buildActionRow(),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            buildTemplateStrip(),
            const SizedBox(height: 10),
            _buildActiveTemplateForm(accent, primaryText),
            const SizedBox(height: 10),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: buildPreviewCard(),
                ),
              ),
            ),
            const SizedBox(height: 6),
            buildCustomizeButton(),
            const SizedBox(height: 8),
            buildActionRow(),
          ],
        );
      },
    );
  }

  Widget _buildActiveTemplateForm(Color accent, Color primaryText) {
    switch (_activeTemplate) {
      case QrTemplateType.textUrl:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Text or URL',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: primaryText.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => _inputFocusNode.requestFocus(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                constraints: const BoxConstraints(minHeight: 50),
                padding: const EdgeInsets.only(
                  left: 14,
                  right: 6,
                  top: 4,
                  bottom: 4,
                ),
                decoration: BoxDecoration(
                  color: primaryText.withValues(alpha: _isDark ? 0.05 : 0.04),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isInputFocused ? accent : widget.cardBorder,
                    width: _isInputFocused ? 1.4 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('qr_text_input'),
                        controller: _textController,
                        focusNode: _inputFocusNode,
                        minLines: 1,
                        maxLines: 3,
                        textAlignVertical: TextAlignVertical.center,
                        style: TextStyle(
                          fontSize: 15.5,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          hintText: 'Enter text or paste a URL...',
                          hintStyle: TextStyle(
                            fontSize: 14.5,
                            height: 1.3,
                            color: primaryText.withValues(alpha: 0.42),
                          ),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 10),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Paste',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.content_paste_rounded,
                        size: 18,
                        color: primaryText.withValues(alpha: 0.65),
                      ),
                      onPressed: () async {
                        final data = await Clipboard.getData('text/plain');
                        if (data?.text != null && data!.text!.isNotEmpty) {
                          _textController.text = data.text!;
                        }
                      },
                    ),
                    if (_qrData.isNotEmpty)
                      IconButton(
                        tooltip: 'Clear',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: primaryText.withValues(alpha: 0.65),
                        ),
                        onPressed: () => _textController.clear(),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );

      case QrTemplateType.wifi:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStyledField(
              key: const ValueKey('wifi_ssid_input'),
              controller: _wifiSsidCtrl,
              label: 'Wi-Fi Network Name (SSID)',
              hint: 'e.g. Home_Fiber_5G',
              icon: Icons.wifi_rounded,
              accent: accent,
              primaryText: primaryText,
            ),
            const SizedBox(height: 8),
            if (_wifiSecurity != 'nopass') ...[
              _buildStyledField(
                key: const ValueKey('wifi_pass_input'),
                controller: _wifiPassCtrl,
                label: 'Password',
                hint: 'Enter Wi-Fi password',
                icon: Icons.lock_outline_rounded,
                accent: accent,
                primaryText: primaryText,
                obscureText: _wifiObscurePass,
                suffix: IconButton(
                  tooltip: _wifiObscurePass ? 'Show' : 'Hide',
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      setState(() => _wifiObscurePass = !_wifiObscurePass),
                  icon: Icon(
                    _wifiObscurePass
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                    color: primaryText.withValues(alpha: 0.65),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                for (final sec in const [
                  ('WPA/WPA2', 'WPA'),
                  ('WEP', 'WEP'),
                  ('Open', 'nopass'),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _MiniOptionButton(
                        label: sec.$1,
                        selected: _wifiSecurity == sec.$2,
                        accent: accent,
                        primaryText: primaryText,
                        borderColor: widget.cardBorder,
                        onTap: () {
                          setState(() => _wifiSecurity = sec.$2);
                          _recomputeQrData();
                        },
                      ),
                    ),
                  ),
                Expanded(
                  child: _MiniOptionButton(
                    label: 'Hidden',
                    selected: _wifiHidden,
                    accent: accent,
                    primaryText: primaryText,
                    borderColor: widget.cardBorder,
                    onTap: () {
                      setState(() => _wifiHidden = !_wifiHidden);
                      _recomputeQrData();
                    },
                  ),
                ),
              ],
            ),
          ],
        );

      case QrTemplateType.upi:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStyledField(
              key: const ValueKey('upi_id_input'),
              controller: _upiIdCtrl,
              label: 'UPI ID (VPA)',
              hint: 'e.g. merchant@okaxis',
              icon: Icons.currency_rupee_rounded,
              accent: accent,
              primaryText: primaryText,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: _buildStyledField(
                    key: const ValueKey('upi_name_input'),
                    controller: _upiNameCtrl,
                    label: 'Payee Name',
                    hint: 'e.g. Siva Prasad',
                    icon: Icons.person_outline_rounded,
                    accent: accent,
                    primaryText: primaryText,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: _buildStyledField(
                    key: const ValueKey('upi_amount_input'),
                    controller: _upiAmountCtrl,
                    label: 'Amount (₹)',
                    hint: 'Optional',
                    icon: Icons.payments_outlined,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    accent: accent,
                    primaryText: primaryText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildStyledField(
              key: const ValueKey('upi_note_input'),
              controller: _upiNoteCtrl,
              label: 'Payment Note (Optional)',
              hint: 'e.g. Coffee / Order #42',
              icon: Icons.edit_note_rounded,
              accent: accent,
              primaryText: primaryText,
            ),
          ],
        );

      case QrTemplateType.vcard:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStyledField(
              key: const ValueKey('vcard_name_input'),
              controller: _vcardNameCtrl,
              label: 'Full Name',
              hint: 'e.g. Sivaprasad NK',
              icon: Icons.person_outline_rounded,
              accent: accent,
              primaryText: primaryText,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildStyledField(
                    key: const ValueKey('vcard_phone_input'),
                    controller: _vcardPhoneCtrl,
                    label: 'Phone',
                    hint: '+91 9876543210',
                    icon: Icons.call_outlined,
                    keyboardType: TextInputType.phone,
                    accent: accent,
                    primaryText: primaryText,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStyledField(
                    key: const ValueKey('vcard_org_input'),
                    controller: _vcardOrgCtrl,
                    label: 'Company',
                    hint: 'Optional',
                    icon: Icons.business_outlined,
                    accent: accent,
                    primaryText: primaryText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildStyledField(
                    key: const ValueKey('vcard_email_input'),
                    controller: _vcardEmailCtrl,
                    label: 'Email',
                    hint: 'hello@example.com',
                    icon: Icons.alternate_email_rounded,
                    keyboardType: TextInputType.emailAddress,
                    accent: accent,
                    primaryText: primaryText,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStyledField(
                    key: const ValueKey('vcard_web_input'),
                    controller: _vcardWebCtrl,
                    label: 'Website',
                    hint: 'https://example.com',
                    icon: Icons.language_rounded,
                    keyboardType: TextInputType.url,
                    accent: accent,
                    primaryText: primaryText,
                  ),
                ),
              ],
            ),
          ],
        );

      case QrTemplateType.whatsapp:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStyledField(
              key: const ValueKey('wa_phone_input'),
              controller: _waPhoneCtrl,
              label: 'WhatsApp Number (with country code)',
              hint: 'e.g. 919876543210',
              icon: Icons.chat_bubble_outline_rounded,
              keyboardType: TextInputType.phone,
              accent: accent,
              primaryText: primaryText,
            ),
            const SizedBox(height: 8),
            _buildStyledField(
              key: const ValueKey('wa_msg_input'),
              controller: _waMsgCtrl,
              label: 'Pre-filled Message (Optional)',
              hint: 'Hi! Let\'s connect.',
              icon: Icons.message_outlined,
              accent: accent,
              primaryText: primaryText,
            ),
          ],
        );

      case QrTemplateType.email:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStyledField(
              controller: _emailToCtrl,
              label: 'Recipient Email',
              hint: 'contact@example.com',
              icon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
              accent: accent,
              primaryText: primaryText,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildStyledField(
                    controller: _emailSubCtrl,
                    label: 'Subject',
                    hint: 'Project Inquiry',
                    icon: Icons.subject_rounded,
                    accent: accent,
                    primaryText: primaryText,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStyledField(
                    controller: _emailBodyCtrl,
                    label: 'Message',
                    hint: 'Write message...',
                    icon: Icons.notes_rounded,
                    accent: accent,
                    primaryText: primaryText,
                  ),
                ),
              ],
            ),
          ],
        );

      case QrTemplateType.phone:
        return _buildStyledField(
          controller: _phoneCtrl,
          label: 'Phone Number',
          hint: '+91 9876543210',
          icon: Icons.call_outlined,
          keyboardType: TextInputType.phone,
          accent: accent,
          primaryText: primaryText,
        );

      case QrTemplateType.sms:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStyledField(
              controller: _smsPhoneCtrl,
              label: 'Recipient Phone Number',
              hint: '+91 9876543210',
              icon: Icons.sms_outlined,
              keyboardType: TextInputType.phone,
              accent: accent,
              primaryText: primaryText,
            ),
            const SizedBox(height: 8),
            _buildStyledField(
              controller: _smsBodyCtrl,
              label: 'SMS Text (Optional)',
              hint: 'Enter text message...',
              icon: Icons.short_text_rounded,
              accent: accent,
              primaryText: primaryText,
            ),
          ],
        );

      case QrTemplateType.location:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildStyledField(
                    controller: _geoLatCtrl,
                    label: 'Latitude',
                    hint: '9.9312',
                    icon: Icons.my_location_rounded,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    accent: accent,
                    primaryText: primaryText,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStyledField(
                    controller: _geoLngCtrl,
                    label: 'Longitude',
                    hint: '76.2673',
                    icon: Icons.explore_outlined,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    accent: accent,
                    primaryText: primaryText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildStyledField(
              controller: _geoLabelCtrl,
              label: 'Place Label (Optional)',
              hint: 'e.g. Kochi Studio',
              icon: Icons.place_outlined,
              accent: accent,
              primaryText: primaryText,
            ),
          ],
        );
    }
  }

  Widget _buildStyledField({
    Key? key,
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required Color accent,
    required Color primaryText,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: primaryText.withValues(alpha: 0.74),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 2),
          decoration: BoxDecoration(
            color: primaryText.withValues(alpha: _isDark ? 0.05 : 0.04),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: widget.cardBorder),
          ),
          child: Row(
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: key,
                  controller: controller,
                  keyboardType: keyboardType,
                  obscureText: obscureText,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: hint,
                    hintStyle: TextStyle(
                      fontSize: 13.5,
                      color: primaryText.withValues(alpha: 0.38),
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: InputBorder.none,
                  ),
                ),
              ),
              ?suffix,
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCustomizationPanel(
    Color accent,
    Color primaryText, {
    void Function(VoidCallback)? onStateMutation,
    VoidCallback? onSheetRefresh,
  }) {
    final mutate = onStateMutation ?? setState;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: primaryText.withValues(alpha: _isDark ? 0.04 : 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pattern Style',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: primaryText.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: QrModuleStyle.values.map((style) {
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: style != QrModuleStyle.values.last ? 6 : 0,
                  ),
                  child: _MiniOptionButton(
                    label: style.label,
                    selected: _moduleStyle == style,
                    accent: accent,
                    primaryText: primaryText,
                    borderColor: widget.cardBorder,
                    onTap: () => mutate(() => _moduleStyle = style),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            'Corner Eye Shape',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: primaryText.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: QrEyeStyle.values.map((style) {
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: style != QrEyeStyle.values.last ? 6 : 0,
                  ),
                  child: _MiniOptionButton(
                    label: style.label,
                    selected: _eyeStyle == style,
                    accent: accent,
                    primaryText: primaryText,
                    borderColor: widget.cardBorder,
                    onTap: () => mutate(() => _eyeStyle = style),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            'Color & Gradient Fill',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: primaryText.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: QrGradientMode.values.map((mode) {
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: mode != QrGradientMode.values.last ? 6 : 0,
                  ),
                  child: _MiniOptionButton(
                    label: mode.label,
                    selected: _gradientMode == mode,
                    accent: accent,
                    primaryText: primaryText,
                    borderColor: widget.cardBorder,
                    onTap: () => mutate(() => _gradientMode = mode),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: _fgColorOptions.map((color) {
              final selected = _fgColor.toARGB32() == color.toARGB32();
              return _ColorSwatchDot(
                color: color,
                selected: selected,
                accent: accent,
                onTap: () => mutate(() => _fgColor = color),
              );
            }).toList(),
          ),
          if (_gradientMode != QrGradientMode.none) ...[
            const SizedBox(height: 10),
            Text(
              'Second Gradient Color',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: primaryText.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: _fgColorOptions.map((color) {
                final selected =
                    _fgGradientEndColor.toARGB32() == color.toARGB32();
                return _ColorSwatchDot(
                  color: color,
                  selected: selected,
                  accent: accent,
                  onTap: () => mutate(() => _fgGradientEndColor = color),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'Background',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: primaryText.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: _bgColorOptions.map((color) {
              final selected = _bgColor.toARGB32() == color.toARGB32();
              return _ColorSwatchDot(
                color: color,
                selected: selected,
                accent: accent,
                showLightBorder: true,
                onTap: () => mutate(() => _bgColor = color),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            'Center Logo / Icon Badge',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: primaryText.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: QrCenterBadgePreset.values.map((badge) {
              final selected = _centerBadge == badge;
              return InkWell(
                key: ValueKey('center_badge_${badge.name}'),
                onTap: () {
                  if (badge == QrCenterBadgePreset.customImage) {
                    _pickCustomCenterLogo(onUpdated: onSheetRefresh);
                  } else {
                    mutate(() {
                      _centerBadge = badge;
                      if (badge != QrCenterBadgePreset.none) {
                        _errorCorrectLevel = QrErrorCorrectLevel.H;
                      }
                    });
                  }
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected
                        ? accent.withValues(alpha: 0.18)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: selected ? accent : widget.cardBorder,
                      width: selected ? 1.3 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        badge.icon,
                        size: 14,
                        color: selected
                            ? accent
                            : primaryText.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        badge.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.w600,
                          color: selected
                              ? accent
                              : primaryText.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            'Callout Frame Caption (Exported with PNG)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: primaryText.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: primaryText.withValues(alpha: _isDark ? 0.05 : 0.04),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: widget.cardBorder),
            ),
            child: TextField(
              key: const ValueKey('frame_label_field'),
              controller: _frameLabelCtrl,
              maxLength: 26,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: primaryText,
              ),
              decoration: InputDecoration(
                counterText: '',
                isDense: true,
                hintText: 'e.g. SCAN TO PAY / FREE WI-FI / SCAN ME',
                hintStyle: TextStyle(
                  fontSize: 12.5,
                  color: primaryText.withValues(alpha: 0.4),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 9),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 6),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _frameLabelCtrl,
            builder: (context, frameVal, _) {
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in const [
                    'SCAN ME',
                    'SCAN TO PAY',
                    'FREE WI-FI',
                    'SAVE CONTACT',
                  ])
                    InkWell(
                      onTap: () {
                        _frameLabelCtrl.text = preset;
                        onSheetRefresh?.call();
                      },
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(999),
                          border:
                              Border.all(color: accent.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          preset,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                  if (frameVal.text.isNotEmpty)
                    InkWell(
                      onTap: () {
                        _frameLabelCtrl.clear();
                        onSheetRefresh?.call();
                      },
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: widget.cardBorder),
                        ),
                        child: Text(
                          'CLEAR',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: primaryText.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            'Error Correction',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: primaryText.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final entry in const [
                ('L (7%)', QrErrorCorrectLevel.L),
                ('M (15%)', QrErrorCorrectLevel.M),
                ('Q (25%)', QrErrorCorrectLevel.Q),
                ('H (30%)', QrErrorCorrectLevel.H),
              ])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: entry.$2 != QrErrorCorrectLevel.H ? 6 : 0,
                    ),
                    child: _MiniOptionButton(
                      label: entry.$1,
                      selected: (_centerBadge != QrCenterBadgePreset.none
                              ? QrErrorCorrectLevel.H
                              : _errorCorrectLevel) ==
                          entry.$2,
                      accent: accent,
                      primaryText: primaryText,
                      borderColor: widget.cardBorder,
                      onTap: () =>
                          mutate(() => _errorCorrectLevel = entry.$2),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Scanner Tab (Viewport-Fitted Camera & Smart Parsed Result Cards)
  // ---------------------------------------------------------------------------

  Widget _buildScannerSection(Color accent, Color primaryText) {
    final parsedScan = _scannedResult != null
        ? QrPayloadCodec.parse(
            _scannedResult!,
            isNonQrBarcode: _scannedIsNonQrBarcode,
            formatLabel: _scannedFormatLabel,
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: (parsedScan != null && !_isCameraRunning)
              ? Center(
                  child: SingleChildScrollView(
                    child: _buildSmartParsedResultCard(
                      parsedScan,
                      accent,
                      primaryText,
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 260,
                      maxHeight: 260,
                    ),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.80),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _isCameraRunning
                                ? accent.withValues(alpha: 0.8)
                                : widget.cardBorder,
                            width: 1.5,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (_isCameraRunning && _scannerController != null)
                              GestureDetector(
                                onScaleStart: (_) =>
                                    _baseZoomScale = _zoomScale,
                                onScaleUpdate: (details) {
                                  if (details.pointerCount < 2 &&
                                      details.scale == 1.0) {
                                    return;
                                  }
                                  _setCameraZoom(
                                    _baseZoomScale + (details.scale - 1.0) * 0.5,
                                  );
                                },
                                child: MobileScanner(
                                  controller: _scannerController!,
                                  onDetect: _onBarcodeDetect,
                                  errorBuilder: (context, error) {
                                    return Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(20),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.videocam_off_rounded,
                                              size: 44,
                                              color: Colors.white
                                                  .withValues(alpha: 0.6),
                                            ),
                                            const SizedBox(height: 12),
                                            Text(
                                              error.errorDetails?.message ??
                                                  error.errorCode.message,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                color: Color(0xFFF87171),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              )
                            else
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.qr_code_scanner_rounded,
                                        size: 48,
                                        color: Colors.white
                                            .withValues(alpha: 0.55),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        _cameraError ??
                                            'Start camera or upload an image to scan QR & barcodes',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          color: _cameraError != null
                                              ? const Color(0xFFF87171)
                                              : Colors.white
                                                  .withValues(alpha: 0.72),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            IgnorePointer(
                              child: CustomPaint(
                                painter: ScannerOverlayPainter(
                                  color: _isCameraRunning
                                      ? accent
                                      : Colors.white.withValues(alpha: 0.28),
                                ),
                              ),
                            ),
                            if (_isCameraRunning && _scannerController != null)
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Toggle Flash',
                                      onPressed: () async {
                                        await _scannerController?.toggleTorch();
                                        setState(() =>
                                            _torchEnabled = !_torchEnabled);
                                      },
                                      style: IconButton.styleFrom(
                                        backgroundColor: Colors.black54,
                                        foregroundColor: _torchEnabled
                                            ? accent
                                            : Colors.white,
                                      ),
                                      icon: Icon(
                                        _torchEnabled
                                            ? Icons.flash_on_rounded
                                            : Icons.flash_off_rounded,
                                        size: 18,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    IconButton(
                                      tooltip: 'Switch Camera',
                                      onPressed: () {
                                        setState(() => _zoomScale = 0.0);
                                        _scannerController?.switchCamera();
                                      },
                                      style: IconButton.styleFrom(
                                        backgroundColor: Colors.black54,
                                        foregroundColor: Colors.white,
                                      ),
                                      icon: const Icon(
                                        Icons.cameraswitch_rounded,
                                        size: 18,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (_isCameraRunning && _scannerController != null)
                              Positioned(
                                left: 12,
                                right: 12,
                                bottom: 10,
                                child: Container(
                                  key: const ValueKey('camera_zoom_controls'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.14),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        key: const ValueKey(
                                            'camera_zoom_out_btn'),
                                        tooltip: 'Zoom Out',
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        padding: EdgeInsets.zero,
                                        onPressed: _zoomScale > 0.0
                                            ? () => _setCameraZoom(
                                                _zoomScale - 0.15)
                                            : null,
                                        icon: Icon(
                                          Icons.zoom_out_rounded,
                                          size: 18,
                                          color: _zoomScale > 0.0
                                              ? Colors.white
                                              : Colors.white38,
                                        ),
                                      ),
                                      Expanded(
                                        child: SliderTheme(
                                          data: SliderTheme.of(context)
                                              .copyWith(
                                            trackHeight: 3,
                                            thumbShape:
                                                const RoundSliderThumbShape(
                                              enabledThumbRadius: 7,
                                            ),
                                            overlayShape:
                                                const RoundSliderOverlayShape(
                                              overlayRadius: 14,
                                            ),
                                          ),
                                          child: Slider(
                                            key: const ValueKey(
                                                'camera_zoom_slider'),
                                            value: _zoomScale,
                                            min: 0.0,
                                            max: 1.0,
                                            activeColor: accent,
                                            inactiveColor: Colors.white24,
                                            onChanged: _setCameraZoom,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        key: const ValueKey(
                                            'camera_zoom_in_btn'),
                                        tooltip: 'Zoom In',
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        padding: EdgeInsets.zero,
                                        onPressed: _zoomScale < 1.0
                                            ? () => _setCameraZoom(
                                                _zoomScale + 0.15)
                                            : null,
                                        icon: Icon(
                                          Icons.zoom_in_rounded,
                                          size: 18,
                                          color: _zoomScale < 1.0
                                              ? Colors.white
                                              : Colors.white38,
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: _zoomScale > 0.0
                                            ? () => _setCameraZoom(0.0)
                                            : null,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          child: Text(
                                            '${(1.0 + _zoomScale * 4.0).toStringAsFixed(1)}x',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.bold,
                                              color: _zoomScale > 0.0
                                                  ? accent
                                                  : Colors.white70,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _isCameraRunning
                    ? _stopCameraScanner
                    : () => _startCameraScanner(),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      _isCameraRunning ? const Color(0xFFEF4444) : accent,
                  foregroundColor: _isCameraRunning
                      ? Colors.white
                      : (_isDark ? const Color(0xFF090D16) : Colors.white),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                icon: Icon(
                  _isCameraRunning
                      ? Icons.videocam_off_rounded
                      : Icons.videocam_rounded,
                  size: 19,
                ),
                label: Text(
                  _isCameraRunning ? 'Stop Camera' : 'Start Camera',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _scanFromGalleryImage,
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryText,
                  side: BorderSide(color: widget.cardBorder),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(
                  Icons.image_outlined,
                  size: 19,
                  color: accent,
                ),
                label: const Text(
                  'Upload Image',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSmartParsedResultCard(
    ParsedQrContent parsed,
    Color accent,
    Color primaryText,
  ) {
    final isFav = _isDataFavorited(parsed.raw);

    return Container(
      key: const ValueKey('smart_scanned_result_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: _isDark ? 0.09 : 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(parsed.kind.icon, size: 16, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      parsed.kind.label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: accent,
                      ),
                    ),
                    Text(
                      _scannedFormatLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: primaryText.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isFav ? 'Favorited' : 'Add to Favorites',
                visualDensity: VisualDensity.compact,
                onPressed: () => _toggleCurrentDataFavorite(
                  parsed.raw,
                  source: QrHistorySource.scanned,
                  formatLabel: _scannedFormatLabel,
                ),
                icon: Icon(
                  isFav ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 19,
                  color: isFav
                      ? const Color(0xFFF59E0B)
                      : primaryText.withValues(alpha: 0.65),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _scannedResult = null),
                icon: Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: primaryText.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
          if (parsed.fields.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: primaryText.withValues(alpha: _isDark ? 0.05 : 0.04),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: widget.cardBorder),
              ),
              child: Column(
                children: parsed.fields.map((f) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 96,
                          child: Text(
                            f.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: primaryText.withValues(alpha: 0.62),
                            ),
                          ),
                        ),
                        Expanded(
                          child: SelectableText(
                            f.value,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            SelectableText(
              parsed.raw,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                height: 1.38,
                color: primaryText,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (parsed.primaryActionUrl != null &&
                  parsed.primaryActionLabel != null)
                _ResultActionChip(
                  icon: Icons.open_in_new_rounded,
                  label: parsed.primaryActionLabel!,
                  accent: accent,
                  primaryText: primaryText,
                  filled: true,
                  isDark: _isDark,
                  onTap: () => _launchExternalUrl(parsed.primaryActionUrl!),
                ),
              if (parsed.copyableSecret != null &&
                  parsed.copyableSecretLabel != null)
                _ResultActionChip(
                  icon: Icons.key_rounded,
                  label: parsed.copyableSecretLabel!,
                  accent: accent,
                  primaryText: primaryText,
                  onTap: () {
                    Clipboard.setData(
                      ClipboardData(text: parsed.copyableSecret!),
                    );
                    _showSnack('${parsed.copyableSecretLabel!} copied');
                  },
                ),
              _ResultActionChip(
                icon: Icons.copy_rounded,
                label: 'Copy Raw',
                accent: accent,
                primaryText: primaryText,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: parsed.raw));
                  _showSnack('Copied to clipboard');
                },
              ),
              _ResultActionChip(
                icon: Icons.share_rounded,
                label: 'Share',
                accent: accent,
                primaryText: primaryText,
                onTap: () => SharePlus.instance.share(
                  ShareParams(text: parsed.raw),
                ),
              ),
              _ResultActionChip(
                icon: Icons.qr_code_rounded,
                label: 'Open in Generator',
                accent: accent,
                primaryText: primaryText,
                onTap: () => _openPayloadInGenerator(parsed.raw),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. History & Favorites Tab
  // ---------------------------------------------------------------------------

  List<QrHistoryEntry> get _filteredHistory {
    return _historyEntries.where((entry) {
      final matchesFilter = switch (_historyFilter) {
        _HistoryFilter.all => true,
        _HistoryFilter.favorites => entry.isFavorite,
        _HistoryFilter.scanned => entry.source == QrHistorySource.scanned,
        _HistoryFilter.generated => entry.source == QrHistorySource.generated,
      };
      if (!matchesFilter) return false;
      if (_historyQuery.isEmpty) return true;
      final q = _historyQuery.toLowerCase();
      return entry.summary.toLowerCase().contains(q) ||
          entry.data.toLowerCase().contains(q) ||
          entry.kind.label.toLowerCase().contains(q);
    }).toList();
  }

  Widget _buildHistorySection(Color accent, Color primaryText) {
    final filtered = _filteredHistory;
    final favCount = _historyEntries.where((e) => e.isFavorite).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search + Clear Row
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: primaryText.withValues(alpha: _isDark ? 0.05 : 0.04),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: widget.cardBorder),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.search_rounded,
                      size: 17,
                      color: primaryText.withValues(alpha: 0.55),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('history_search_field'),
                        controller: _historySearchCtrl,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Search scanned or generated QRs...',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: primaryText.withValues(alpha: 0.4),
                          ),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 9),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    if (_historyQuery.isNotEmpty)
                      InkWell(
                        onTap: _historySearchCtrl.clear,
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: primaryText.withValues(alpha: 0.6),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_historyEntries.isNotEmpty) ...[
              const SizedBox(width: 8),
              IconButton.outlined(
                key: const ValueKey('clear_history_btn'),
                tooltip: 'Clear History',
                onPressed: () => _confirmClearHistory(accent, primaryText),
                style: IconButton.styleFrom(
                  side: BorderSide(color: widget.cardBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                icon: const Icon(
                  Icons.delete_sweep_outlined,
                  size: 19,
                  color: Color(0xFFEF4444),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _HistoryFilter.values.map((filter) {
              final selected = _historyFilter == filter;
              final count = switch (filter) {
                _HistoryFilter.all => _historyEntries.length,
                _HistoryFilter.favorites => favCount,
                _HistoryFilter.scanned => _historyEntries
                    .where((e) => e.source == QrHistorySource.scanned)
                    .length,
                _HistoryFilter.generated => _historyEntries
                    .where((e) => e.source == QrHistorySource.generated)
                    .length,
              };
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  key: ValueKey('history_filter_${filter.name}'),
                  onTap: () => setState(() => _historyFilter = filter),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: selected
                          ? accent.withValues(alpha: _isDark ? 0.22 : 0.14)
                          : primaryText.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected ? accent : widget.cardBorder,
                      ),
                    ),
                    child: Text(
                      '${filter.label} ($count)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.bold : FontWeight.w600,
                        color: selected
                            ? (_isDark ? Colors.white : accent)
                            : primaryText.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      color:
                          primaryText.withValues(alpha: _isDark ? 0.03 : 0.02),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: widget.cardBorder),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.history_toggle_off_rounded,
                          size: 40,
                          color: primaryText.withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _historyEntries.isEmpty
                              ? 'No QR History Yet'
                              : 'No Matching History Items',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: primaryText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Scanned codes and downloaded/favorited QR codes stay saved privately on your device.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: primaryText.withValues(alpha: 0.62),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _buildHistoryTile(
                    filtered[index],
                    accent,
                    primaryText,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildHistoryTile(
    QrHistoryEntry entry,
    Color accent,
    Color primaryText,
  ) {
    final parsed = QrPayloadCodec.parse(
      entry.data,
      formatLabel: entry.formatLabel,
    );

    return Container(
      key: ValueKey('history_item_${entry.id}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primaryText.withValues(alpha: _isDark ? 0.045 : 0.035),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: widget.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(entry.kind.icon, size: 17, color: accent),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.summary.isNotEmpty
                          ? entry.summary
                          : entry.kind.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: primaryText,
                      ),
                    ),
                    Text(
                      '${entry.source.label} • ${entry.kind.label} • ${_formatShortTime(entry.createdAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: primaryText.withValues(alpha: 0.58),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('history_fav_${entry.id}'),
                tooltip: entry.isFavorite ? 'Unfavorite' : 'Favorite',
                visualDensity: VisualDensity.compact,
                onPressed: () => _toggleHistoryFavorite(entry.id),
                icon: Icon(
                  entry.isFavorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  size: 19,
                  color: entry.isFavorite
                      ? const Color(0xFFF59E0B)
                      : primaryText.withValues(alpha: 0.55),
                ),
              ),
              IconButton(
                key: ValueKey('history_del_${entry.id}'),
                tooltip: 'Delete',
                visualDensity: VisualDensity.compact,
                onPressed: () =>
                    _confirmDeleteHistoryEntry(entry, accent, primaryText),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: primaryText.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _ResultActionChip(
                icon: Icons.qr_code_rounded,
                label: 'Use in Generator',
                accent: accent,
                primaryText: primaryText,
                onTap: () => _openPayloadInGenerator(entry.data),
              ),
              _ResultActionChip(
                icon: Icons.copy_rounded,
                label: 'Copy',
                accent: accent,
                primaryText: primaryText,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: entry.data));
                  _showSnack('Copied to clipboard');
                },
              ),
              if (parsed.copyableSecret != null &&
                  parsed.copyableSecretLabel != null)
                _ResultActionChip(
                  icon: Icons.key_rounded,
                  label: parsed.copyableSecretLabel!,
                  accent: accent,
                  primaryText: primaryText,
                  onTap: () {
                    Clipboard.setData(
                      ClipboardData(text: parsed.copyableSecret!),
                    );
                    _showSnack('${parsed.copyableSecretLabel!} copied');
                  },
                ),
              if (parsed.primaryActionUrl != null &&
                  parsed.primaryActionLabel != null)
                _ResultActionChip(
                  icon: Icons.open_in_new_rounded,
                  label: parsed.primaryActionLabel!,
                  accent: accent,
                  primaryText: primaryText,
                  onTap: () => _launchExternalUrl(parsed.primaryActionUrl!),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteHistoryEntry(
    QrHistoryEntry entry,
    Color accent,
    Color primaryText,
  ) async {
    final studioTheme = _studioTheme;
    const dangerColor = Color(0xFFEF4444);
    final itemLabel =
        entry.summary.isNotEmpty ? entry.summary : entry.kind.label;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('delete_history_confirm_dialog'),
        backgroundColor: studioTheme.overlaySurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(widget.cardRadius),
          side: BorderSide(color: widget.cardBorder, width: 1.2),
        ),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: dangerColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(studioTheme.buttonRadius),
                border: Border.all(
                  color: dangerColor.withValues(alpha: 0.42),
                ),
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: dangerColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Delete History Item?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryText,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: primaryText.withValues(alpha: _isDark ? 0.05 : 0.04),
                borderRadius: BorderRadius.circular(studioTheme.buttonRadius),
                border: Border.all(color: widget.cardBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(
                        studioTheme.visualStyle == AppVisualStyle.cyber ? 6 : 8,
                      ),
                    ),
                    child: Icon(entry.kind.icon, size: 15, color: accent),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      itemLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: primaryText,
                      ),
                    ),
                  ),
                  if (entry.isFavorite) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: Color(0xFFF59E0B),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 11),
            Text(
              entry.isFavorite
                  ? 'This item is marked as a Favorite. Remove it from your local QR history?'
                  : 'Remove this saved item from your local QR history?',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.35,
                color: primaryText.withValues(alpha: 0.76),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            key: const ValueKey('delete_history_cancel_btn'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: primaryText.withValues(alpha: 0.75),
              ),
            ),
          ),
          FilledButton.icon(
            key: const ValueKey('delete_history_confirm_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: dangerColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(studioTheme.buttonRadius),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.delete_outline_rounded, size: 17),
            label: const Text(
              'Delete',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _deleteHistoryEntry(entry.id);
      _showSnack('Removed from history');
    }
  }

  Future<void> _confirmClearHistory(Color accent, Color primaryText) async {
    final hasFavs = _historyEntries.any((e) => e.isFavorite);
    final studioTheme = _studioTheme;
    const dangerColor = Color(0xFFEF4444);

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('clear_history_confirm_dialog'),
        backgroundColor: studioTheme.overlaySurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(widget.cardRadius),
          side: BorderSide(color: widget.cardBorder, width: 1.2),
        ),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: dangerColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(studioTheme.buttonRadius),
                border: Border.all(
                  color: dangerColor.withValues(alpha: 0.42),
                ),
              ),
              child: const Icon(
                Icons.delete_sweep_rounded,
                color: dangerColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Clear QR History?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryText,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          hasFavs
              ? 'Keep your starred Favorites or clear everything?'
              : 'Remove all saved items from your local QR history?',
          style: TextStyle(
            fontSize: 14,
            height: 1.38,
            color: primaryText.withValues(alpha: 0.78),
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('clear_history_cancel_btn'),
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: primaryText.withValues(alpha: 0.75),
              ),
            ),
          ),
          if (hasFavs)
            OutlinedButton.icon(
              key: const ValueKey('clear_history_keep_favs_btn'),
              style: OutlinedButton.styleFrom(
                foregroundColor: accent,
                side: BorderSide(color: accent.withValues(alpha: 0.55)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(studioTheme.buttonRadius),
                ),
              ),
              onPressed: () => Navigator.of(ctx).pop('keep_favs'),
              icon: const Icon(
                Icons.star_rounded,
                size: 16,
                color: Color(0xFFF59E0B),
              ),
              label: const Text(
                'Keep Favorites',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          FilledButton(
            key: const ValueKey('clear_history_all_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: dangerColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(studioTheme.buttonRadius),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop('all'),
            child: const Text(
              'Clear All',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (choice == 'keep_favs') {
      await _clearHistory(keepFavorites: true);
    } else if (choice == 'all') {
      await _clearHistory(keepFavorites: false);
    }
  }

  String _formatShortTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  // ---------------------------------------------------------------------------
  // Non-Scrollable Navigation Drawer
  // ---------------------------------------------------------------------------

  Widget _buildAppDrawer(Color accent, Color primaryText) {
    final drawerSurface = _studioTheme.overlaySurface;

    return Drawer(
      backgroundColor: drawerSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(
          right: Radius.circular(widget.cardRadius),
        ),
        side: BorderSide(color: widget.cardBorder, width: 1.2),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drawer Header
            Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: _isDark ? 0.10 : 0.08),
                border: Border(bottom: BorderSide(color: widget.cardBorder)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: accent.withValues(alpha: 0.55)),
                    ),
                    child: Icon(
                      Icons.qr_code_2_rounded,
                      size: 26,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'QR Code Studio',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: primaryText,
                          ),
                        ),
                        const SizedBox(height: 3),
                        // Row(
                        //   children: [
                        //     Container(
                        //       padding: const EdgeInsets.symmetric(
                        //         horizontal: 8,
                        //         vertical: 2,
                        //       ),
                        //       decoration: BoxDecoration(
                        //         color: accent.withValues(alpha: 0.16),
                        //         borderRadius: BorderRadius.circular(999),
                        //         border: Border.all(
                        //           color: accent.withValues(alpha: 0.45),
                        //         ),
                        //       ),
                        //       child: Text(
                        //         'v$_appVersion',
                        //         style: TextStyle(
                        //           fontSize: 11.5,
                        //           fontWeight: FontWeight.bold,
                        //           color: accent,
                        //         ),
                        //       ),
                        //     ),
                        //     const SizedBox(width: 6),
                        //     Flexible(
                        //       child: Text(
                        //         '• SPNK Studio',
                        //         maxLines: 1,
                        //         overflow: TextOverflow.ellipsis,
                        //         style: TextStyle(
                        //           fontSize: 12,
                        //           color: primaryText.withValues(alpha: 0.6),
                        //         ),
                        //       ),
                        //     ),
                        //   ],
                        // ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close Drawer',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: primaryText.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),

            // Fixed Non-Scrollable Drawer Menu Body
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _DrawerSectionHeader(
                      title: 'CUSTOMIZATION',
                      icon: Icons.tune_rounded,
                      accent: accent,
                      primaryText: primaryText,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: accent.withValues(
                          alpha: _isDark ? 0.10 : 0.07,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.42),
                        ),
                      ),
                      child: ListTile(
                        key: const ValueKey('drawer_theme_menu_tile'),
                        dense: true,
                        onTap: _openThemeSettingsScreen,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.palette_rounded,
                            color: accent,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          'Theme & Settings',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: primaryText,
                          ),
                        ),
                        subtitle: Text(
                          '${_isDark ? 'Dark' : 'Light'} • ${widget.prefs.visualStyle.label} • ${widget.prefs.bgStyle.label}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: primaryText.withValues(alpha: 0.68),
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _DrawerSectionHeader(
                      title: 'ABOUT & LINKS',
                      icon: Icons.info_outline_rounded,
                      accent: accent,
                      primaryText: primaryText,
                    ),
                    const SizedBox(height: 6),
                    ListTile(
                      key: const ValueKey('drawer_rate_app_tile'),
                      dense: true,
                      onTap: _confirmAndRateApp,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: const Icon(
                        Icons.star_rounded,
                        size: 20,
                        color: Color(0xFFF59E0B),
                      ),
                      title: Text(
                        'Rate App',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: primaryText,
                        ),
                      ),
                      subtitle: Text(
                        'Leave a review on Google Play',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: primaryText.withValues(alpha: 0.62),
                        ),
                      ),
                      trailing: Icon(
                        Icons.open_in_new_rounded,
                        size: 15,
                        color: primaryText.withValues(alpha: 0.5),
                      ),
                    ),
                    ListTile(
                      key: const ValueKey('drawer_privacy_policy_tile'),
                      dense: true,
                      onTap: _openPrivacyPolicy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: Icon(
                        Icons.privacy_tip_outlined,
                        size: 19,
                        color: primaryText.withValues(alpha: 0.75),
                      ),
                      title: Text(
                        'Privacy Policy',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: primaryText.withValues(alpha: 0.5),
                      ),
                    ),
                    ListTile(
                      dense: true,
                      onTap: _openPortfolioWebsite,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: Icon(
                        Icons.language_rounded,
                        size: 19,
                        color: primaryText.withValues(alpha: 0.75),
                      ),
                      title: Text(
                        'Developer Portfolio',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                      trailing: Icon(
                        Icons.open_in_new_rounded,
                        size: 15,
                        color: primaryText.withValues(alpha: 0.5),
                      ),
                    ),
                    const Spacer(),
                  ],
                ),
              ),
            ),

            // Bottom Pinned Check for Updates Button + Version Footer
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: widget.cardBorder)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: _isDark ? 0.10 : 0.07),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: accent.withValues(alpha: 0.4)),
                    ),
                    child: ListTile(
                      dense: true,
                      onTap: _isCheckingUpdate
                          ? null
                          : () =>
                              _checkForPlayStoreUpdate(silentOnUpToDate: false),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      leading: _isCheckingUpdate
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: accent,
                              ),
                            )
                          : Icon(
                              Icons.system_update_alt_rounded,
                              color: accent,
                            ),
                      title: Text(
                        _isCheckingUpdate
                            ? 'Checking for Updates...'
                            : 'Check for Updates',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: primaryText,
                        ),
                      ),
                      subtitle: Text(
                        _updateStatusText,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: primaryText.withValues(alpha: 0.7),
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: 'Open Google Play Store',
                        onPressed: _openPlayStoreListing,
                        icon: Icon(
                          Icons.shop_two_rounded,
                          size: 19,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Version $_appVersion',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: primaryText.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerSectionHeader extends StatelessWidget {
  const _DrawerSectionHeader({
    required this.title,
    required this.icon,
    required this.accent,
    required this.primaryText,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final Color primaryText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: accent),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: primaryText.withValues(alpha: 0.65),
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniOptionButton extends StatelessWidget {
  const _MiniOptionButton({
    required this.label,
    required this.selected,
    required this.accent,
    required this.primaryText,
    required this.borderColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final Color primaryText;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? accent : borderColor,
            width: selected ? 1.3 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.bold : FontWeight.w600,
            color: selected ? accent : primaryText.withValues(alpha: 0.75),
          ),
        ),
      ),
    );
  }
}

class _ColorSwatchDot extends StatelessWidget {
  const _ColorSwatchDot({
    required this.color,
    required this.selected,
    required this.accent,
    required this.onTap,
    this.showLightBorder = false,
  });

  final Color color;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;
  final bool showLightBorder;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? accent
                : (showLightBorder
                    ? const Color(0xFFCBD5E1)
                    : Colors.white.withValues(alpha: 0.25)),
            width: selected ? 2.5 : 1,
          ),
        ),
        child: selected
            ? Icon(
                Icons.check_rounded,
                size: 15,
                color: showLightBorder ? const Color(0xFF0F172A) : Colors.white,
              )
            : null,
      ),
    );
  }
}

class _TabPillButton extends StatelessWidget {
  const _TabPillButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.primaryText,
    required this.isDark,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final Color primaryText;
  final bool isDark;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: selected
              ? Border.all(color: accent.withValues(alpha: 0.65))
              : Border.all(color: Colors.transparent),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15.5,
                color: selected ? accent : primaryText.withValues(alpha: 0.65),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                  color: selected
                      ? (isDark ? Colors.white : accent)
                      : primaryText.withValues(alpha: 0.7),
                ),
              ),
              if (badgeCount > 0) ...[
                const SizedBox(width: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : accent,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultActionChip extends StatelessWidget {
  const _ResultActionChip({
    required this.icon,
    required this.label,
    required this.accent,
    required this.primaryText,
    required this.onTap,
    this.filled = false,
    this.isDark = true,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final Color primaryText;
  final VoidCallback onTap;
  final bool filled;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: filled ? accent : accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: filled ? accent : accent.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: filled
                  ? (isDark ? const Color(0xFF090D16) : Colors.white)
                  : accent,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: filled
                    ? (isDark ? const Color(0xFF090D16) : Colors.white)
                    : primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
