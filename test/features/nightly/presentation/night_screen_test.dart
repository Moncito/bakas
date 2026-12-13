import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/features/memories/presentation/day_screen.dart';
import 'package:bakas/features/nightly/domain/nightly.dart';
import 'package:bakas/features/nightly/presentation/night_screen.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  Future<ProviderContainer> openAt(WidgetTester tester, DateTime now) {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    return pumpBakasApp(
      tester,
      database: db,
      clock: () => now,
      nightPrompt: true,
    );
  }

  Future<DayEntryRow?> entryFor(WidgetTester tester, String day) async =>
      tester.runAsync<DayEntryRow?>(
        () => db.dayEntriesDao.watchEntry('u1', LocalDate.parse(day)).first,
      );

  BakasButton save(WidgetTester tester) =>
      tester.widget(find.widgetWithText(BakasButton, 'Save and sleep'));

  testWidgets('not during the day', (tester) async {
    await openAt(tester, DateTime(2026, 12, 6, 12));

    expect(find.byType(NightScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('opens by itself at night', (tester) async {
    await openAt(tester, DateTime(2026, 12, 6, 22, 30));

    expect(find.byType(NightScreen), findsOneWidget);
    expect(find.text('How was today?', findRichText: true), findsOneWidget);
    for (final mood in ['Rough', 'Meh', 'Okay', 'Good', 'Great']) {
      expect(find.text(mood), findsOneWidget);
    }
    // One tap is enough, but it has to be a mood.
    expect(save(tester).onPressed, isNull);
  });

  testWidgets('saves the mood and line for today, then closes', (
    tester,
  ) async {
    await openAt(tester, DateTime(2026, 12, 6, 22, 30));

    await tester.tap(find.text('Good'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Long shift.');
    await tester.tap(find.text('Save and sleep'));
    await tester.pumpAndSettle();

    expect(find.byType(NightScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    final entry = await entryFor(tester, '2026-12-06');
    expect(entry!.mood, Mood.good);
    expect(entry.line, 'Long shift.');
  });

  testWidgets('after midnight it saves for the day just lived', (
    tester,
  ) async {
    await openAt(tester, DateTime(2026, 12, 7, 1, 4));

    await tester.tap(find.text('Okay'));
    await tester.pump();
    await tester.tap(find.text('Save and sleep'));
    await tester.pumpAndSettle();

    expect((await entryFor(tester, '2026-12-06'))!.mood, Mood.okay);
    expect(await entryFor(tester, '2026-12-07'), isNull);
  });

  testWidgets('skip saves nothing and it stays away tonight', (tester) async {
    final container = await openAt(tester, DateTime(2026, 12, 6, 23));

    await tester.tap(find.text('Skip for tonight'));
    await tester.pumpAndSettle();
    expect(find.byType(NightScreen), findsNothing);
    expect(await entryFor(tester, '2026-12-06'), isNull);

    // Leaving and coming back to the tabs doesn't ask again.
    container.read(appRouterProvider).go('/memories');
    await tester.pumpAndSettle();
    container.read(appRouterProvider).go('/');
    await tester.pumpAndSettle();
    expect(find.byType(NightScreen), findsNothing);
    final asked = await tester.runAsync(
      () => db.settingsDao.watchValue(nightlyAskedKey('u1')).first,
    );
    expect(asked, '2026-12-06');
  });

  testWidgets('stepping into the day shows how it felt', (tester) async {
    await db.dayEntriesDao.saveEntry(
      userId: 'u1',
      date: LocalDate.parse('2026-12-05'),
      mood: Mood.great,
      line: 'Ulan pero tuloy.',
    );
    final container = await openAt(tester, DateTime(2026, 12, 6, 12));

    container.read(appRouterProvider).go('/memories/2026-12-05');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byType(DayScreen), findsOneWidget);
    expect(find.text('MOOD · GREAT'), findsOneWidget);
    expect(find.text('“Ulan pero tuloy.”'), findsOneWidget);
    expect(find.text('Before sleep'), findsOneWidget);
  });
}
