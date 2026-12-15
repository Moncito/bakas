import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/habits/data/freeze_providers.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/features/habits/presentation/streak_broken_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

/// Sunday 6 Dec 2026, the helpers' clock.
final _today = LocalDate.parse('2026-12-06');

void main() {
  late AppDatabase db;
  late String run;

  setUp(() async {
    db = openTestDatabase();
    run = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'x',
      color: '#E8472A',
      now: DateTime.utc(2026),
    );
  });

  Future<void> checkIn(String habit, int daysAgo) => db.checkInsDao.checkIn(
    habitId: habit,
    userId: 'u1',
    date: _today.addDays(-daysAgo),
  );

  /// Four days in a row, then yesterday missed.
  Future<void> breakStreak(String habit) async {
    for (final daysAgo in [5, 4, 3, 2]) {
      await checkIn(habit, daysAgo);
    }
  }

  Future<List<CheckInRow>> frozenRows() => db.checkInsDao
      .watchFrozen('u1', from: _today.addDays(-40), to: _today)
      .first;

  Future<void> open(WidgetTester tester, {String? habit}) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester, database: db);
    container
        .read(appRouterProvider)
        .go('/habits/${habit ?? run}/streak-broken');
    await tester.pumpAndSettle();
  }

  group('StreakBroken', () {
    testWidgets('offers a freeze or a fresh start for the lost streak', (
      tester,
    ) async {
      await tester.runAsync(() => breakStreak(run));
      await open(tester);

      expect(find.text('YOU MISSED YESTERDAY · MORNING RUN'), findsOneWidget);
      expect(find.textContaining('4 days is still 4 days.'), findsOneWidget);
      expect(find.text('Use a streak freeze'), findsOneWidget);
      expect(
        find.text('Keeps your 4 days. 1 left this month.'),
        findsOneWidget,
      );
      expect(find.text('Start fresh today'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Yesterday was missed')),
        findsOneWidget,
      );
      // Opening it counts as asked for yesterday.
      final asked = await tester.runAsync(
        () => db.settingsDao.watchValue(streakAskedKey('u1')).first,
      );
      expect(asked, _today.addDays(-1).iso);
    });

    testWidgets('a freeze covers yesterday and keeps the streak', (
      tester,
    ) async {
      await tester.runAsync(() => breakStreak(run));
      await open(tester);

      await tester.tap(find.text('Use a streak freeze'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();

      expect(find.text('Streak saved.'), findsOneWidget);
      expect(
        find.textContaining('Your 4-day streak continues'),
        findsOneWidget,
      );
      expect(find.text('Use a streak freeze'), findsNothing);
      final rows = (await tester.runAsync(frozenRows))!;
      expect(rows.single.checkedDate, _today.addDays(-1).iso);
      expect(rows.single.habitId, run);
    });

    testWidgets('starting fresh stores nothing', (tester) async {
      await tester.runAsync(() => breakStreak(run));
      await open(tester);

      await tester.tap(find.text('Start fresh today'));
      await tester.pumpAndSettle();

      expect(find.text('Day 1, again.'), findsOneWidget);
      expect(
        find.text(
          'Your past 4 days stay lit on your grid. Today starts a new run.',
        ),
        findsOneWidget,
      );
      expect(await tester.runAsync(frozenRows), isEmpty);
    });

    testWidgets("with this month's freeze used, it can't be picked", (
      tester,
    ) async {
      final other = (await tester.runAsync(
        () => db.habitsDao.createHabit(
          userId: 'u1',
          name: 'Read',
          icon: 'x',
          color: '#E8472A',
          now: DateTime.utc(2026),
        ),
      ))!;
      await tester.runAsync(() async {
        await breakStreak(run);
        await db.checkInsDao.freeze(
          habitId: other,
          userId: 'u1',
          date: _today.addDays(-3),
        );
      });
      await open(tester);

      expect(find.text('No freezes left this month'), findsOneWidget);
      await tester.tap(find.text('Use a streak freeze'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Okay lang. Life happens.'), findsOneWidget);
    });

    testWidgets('the button opens the check-in for this habit', (
      tester,
    ) async {
      await tester.runAsync(() => breakStreak(run));
      await open(tester);

      await tester.tap(find.text('Leave today’s bakas'));
      await tester.pumpAndSettle();

      final sheet = tester.widget<CheckInSheet>(find.byType(CheckInSheet));
      expect(sheet.initialHabitId, run);
    });

    testWidgets('close goes back', (tester) async {
      await tester.runAsync(() => breakStreak(run));
      await open(tester);

      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pumpAndSettle();

      expect(find.byType(StreakBrokenScreen), findsNothing);
    });
  });

  group('opened by the app', () {
    Future<void> launch(WidgetTester tester, {int hour = 12}) async {
      tester.view
        ..physicalSize = const Size(1170, 2532)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpBakasApp(
        tester,
        database: db,
        streakPrompt: true,
        clock: () => DateTime(2026, 12, 6, hour),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('once, for the longest streak lost yesterday', (tester) async {
      final read = (await tester.runAsync(
        () => db.habitsDao.createHabit(
          userId: 'u1',
          name: 'Read',
          icon: 'x',
          color: '#E8472A',
          now: DateTime.utc(2026),
        ),
      ))!;
      await tester.runAsync(() async {
        await breakStreak(run);
        for (final daysAgo in [4, 3, 2]) {
          await checkIn(read, daysAgo);
        }
      });
      await launch(tester);

      expect(find.byType(StreakBrokenScreen), findsOneWidget);
      expect(find.text('YOU MISSED YESTERDAY · MORNING RUN'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(StreakBrokenScreen), findsNothing);
    });

    testWidgets('not for a streak shorter than three days', (tester) async {
      await tester.runAsync(() async {
        await checkIn(run, 3);
        await checkIn(run, 2);
      });
      await launch(tester);

      expect(find.byType(StreakBrokenScreen), findsNothing);
    });

    testWidgets('not when yesterday was not due', (tester) async {
      // Mon/Wed/Fri; yesterday was a Saturday.
      final some = (await tester.runAsync(
        () => db.habitsDao.createHabit(
          userId: 'u1',
          name: 'Swim',
          icon: 'x',
          color: '#E8472A',
          frequency: HabitFrequency.custom,
          customDays: const [1, 3, 5],
          now: DateTime.utc(2026),
        ),
      ))!;
      await tester.runAsync(() async {
        for (final daysAgo in [6, 4, 2]) {
          await checkIn(some, daysAgo);
        }
      });
      await launch(tester);

      expect(find.byType(StreakBrokenScreen), findsNothing);
    });

    testWidgets('not again once asked about yesterday', (tester) async {
      await tester.runAsync(() async {
        await breakStreak(run);
        await db.settingsDao.setValue(
          streakAskedKey('u1'),
          _today.addDays(-1).iso,
        );
      });
      await launch(tester);

      expect(find.byType(StreakBrokenScreen), findsNothing);
    });

    testWidgets('not at night', (tester) async {
      await tester.runAsync(() => breakStreak(run));
      await launch(tester, hour: 23);

      expect(find.byType(StreakBrokenScreen), findsNothing);
    });
  });
}
