import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr/qr.dart';
import 'package:qr_code_studio_mobile/main.dart';
import 'package:qr_code_studio_mobile/widgets/qr_studio_painter.dart';

class _InMemoryQrStorageService extends QrLocalStorageService {
  QrStudioPreferences prefs = const QrStudioPreferences();
  List<QrHistoryEntry> history = <QrHistoryEntry>[];

  @override
  Future<QrStudioPreferences> loadPreferences() async => prefs;

  @override
  Future<void> savePreferences(QrStudioPreferences next) async {
    prefs = next;
  }

  @override
  Future<List<QrHistoryEntry>> loadHistory() async =>
      List<QrHistoryEntry>.from(history);

  @override
  Future<void> saveHistory(List<QrHistoryEntry> entries) async {
    history = List<QrHistoryEntry>.from(entries);
  }
}

void main() {
  group('QrPayloadCodec structured builders & smart decoders', () {
    test('builds and parses Wi-Fi QR with escaped characters and secret action', () {
      final payload = QrPayloadCodec.buildWifiPayload(
        ssid: 'Cafe;Guest:5G',
        password: r'P@ss:123\;',
        security: 'WPA',
        hidden: true,
      );
      expect(payload, startsWith('WIFI:T:WPA;'));
      expect(payload, contains('H:true;'));

      final parsed = QrPayloadCodec.parse(payload);
      expect(parsed.kind, QrDetectedKind.wifi);
      expect(parsed.summaryTitle, 'Wi-Fi: Cafe;Guest:5G');
      expect(parsed.copyableSecret, r'P@ss:123\;');
      expect(parsed.copyableSecretLabel, 'Copy Wi-Fi Password');
    });

    test('builds and parses UPI payment QR', () {
      final payload = QrPayloadCodec.buildUpiPayload(
        upiId: 'merchant@upi',
        payeeName: 'SP Studio',
        amount: '250',
        note: 'Coffee',
      );
      expect(payload, startsWith('upi://pay?'));
      expect(payload, contains('am=250.00'));

      final parsed = QrPayloadCodec.parse(payload);
      expect(parsed.kind, QrDetectedKind.upi);
      expect(parsed.summaryTitle, contains('SP Studio'));
      expect(parsed.summaryTitle, contains('₹250.00'));
      expect(parsed.primaryActionLabel, 'Open UPI App');
      expect(parsed.copyableSecret, 'merchant@upi');
    });

    test('builds and parses Contact vCard, WhatsApp, Email, SMS, and Geo QRs', () {
      final vcard = QrPayloadCodec.buildVCardPayload(
        fullName: 'Siva Prasad',
        phone: '+91 98765 43210',
        email: 'hi@sivaprasadnk.dev',
        organization: 'SPNK',
      );
      final parsedVcard = QrPayloadCodec.parse(vcard);
      expect(parsedVcard.kind, QrDetectedKind.vcard);
      expect(parsedVcard.summaryTitle, 'Siva Prasad');
      expect(parsedVcard.primaryActionLabel, 'Call Contact');

      final wa = QrPayloadCodec.buildWhatsAppPayload(
        phone: '+91 98765-43210',
        message: 'Hello there',
      );
      final parsedWa = QrPayloadCodec.parse(wa);
      expect(parsedWa.kind, QrDetectedKind.whatsapp);
      expect(parsedWa.primaryActionLabel, 'Open WhatsApp');

      final mail = QrPayloadCodec.buildEmailPayload(
        email: 'support@example.com',
        subject: 'Feedback',
        body: 'Great app',
      );
      expect(QrPayloadCodec.parse(mail).kind, QrDetectedKind.email);

      final sms = QrPayloadCodec.buildSmsPayload(
        phone: '+1234567890',
        message: 'Ping',
      );
      expect(QrPayloadCodec.parse(sms).kind, QrDetectedKind.sms);

      final geo = QrPayloadCodec.buildLocationPayload(
        latitude: '12.9716',
        longitude: '77.5946',
        label: 'Bengaluru',
      );
      final parsedGeo = QrPayloadCodec.parse(geo);
      expect(parsedGeo.kind, QrDetectedKind.geo);
      expect(parsedGeo.primaryActionLabel, 'Open in Maps');
    });

    test('detects EAN/UPC product barcodes and bare domains', () {
      final barcode = QrPayloadCodec.parse(
        '8901234567890',
        isNonQrBarcode: true,
        formatLabel: 'EAN-13',
      );
      expect(barcode.kind, QrDetectedKind.barcode);
      expect(barcode.summaryTitle, 'EAN-13 • 8901234567890');
      expect(barcode.primaryActionLabel, 'Search Product');

      final bareUrl = QrPayloadCodec.parse('sivaprasadnk.dev');
      expect(bareUrl.kind, QrDetectedKind.url);
      expect(bareUrl.primaryActionUrl, 'https://sivaprasadnk.dev');
    });
  });

  group('QrLocalStorageService disk persistence', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('qr_studio_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('persists and reloads QrStudioPreferences and QrHistoryEntry list', () async {
      final service = QrLocalStorageService(customDirectory: tempDir);

      const savedPrefs = QrStudioPreferences(
        isDark: false,
        visualStyle: AppVisualStyle.cyber,
        bgStyle: DynamicBackgroundStyle.cyberGrid,
        bgPalette: BackgroundPalette.emeraldMatrix,
        scanAllBarcodes: false,
        hapticOnScan: false,
        autoCopyOnScan: true,
      );
      await service.savePreferences(savedPrefs);
      final loadedPrefs = await service.loadPreferences();
      expect(loadedPrefs.isDark, isFalse);
      expect(loadedPrefs.visualStyle, AppVisualStyle.cyber);
      expect(loadedPrefs.bgStyle, DynamicBackgroundStyle.cyberGrid);
      expect(loadedPrefs.bgPalette, BackgroundPalette.emeraldMatrix);
      expect(loadedPrefs.scanAllBarcodes, isFalse);
      expect(loadedPrefs.hapticOnScan, isFalse);
      expect(loadedPrefs.autoCopyOnScan, isTrue);

      final item = QrHistoryEntry(
        id: 'qr_1',
        data: 'https://sivaprasadnk.dev',
        source: QrHistorySource.generated,
        kind: QrDetectedKind.url,
        summary: 'sivaprasadnk.dev',
        createdAt: DateTime.utc(2026, 12, 10, 8, 0),
        isFavorite: true,
      );
      await service.saveHistory([item]);
      final loadedHistory = await service.loadHistory();
      expect(loadedHistory, hasLength(1));
      expect(loadedHistory.first.id, 'qr_1');
      expect(loadedHistory.first.data, 'https://sivaprasadnk.dev');
      expect(loadedHistory.first.isFavorite, isTrue);
    });
  });

  testWidgets('renderQrStudioPngBytes exports PNG with gradient, badge, and caption',
      (WidgetTester tester) async {
    final pngBytes = await tester.runAsync(
      () => renderQrStudioPngBytes(
        data: 'upi://pay?pa=demo@upi&pn=Demo&cu=INR',
        errorCorrectLevel: QrErrorCorrectLevel.M,
        foregroundColor: const Color(0xFF1E3A8A),
        gradientEndColor: const Color(0xFF7C3AED),
        gradientMode: QrGradientMode.linear,
        backgroundColor: Colors.white,
        moduleStyle: QrModuleStyle.rounded,
        eyeStyle: QrEyeStyle.rounded,
        centerBadge: QrCenterBadgePreset.upi,
        frameLabel: 'SCAN TO PAY',
        qrSize: 320,
      ),
    );
    expect(pngBytes, isNotNull);
    expect(pngBytes!.length, greaterThan(500));
    // PNG magic header: 0x89 0x50 0x4E 0x47
    expect(pngBytes.sublist(0, 4), equals([0x89, 0x50, 0x4E, 0x47]));
  });

  testWidgets(
      'QR Code Studio renders 3 tabs, templates, customizer, history, theme toggle, and Rate App confirmation',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = _InMemoryQrStorageService();
    final launchedUris = <Uri>[];

    await tester.pumpWidget(
      QrCodeStudioApp(
        storageService: storage,
        enablePlatformSideEffects: false,
        urlLauncherOverride: (uri) async {
          launchedUris.add(uri);
          return true;
        },
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Verify main tabs and initial generator view
    expect(find.text('QR Code Studio'), findsOneWidget);
    expect(find.byKey(const ValueKey('tab_generate')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab_scan')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab_history')), findsOneWidget);
    expect(find.text('Type any text above to generate QR'), findsOneWidget);
    expect(find.text('sivaprasadnk.dev'), findsOneWidget);

    // Toggle Light / Dark theme from AppBar
    expect(storage.prefs.isDark, isTrue);
    await tester.tap(find.byKey(const ValueKey('appbar_brightness_btn')));
    await tester.pump();
    expect(storage.prefs.isDark, isFalse);

    // Select UPI Smart Template and populate fields
    await tester.tap(find.byKey(const ValueKey('template_chip_upi')));
    await tester.pump();

    await tester.enterText(
      find.byKey(const ValueKey('upi_id_input')),
      'studio@upi',
    );
    await tester.enterText(
      find.byKey(const ValueKey('upi_amount_input')),
      '199',
    );
    await tester.pump();

    // Empty-state prompt disappears once QR matrix renders
    expect(find.text('Type any text above to generate QR'), findsNothing);

    // Open Customize QR panel, apply center UPI badge and frame callout caption
    await tester.ensureVisible(
      find.byKey(const ValueKey('toggle_customize_btn')),
    );
    await tester.tap(find.byKey(const ValueKey('toggle_customize_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.ensureVisible(
      find.byKey(const ValueKey('center_badge_upi')),
    );
    await tester.tap(find.byKey(const ValueKey('center_badge_upi')));
    await tester.pump();

    await tester.ensureVisible(
      find.byKey(const ValueKey('frame_label_field')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('frame_label_field')),
      'SCAN TO PAY',
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('qr_preview_frame_banner')),
      findsOneWidget,
    );

    // Star/save current QR into History & Favorites
    await tester.ensureVisible(
      find.byKey(const ValueKey('save_to_history_btn')),
    );
    await tester.tap(find.byKey(const ValueKey('save_to_history_btn')));
    await tester.pump();
    expect(storage.history, hasLength(1));
    expect(storage.history.first.isFavorite, isTrue);

    // Switch to History tab and verify saved item & restore flow
    await tester.ensureVisible(find.byKey(const ValueKey('tab_history')));
    await tester.tap(find.byKey(const ValueKey('tab_history')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('₹199.00'), findsOneWidget);
    expect(find.text('Use in Generator'), findsOneWidget);

    await tester.tap(find.text('Use in Generator'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Open Navigation Drawer, verify dynamic backgrounds, version, and Rate App confirmation
    final scaffoldState = tester.firstState<ScaffoldState>(find.byType(Scaffold));
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('DYNAMIC BACKGROUND'), findsOneWidget);
    expect(find.text('Aurora Orbs'), findsOneWidget);
    expect(find.text('Cyber Grid'), findsOneWidget);
    expect(find.text('Check for Updates'), findsOneWidget);
    expect(find.textContaining('1.0.2+9'), findsWidgets);

    // Tap Rate App -> confirmation dialog appears first
    await tester.ensureVisible(
      find.byKey(const ValueKey('drawer_rate_app_tile')),
    );
    await tester.tap(find.byKey(const ValueKey('drawer_rate_app_tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.byKey(const ValueKey('rate_app_confirm_dialog')),
      findsOneWidget,
    );
    expect(launchedUris, isEmpty);

    // Cancel ('Not Now') does not open Play Store
    await tester.tap(find.byKey(const ValueKey('rate_app_cancel_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.byKey(const ValueKey('rate_app_confirm_dialog')),
      findsNothing,
    );
    expect(launchedUris, isEmpty);

    // Re-open drawer and confirm ('Add Review') launches Play Store URI
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(
      find.byKey(const ValueKey('drawer_rate_app_tile')),
    );
    await tester.tap(find.byKey(const ValueKey('drawer_rate_app_tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('rate_app_confirm_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(launchedUris, isNotEmpty);
    expect(
      launchedUris.first.toString(),
      contains('dev.sivaprasadnk.qr_code_studio_mobile'),
    );
  });
}
