import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spnk/views/bloc/theme_switch/theme_bloc.dart';
import 'package:spnk/views/screens/qrcode/qr_code_screen.dart';
import 'package:spnk/views/screens/qrcode/qr_xmas_background.dart';
import 'package:spnk/views/widgets/portfolio_style_widgets.dart';

void main() {
  testWidgets('Web QrCodeScreen defaults to Xmas Snow theme and toggles cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      BlocProvider(
        create: (_) => ThemeBloc(),
        child: const MaterialApp(
          home: QrCodeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(QrXmasSnowBackground), findsOneWidget);
    expect(find.byType(PortfolioStyleBackground), findsNothing);

    await tester.tap(find.byKey(const ValueKey('qr_web_xmas_theme_toggle')));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(QrXmasSnowBackground), findsNothing);
    expect(find.byType(PortfolioStyleBackground), findsOneWidget);
  });
}
