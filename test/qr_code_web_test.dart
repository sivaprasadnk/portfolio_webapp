import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
