import 'package:flutter/material.dart';
import 'package:irctc_booking_mobile/ui/view_models/irctc_booking_view_model.dart';
import 'package:irctc_booking_mobile/ui/views/irctc_home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const IrctcBookingMobileApp());
}

class IrctcBookingMobileApp extends StatefulWidget {
  const IrctcBookingMobileApp({
    super.key,
    this.viewModel,
  });

  final IrctcBookingViewModel? viewModel;

  @override
  State<IrctcBookingMobileApp> createState() => _IrctcBookingMobileAppState();
}

class _IrctcBookingMobileAppState extends State<IrctcBookingMobileApp> {
  late final IrctcBookingViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? IrctcBookingViewModel();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final isDark = _viewModel.isDarkMode;
        return MaterialApp(
          title: 'IRCTC RailAssist AI (MCP)',
          debugShowCheckedModeBanner: false,
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorSchemeSeed: const Color(0xFF1D4ED8),
            fontFamily: 'Rajdhani',
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorSchemeSeed: const Color(0xFF1D4ED8),
            fontFamily: 'Rajdhani',
          ),
          home: IrctcHomeScreen(viewModel: _viewModel),
        );
      },
    );
  }
}
