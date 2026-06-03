import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:fvp/fvp.dart' as fvp;
import 'screens/tv_home.dart';

void main() async {
  // Ensure Flutter engine is initialized
  WidgetsFlutterBinding.ensureInitialized();

  // Register fvp when on Windows to handle all IPTV stream formats
  if (Platform.isWindows) {
    try {
      fvp.registerWith(options: {
        'platforms': ['windows'],
      });
      debugPrint("✅ Windows 全能视频解码核心 (FVP) 已强制物理注入成功！");
    } catch (e) {
      debugPrint("❌ Windows 播放器核心注入失败: $e");
    }
  }

  // Configure TV landscape orientation and immersive full screen
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  runApp(const TVBoxApp());
}

class TVBoxApp extends StatelessWidget {
  const TVBoxApp({super.key});

  @override
  Widget build(BuildContext context) {
    const skyBlue = Color(0xFF0EA5E9);

    return MaterialApp(
      title: 'TVBox Live',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: skyBlue,
          brightness: Brightness.dark,
          background: const Color(0xFF0B1329), // Deep rich blue
          surface: const Color(0xFF0F172A),     // Dark slate
        ),
        scaffoldBackgroundColor: const Color(0xFF0B1329),
        // Custom font/typography defaults (Clean Modern sans-serif)
        textTheme: const TextTheme(
          headlineMedium: TextStyle(fontFamily: 'Roboto', color: Colors.white, letterSpacing: 0.5),
          titleMedium: TextStyle(fontFamily: 'Roboto', color: Colors.white70),
          bodyMedium: TextStyle(fontFamily: 'Roboto', color: Colors.white60),
        ),
        // Visual enhancements for inputs
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.black.withOpacity(0.2),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: skyBlue, width: 2),
          ),
        ),
      ),
      home: const TvHomeScreen(),
    );
  }
}
