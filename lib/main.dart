import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';
import 'package:measure_ar/features/measure/presentation/screens/measure_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const MeasureArApp());
}

class MeasureArApp extends StatelessWidget {
  const MeasureArApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MeasureAR',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppleColors.background,
        colorScheme: const ColorScheme.dark(
          primary: AppleColors.measureYellow,
          secondary: Colors.white,
          surface: AppleColors.sheetSurface,
        ),
        useMaterial3: true,
      ),
      home: const MeasureScreen(),
    );
  }
}
