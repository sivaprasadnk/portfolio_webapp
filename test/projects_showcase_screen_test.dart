import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spnk/main.dart';
import 'package:spnk/utils/locator.dart';
import 'package:spnk/views/screens/projects/projects_showcase_screen.dart';

void main() {
  setUpAll(() async {
    await locator.reset();
    setup();
  });

  testWidgets('ProjectsShowcaseScreen renders all 6 apps and expected CTAs', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: ProjectsShowcaseScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MoviezApp'), findsOneWidget);
    expect(find.text('QR Code Studio'), findsOneWidget);
    expect(find.text('SP Video Downloader'), findsOneWidget);
    expect(find.text('PDF Studio'), findsOneWidget);
    expect(find.text('Starry Weather'), findsOneWidget);
    expect(find.text('Feed the Monster'), findsOneWidget);

    // 5 live apps on Google Play, 1 coming soon (Feed the Monster)
    expect(find.text('Google Play'), findsNWidgets(5));
    expect(find.text('Coming Soon on Play Store'), findsOneWidget);
    expect(find.text('Open Web App'), findsOneWidget);

    // Download pills on every live Play Store app card
    expect(find.text('500+ downloads'), findsOneWidget);
    expect(find.text('5+ downloads'), findsOneWidget);
    expect(find.text('10+ downloads'), findsOneWidget);
    expect(find.text('100+ downloads'), findsOneWidget);
    expect(find.text('1+ downloads'), findsOneWidget);

    // Filter to Web apps only -> should show only QR Code Studio
    await tester.tap(find.text('Web (1)'));
    await tester.pumpAndSettle();

    expect(find.text('QR Code Studio'), findsOneWidget);
    expect(find.text('MoviezApp'), findsNothing);
    expect(find.text('Starry Weather'), findsNothing);
    expect(find.text('Feed the Monster'), findsNothing);
  });

  testWidgets('/projects route resolves to ProjectsShowcaseScreen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp(initialRoute: '/projects'));
    await tester.pumpAndSettle();

    expect(find.byType(ProjectsShowcaseScreen), findsOneWidget);
    expect(find.text('Apps & Projects'), findsOneWidget);
  });
}
