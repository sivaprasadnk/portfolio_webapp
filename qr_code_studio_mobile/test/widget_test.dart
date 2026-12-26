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
      'QR Code Studio has non-scrollable Home & Drawer, no sivaprasadnk.dev on Home, separate Theme & Settings screen, Customize QR sheet, and Rate App dialog',
      (WidgetTester tester) async {
    // Use realistic compact phone viewport (360 x 720 logical pixels)
    tester.view.physicalSize = const Size(720, 1440);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = _InMemoryQrStorageService();
    expect(storage.prefs.bgStyle, DynamicBackgroundStyle.xmasSnow);
    expect(storage.prefs.bgPalette, BackgroundPalette.xmasEve);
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

    // Home screen must NOT contain sivaprasadnk.dev navigation or inline theme controls
    expect(find.textContaining('sivaprasadnk.dev'), findsNothing);
    expect(find.byKey(const ValueKey('appbar_brightness_btn')), findsNothing);
    expect(find.text('Glass'), findsNothing);
    expect(find.text('Bento'), findsNothing);
    expect(find.text('Cyber'), findsNothing);

    // Verify Home screen has no vertical page scroll view
    final verticalHomeScrollables = tester
        .widgetList<Scrollable>(find.byType(Scrollable))
        .where((s) => s.axisDirection == AxisDirection.down ||
            s.axisDirection == AxisDirection.up)
        .toList();
    // Only the TextField internal scrollable exists (no outer SingleChildScrollView)
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(
      tester
          .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
          .scrollDirection,
      Axis.horizontal,
    );
    expect(verticalHomeScrollables.length, lessThanOrEqualTo(1));

    // Select UPI Smart Template and populate fields without overflow
    await tester.ensureVisible(
      find.byKey(const ValueKey('template_chip_upi')),
    );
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

    // Open Customize QR bottom sheet, apply center UPI badge and frame caption
    await tester.tap(find.byKey(const ValueKey('toggle_customize_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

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

    // Close Customize QR bottom sheet
    await tester.tap(find.byTooltip('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(
      find.byKey(const ValueKey('qr_preview_frame_banner')),
      findsOneWidget,
    );

    // Star/save current QR into History & Favorites
    await tester.tap(find.byKey(const ValueKey('save_to_history_btn')));
    await tester.pump();
    expect(storage.history, hasLength(1));
    expect(storage.history.first.isFavorite, isTrue);

    // Switch to History tab and verify saved item & restore flow
    await tester.tap(find.byKey(const ValueKey('tab_history')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('₹199.00'), findsOneWidget);
    expect(find.text('Use in Generator'), findsOneWidget);

    // Tapping delete on a history item shows confirmation dialog; Cancel keeps item
    final entryId = storage.history.first.id;
    await tester.tap(find.byKey(ValueKey('history_del_$entryId')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(
      find.byKey(const ValueKey('delete_history_confirm_dialog')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('delete_history_cancel_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(storage.history, hasLength(1));
    expect(find.textContaining('₹199.00'), findsOneWidget);

    await tester.tap(find.text('Use in Generator'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Switch back to History and confirm deleting the item removes it
    await tester.tap(find.byKey(const ValueKey('tab_history')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(ValueKey('history_del_$entryId')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey('delete_history_confirm_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(storage.history, isEmpty);
    expect(find.text('No QR History Yet'), findsOneWidget);

    // Verify themed SnackBar matches active QrStudioTheme
    final activeSnackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(
      activeSnackBar.backgroundColor,
      QrStudioTheme(storage.prefs).overlaySurface,
    );

    // Open Navigation Drawer and verify it is NOT scrollable and has Theme menu
    final scaffoldState =
        tester.firstState<ScaffoldState>(find.byType(Scaffold));
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      ),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('drawer_theme_menu_tile')),
      findsOneWidget,
    );
    expect(find.text('Theme & Settings'), findsOneWidget);
    expect(find.text('Check for Updates'), findsOneWidget);
    expect(find.textContaining('1.0.5+13'), findsWidgets);

    // Navigate from Drawer to separate Theme & Settings screen
    await tester.tap(find.byKey(const ValueKey('drawer_theme_menu_tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(
      find.byKey(const ValueKey('theme_settings_screen')),
      findsOneWidget,
    );
    expect(storage.prefs.isDark, isTrue);

    // Update theme mode, visual style, background style, and color mood
    await tester.tap(find.byKey(const ValueKey('settings_mode_light')));
    await tester.pump();
    expect(storage.prefs.isDark, isFalse);

    await tester.tap(find.byKey(const ValueKey('settings_visual_style_cyber')));
    await tester.pump();
    expect(storage.prefs.visualStyle, AppVisualStyle.cyber);

    await tester.tap(find.byKey(const ValueKey('settings_bg_style_cyberGrid')));
    await tester.pump();
    expect(storage.prefs.bgStyle, DynamicBackgroundStyle.cyberGrid);

    await tester.ensureVisible(
      find.byKey(const ValueKey('settings_bg_palette_emeraldMatrix')),
    );
    await tester.tap(
      find.byKey(const ValueKey('settings_bg_palette_emeraldMatrix')),
    );
    await tester.pump();
    expect(storage.prefs.bgPalette, BackgroundPalette.emeraldMatrix);

    await tester.ensureVisible(
      find.byKey(const ValueKey('settings_auto_copy_on_scan')),
    );
    await tester.tap(find.byKey(const ValueKey('settings_auto_copy_on_scan')));
    await tester.pump();
    expect(storage.prefs.autoCopyOnScan, isTrue);

    // Navigate back to Home screen
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.byKey(const ValueKey('theme_settings_screen')),
      findsNothing,
    );

    // Re-open drawer and verify Privacy Policy opens in-app without browser launch
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('drawer_privacy_policy_tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(
      find.byKey(const ValueKey('privacy_policy_screen')),
      findsOneWidget,
    );
    expect(
      find.text('Privacy Policy for QR Code Studio'),
      findsOneWidget,
    );
    expect(launchedUris, isEmpty);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.byKey(const ValueKey('privacy_policy_screen')),
      findsNothing,
    );

    // Re-open drawer and test Rate App confirmation dialog
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('drawer_rate_app_tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.byKey(const ValueKey('rate_app_confirm_dialog')),
      findsOneWidget,
    );
    // Verify dialog surface and shape dynamically match active Cyber + Emerald Matrix theme
    final activeTheme = QrStudioTheme(storage.prefs);
    final rateDialog = tester.widget<AlertDialog>(
      find.byKey(const ValueKey('rate_app_confirm_dialog')),
    );
    expect(rateDialog.backgroundColor, activeTheme.overlaySurface);
    expect(
      rateDialog.shape,
      isA<RoundedRectangleBorder>().having(
        (s) => s.borderRadius,
        'borderRadius',
        BorderRadius.circular(activeTheme.cardRadius),
      ),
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

  testWidgets('Xmas Snow theme style & Xmas Eve palette persist and render cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(720, 1440);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = _InMemoryQrStorageService();
    expect(storage.prefs.bgStyle, DynamicBackgroundStyle.xmasSnow);
    expect(storage.prefs.bgPalette, BackgroundPalette.xmasEve);
    await tester.pumpWidget(
      QrCodeStudioApp(
        storageService: storage,
        enablePlatformSideEffects: false,
        urlLauncherOverride: (_) async => true,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Open Drawer -> Theme & Settings
    final scaffoldState =
        tester.firstState<ScaffoldState>(find.byType(Scaffold));
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('drawer_theme_menu_tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.ensureVisible(
      find.byKey(const ValueKey('settings_bg_style_xmasSnow')),
    );
    await tester.tap(find.byKey(const ValueKey('settings_bg_style_xmasSnow')));
    await tester.pump();
    expect(storage.prefs.bgStyle, DynamicBackgroundStyle.xmasSnow);

    await tester.ensureVisible(
      find.byKey(const ValueKey('settings_bg_palette_xmasEve')),
    );
    await tester.tap(find.byKey(const ValueKey('settings_bg_palette_xmasEve')));
    await tester.pump();
    expect(storage.prefs.bgPalette, BackgroundPalette.xmasEve);

    // Pump animation frames to ensure Xmas Snow painter renders in both dark & light modes
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(
      find.byKey(const ValueKey('settings_mode_light')),
    );
    await tester.tap(find.byKey(const ValueKey('settings_mode_light')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(storage.prefs.isDark, isFalse);

    final roundTripped = QrStudioPreferences.fromJson(storage.prefs.toJson());
    expect(roundTripped.bgStyle, DynamicBackgroundStyle.xmasSnow);
    expect(roundTripped.bgPalette, BackgroundPalette.xmasEve);
    expect(roundTripped.isDark, isFalse);
  });

  testWidgets('asks for review once per session while using the app',
      (tester) async {
    tester.view.physicalSize = const Size(720, 1440);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = _InMemoryQrStorageService();
    await tester.pumpWidget(
      QrCodeStudioApp(
        storageService: storage,
        enablePlatformSideEffects: false,
        urlLauncherOverride: (_) async => true,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Enter text to generate a QR code
    await tester.enterText(
      find.byType(TextField).first,
      'https://sivaprasadnk.dev',
    );
    await tester.pump();

    // First usage action (copy payload) schedules the in-session review prompt
    await tester.tap(find.byTooltip('Copy payload'));
    await tester.pump();
    expect(find.byKey(const ValueKey('rate_app_confirm_dialog')), findsNothing);

    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('rate_app_confirm_dialog')),
      findsOneWidget,
    );

    // Dismiss the review dialog
    await tester.tap(find.byKey(const ValueKey('rate_app_cancel_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('rate_app_confirm_dialog')), findsNothing);

    // Second usage action in the same session should NOT prompt again
    await tester.tap(find.byTooltip('Copy payload'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.byKey(const ValueKey('rate_app_confirm_dialog')), findsNothing);
  });

  testWidgets(
      'defers session review prompt if drawer is open and prompts on next action once closed',
      (tester) async {
    tester.view.physicalSize = const Size(720, 1440);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = _InMemoryQrStorageService();
    await tester.pumpWidget(
      QrCodeStudioApp(
        storageService: storage,
        enablePlatformSideEffects: false,
        urlLauncherOverride: (_) async => true,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.enterText(
      find.byType(TextField).first,
      'https://sivaprasadnk.dev',
    );
    await tester.pump();

    // Trigger action then open drawer before the 900ms delay elapses
    await tester.tap(find.byTooltip('Copy payload'));
    await tester.pump();
    final scaffoldState =
        tester.firstState<ScaffoldState>(find.byType(Scaffold));
    scaffoldState.openDrawer();
    await tester.pump(const Duration(milliseconds: 1000));

    // Should not interrupt while drawer is open
    expect(find.byKey(const ValueKey('rate_app_confirm_dialog')), findsNothing);

    // Close drawer and perform another action; now it should prompt once
    scaffoldState.closeDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.byTooltip('Copy payload'));
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('rate_app_confirm_dialog')),
      findsOneWidget,
    );
  });

  testWidgets('camera scanner shows zoom controls and updates zoom level',
      (tester) async {
    tester.view.physicalSize = const Size(720, 1440);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = _InMemoryQrStorageService();
    await tester.pumpWidget(
      QrCodeStudioApp(
        storageService: storage,
        enablePlatformSideEffects: false,
        urlLauncherOverride: (_) async => true,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Switch to Scan tab
    await tester.tap(find.byKey(const ValueKey('tab_scan')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // Zoom controls are hidden before camera starts
    expect(find.byKey(const ValueKey('camera_zoom_controls')), findsNothing);

    // Start Camera
    await tester.tap(find.text('Start Camera'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const ValueKey('camera_zoom_controls')), findsOneWidget);
    expect(find.byKey(const ValueKey('camera_zoom_slider')), findsOneWidget);
    expect(find.text('1.0x'), findsOneWidget);

    // Tap Zoom In
    await tester.tap(find.byKey(const ValueKey('camera_zoom_in_btn')));
    await tester.pump();
    expect(find.text('1.6x'), findsOneWidget);

    // Tap Zoom Out
    await tester.tap(find.byKey(const ValueKey('camera_zoom_out_btn')));
    await tester.pump();
    expect(find.text('1.0x'), findsOneWidget);

    // Stop Camera hides zoom controls
    await tester.tap(find.text('Stop Camera'));
    await tester.pump();
    expect(find.byKey(const ValueKey('camera_zoom_controls')), findsNothing);
  });
}
