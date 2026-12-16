import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spnk/utils/string_constants.dart';
import 'package:spnk/views/screens/qrcode/qr_code_screen.dart';
import 'package:spnk/views/screens/qrcode/qr_dynamic_background.dart';
import 'package:spnk/views/screens/qrcode/qr_studio_models.dart';

void main() {
  testWidgets(
      'Web QrCodeScreen defaults to Xmas Snow + Xmas Eve and supports templates, history, and theme settings',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: QrCodeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    final bg = tester.widget<DynamicAppBackground>(
      find.byType(DynamicAppBackground),
    );
    expect(bg.bgStyle, DynamicBackgroundStyle.xmasSnow);
    expect(bg.scaffoldBg, BackgroundPalette.xmasEve.darkBg);

    // Switch to UPI template
    await tester.tap(find.byKey(const ValueKey('web_template_upi')));
    await tester.pump();
    expect(find.text('UPI ID'), findsOneWidget);

    // Open Theme & Settings sheet
    await tester.tap(find.byKey(const ValueKey('qr_web_theme_settings_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Theme & Settings'), findsOneWidget);
    expect(find.byKey(const ValueKey('web_bg_style_xmasSnow')), findsOneWidget);
    expect(find.byKey(const ValueKey('web_bg_palette_xmasEve')), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Switch to History tab
    await tester.tap(find.byKey(const ValueKey('qr_web_tab_history')));
    await tester.pump();
    expect(find.text('No QR history yet'), findsOneWidget);
  });

  testWidgets(
      'Web QrCodeScreen shows Quick Links grid on right side and opens Play Store URLs',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final launchedUrls = <String>[];
    const urlLauncherChannel = MethodChannel('plugins.flutter.io/url_launcher');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(urlLauncherChannel, (call) async {
      if (call.method == 'launch' || call.method == 'launchUrl') {
        final args = call.arguments as Map<dynamic, dynamic>;
        final url = args['url'] as String?;
        if (url != null) {
          launchedUrls.add(url);
        }
        return true;
      }
      if (call.method == 'canLaunch') {
        return true;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(urlLauncherChannel, null);
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: QrCodeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    final quickLinksFinder =
        find.byKey(const ValueKey('qr_web_quick_links_card'));
    expect(quickLinksFinder, findsOneWidget);
    expect(find.text('Quick Links'), findsOneWidget);

    // Verify Quick Links card is positioned to the right of the main QR panel
    final tabSelectorRect = tester.getRect(
      find.byKey(const ValueKey('qr_web_tab_generate')),
    );
    final quickLinksRect = tester.getRect(quickLinksFinder);
    expect(quickLinksRect.left, greaterThan(tabSelectorRect.right));

    // Verify all 4 quick link items and tap each to check Play Store redirection
    final expectedLinks = <String, String>{
      'qr_quick_link_qr_code_studio': qrCodePlayStoreLink,
      'qr_quick_link_sp_video_downloader': spVideoDownloaderPlayStoreLink,
      'qr_quick_link_pdf_creator': pdfCreatorPlayStoreLink,
      'qr_quick_link_moviezapp': moviezAppPlayStoreLink,
    };

    for (final entry in expectedLinks.entries) {
      final tileFinder = find.byKey(ValueKey(entry.key));
      expect(tileFinder, findsOneWidget);
      await tester.tap(tileFinder);
      await tester.pump();
    }

    expect(launchedUrls, equals(expectedLinks.values.toList()));
  });
}
