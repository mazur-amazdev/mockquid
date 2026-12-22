import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockquid/l10n/app_localizations.dart';
import 'package:mockquid/src/ui/rule_editor_dialog.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en')],
    home: Scaffold(body: child),
  );
}

void main() {
  group('RuleEditorDialog', () {
    testWidgets('renders dialog with route key in title', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const RuleEditorDialog(
                  routeKey: 'GET /orders',
                  initialRules: {},
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.textContaining('GET /orders'), findsOneWidget);
    });

    testWidgets('pre-fills fields from initialRules', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const RuleEditorDialog(
                  routeKey: 'GET /users',
                  initialRules: {
                    'fixedDelayMs': 250,
                    'failureRate': 0.1,
                    'forceStatus': 503,
                  },
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextField, '250'), findsOneWidget);
      expect(find.widgetWithText(TextField, '0.1'), findsOneWidget);
      expect(find.widgetWithText(TextField, '503'), findsOneWidget);
    });

    testWidgets('Cancel button closes dialog and returns null', (tester) async {
      Map<String, dynamic>? result;
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showDialog<Map<String, dynamic>>(
                  context: context,
                  builder: (_) => const RuleEditorDialog(
                    routeKey: 'POST /items',
                    initialRules: {},
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(result, isNull);
    });

    testWidgets('Save button returns payload with entered values', (
      tester,
    ) async {
      Map<String, dynamic>? result;
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showDialog<Map<String, dynamic>>(
                  context: context,
                  builder: (_) => const RuleEditorDialog(
                    routeKey: 'GET /products',
                    initialRules: {},
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Enter a delay value in the first TextField
      final delayField = find.ancestor(
        of: find.textContaining('fixedDelayMs'),
        matching: find.byType(TextField),
      );
      await tester.enterText(delayField.first, '500');

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!['fixedDelayMs'], 500);
    });
  });
}
