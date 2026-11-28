import 'package:flutter/material.dart';

import 'presentation/pages/main_shell_page.dart';

class ObdScannerApp extends StatelessWidget {
  const ObdScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF0EA5E9),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xFF0B1120),
    );

    return MaterialApp(
      title: 'Mobile Car Scanner (OBD-II)',
      debugShowCheckedModeBanner: false,
      theme: baseTheme,
      home: const MainShellPage(),
    );
  }
}
