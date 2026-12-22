import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mockquid/l10n/app_localizations.dart';
import 'package:mockquid/src/ui/home_page.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en')],
    home: child,
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('HomePage in demo mode', () {
    testWidgets('renders title and tagline', (tester) async {
      await tester.pumpWidget(
        _wrap(const HomePage(title: 'Mockquid', demoMode: true)),
      );
      await tester.pump();

      expect(find.text('Mockquid'), findsWidgets);
      expect(find.text('Mock APIs. Instantly.'), findsOneWidget);
    });

    testWidgets('shows Server, OpenAPI Spec, and Status sections', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const HomePage(title: 'Mockquid', demoMode: true)),
      );
      await tester.pump();

      expect(find.text('Server'), findsOneWidget);
      expect(find.text('OpenAPI Spec'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);
    });

    testWidgets('shows Routes section with demo routes after scrolling', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const HomePage(title: 'Mockquid', demoMode: true)),
      );
      await tester.pump();

      // Scroll down to reveal the Routes section
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pump();

      expect(find.text('Routes'), findsOneWidget);
    });

    testWidgets('shows save button in app bar', (tester) async {
      await tester.pumpWidget(
        _wrap(const HomePage(title: 'Mockquid', demoMode: true)),
      );
      await tester.pump();

      expect(find.text('Save'), findsOneWidget);
    });
  });
}
