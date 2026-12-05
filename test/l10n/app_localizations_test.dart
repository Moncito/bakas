import 'package:bakas/app.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BuildContext homeContext(WidgetTester tester) =>
      tester.element(find.byType(HomeScreen));

  group('Localization', () {
    test('supports English and Filipino', () {
      expect(
        AppLocalizations.supportedLocales,
        containsAll(const [Locale('en'), Locale('fil')]),
      );
    });

    testWidgets('loads English strings for the en locale', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: BakasApp(locale: Locale('en'))),
      );

      final l10n = homeContext(tester).l10n;
      expect(l10n.localeName, 'en');
      expect(l10n.appTitle, 'Bakas');
    });

    testWidgets('loads Filipino strings and Material localizations for fil', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: BakasApp(locale: Locale('fil'))),
      );

      final context = homeContext(tester);
      expect(context.l10n.localeName, 'fil');
      expect(Localizations.localeOf(context), const Locale('fil'));
      // Flutter's own widgets (dialogs, pickers) also switch to Filipino.
      expect(
        MaterialLocalizations.of(context),
        isA<MaterialLocalizationFil>(),
      );
    });

    testWidgets('falls back to English for an unsupported device locale', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('ja')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(const ProviderScope(child: BakasApp()));

      expect(homeContext(tester).l10n.localeName, 'en');
    });
  });
}
