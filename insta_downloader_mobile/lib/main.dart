import 'package:flutter/material.dart';
import 'package:insta_downloader_mobile/ui/view_models/insta_downloader_view_model.dart';
import 'package:insta_downloader_mobile/ui/views/insta_home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const InstaDownloaderMobileApp());
}

class InstaDownloaderMobileApp extends StatefulWidget {
  const InstaDownloaderMobileApp({
    super.key,
    this.viewModel,
    this.enableLaunchSideEffects = true,
  });

  final InstaDownloaderViewModel? viewModel;
  final bool enableLaunchSideEffects;

  @override
  State<InstaDownloaderMobileApp> createState() =>
      _InstaDownloaderMobileAppState();
}

class _InstaDownloaderMobileAppState extends State<InstaDownloaderMobileApp> {
  late final InstaDownloaderViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? InstaDownloaderViewModel();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final isDark = _viewModel.isDarkMode;
        return MaterialApp(
          title: 'Insta Downloader',
          debugShowCheckedModeBanner: false,
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorSchemeSeed: const Color(0xFFEC4899),
            fontFamily: 'Rajdhani',
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorSchemeSeed: const Color(0xFFEC4899),
            fontFamily: 'Rajdhani',
          ),
          home: InstaHomeScreen(
            viewModel: _viewModel,
            enableLaunchSideEffects: widget.enableLaunchSideEffects,
          ),
        );
      },
    );
  }
}

