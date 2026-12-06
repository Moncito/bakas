import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(2026, 12, 6, hour, minute);

  group('isNightHour', () {
    test('is true from 22:00 up to 05:00', () {
      expect(isNightHour(at(21, 59)), isFalse);
      expect(isNightHour(at(22)), isTrue);
      expect(isNightHour(at(0)), isTrue);
      expect(isNightHour(at(4, 59)), isTrue);
      expect(isNightHour(at(5)), isFalse);
      expect(isNightHour(at(12)), isFalse);
    });
  });

  group('nextAmbientChange', () {
    test('before 05:00 → 05:00 today', () {
      expect(nextAmbientChange(at(3)), at(5));
    });

    test('during the day → 22:00 today', () {
      expect(nextAmbientChange(at(5)), at(22));
      expect(nextAmbientChange(at(13, 30)), at(22));
    });

    test('after 22:00 → 05:00 tomorrow, across month ends', () {
      expect(nextAmbientChange(at(22)), DateTime(2026, 12, 7, 5));
      expect(
        nextAmbientChange(DateTime(2026, 12, 31, 23)),
        DateTime(2027, 1, 1, 5),
      );
    });
  });

  group('app theme', () {
    Color background(WidgetTester tester) => Theme.of(
      tester.element(find.byType(HomeScreen)),
    ).scaffoldBackgroundColor;

    testWidgets('uses the day theme at midday', (tester) async {
      await pumpBakasApp(tester, clock: () => at(12));

      expect(background(tester), DayColors.background);
    });

    testWidgets('uses the night theme during night hours', (tester) async {
      await pumpBakasApp(tester, clock: () => at(23));

      expect(background(tester), NightColors.background);
    });

    testWidgets('follows the phone dark mode during the day', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await pumpBakasApp(tester, clock: () => at(12));

      expect(background(tester), NightColors.background);
    });

    testWidgets('switches to night at 22:00 without a restart', (tester) async {
      var now = at(21, 59);
      await pumpBakasApp(tester, clock: () => now);
      expect(background(tester), DayColors.background);

      now = at(22);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();

      expect(background(tester), NightColors.background);
    });
  });
}
