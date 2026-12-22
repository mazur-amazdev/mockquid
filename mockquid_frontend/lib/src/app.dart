import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'services/screenshot_config.dart';
import 'services/server_manager.dart';
import 'ui/dashboard_page.dart';
import 'ui/home_page.dart';
import 'package:mockquid/l10n/app_localizations.dart';
import 'ui/l10n.dart';

class MockquidApp extends StatefulWidget {
  const MockquidApp({super.key});

  @override
  State<MockquidApp> createState() => _MockquidAppState();
}

class _MockquidAppState extends State<MockquidApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ServerManager.instance.stopAll();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      ServerManager.instance.stopAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF0B0F1A);
    const surface = Color(0xFF141826);
    const primary = Color(0xFF2F80FF);
    const accent = Color(0xFF22E6D8);
    const textPrimary = Color(0xFFFFFFFF);
    const textSecondary = Color(0xFFA6B0CF);

    final baseText = GoogleFonts.spaceGrotesk(
      color: textPrimary,
      letterSpacing: 0.2,
    );

    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en')],
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: const ColorScheme.dark(
          primary: primary,
          secondary: accent,
          surface: surface,
          onPrimary: textPrimary,
          onSecondary: background,
          onSurface: textPrimary,
        ),
        textTheme: TextTheme(
          displayLarge: baseText.copyWith(
            fontSize: 40,
            fontWeight: FontWeight.w600,
          ),
          titleLarge: baseText.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
          titleMedium: baseText.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: baseText.copyWith(fontSize: 14),
          bodyMedium: baseText.copyWith(fontSize: 13, color: textSecondary),
          labelLarge: baseText.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: background,
          foregroundColor: textPrimary,
          elevation: 0,
          titleTextStyle: baseText.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surface.withValues(alpha: 0.9),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: accent, width: 1.2),
          ),
          labelStyle: baseText.copyWith(color: textSecondary),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: textPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: accent),
        ),
        iconTheme: const IconThemeData(color: accent),
      ),
      themeMode: ThemeMode.dark,
      home: const StartPage(),
    );
  }
}

/// Entry page. Screenshot builds can jump straight to a specific page.
class StartPage extends StatelessWidget {
  const StartPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (ScreenshotConfig.page == 'home') {
      return HomePage(title: 'Mockquid', demoMode: ScreenshotConfig.demoMode);
    }
    return const DashboardPage();
  }
}
