import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/router/stub_screen.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/habits/grid/habit_grid.dart';
import 'package:bakas/features/habits/presentation/habit_form_screen.dart';
import 'package:bakas/features/habits/presentation/habit_providers.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

/// The test clock's day (pump_app: Sun 6 Dec 2026, noon).
final _today = LocalDate.parse('2026-12-06');

void main() {
  late AppDatabase db;
  late String run;

  setUp(() async {
    db = openTestDatabase();
    run = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: defaultHabitIcon,
      color: HabitColor.coral.hex,
      now: DateTime(2025, 6, 10),
    );
  });

  Future<void> checkIn(int daysAgo, {String? note, Mood? mood}) =>
      db.checkInsDao.checkIn(
        habitId: run,
        userId: 'u1',
        date: _today.addDays(-daysAgo),
        note: note,
        mood: mood,
        now: _today
            .addDays(-daysAgo)
            .toDateTime()
            .add(
              const Duration(hours: 6, minutes: 10),
            ),
      );

  Future<GoRouter> openDetail(WidgetTester tester, String id) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester, database: db);
    final router = container.read(appRouterProvider)..go('/habits/$id');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    return router;
  }

  group('HabitDetail', () {
    testWidgets('title, schedule and start month', (tester) async {
      await openDetail(tester, run);

      expect(
        find.text('Morning run', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('DAILY · SINCE JUN 2025'), findsOneWidget);
      expect(find.byType(HabitGrid), findsOneWidget);
    });

    testWidgets('a "some days" habit lists its weekdays', (tester) async {
      final gym = await db.habitsDao.createHabit(
        userId: 'u1',
        name: 'Gym',
        icon: defaultHabitIcon,
        color: HabitColor.blue.hex,
        frequency: HabitFrequency.custom,
        customDays: [1, 3, 5],
        now: DateTime(2026, 11, 2),
      );
      await openDetail(tester, gym);

      expect(find.text('MON WED FRI · SINCE NOV 2026'), findsOneWidget);
    });

    testWidgets('current, best, total and this month', (tester) async {
      // Dec 4–6 (current 3), Nov 1–5 (best 5): total 8.
      for (final d in [0, 1, 2]) {
        await checkIn(d);
      }
      for (var d = 31; d <= 35; d++) {
        await checkIn(d);
      }
      await openDetail(tester, run);

      expect(find.text('3'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
      // Dec 1–6 due, Dec 4–6 done → 50%.
      expect(find.text('50%'), findsOneWidget);
      for (final label in ['current', 'best', 'total', 'this month']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('recent bakas: newest first, note or mood', (tester) async {
      await checkIn(3, note: 'Slow one. Legs still sore.');
      await checkIn(1, mood: Mood.good);
      await checkIn(0, note: 'Ulan pero tuloy.');
      await openDetail(tester, run);

      expect(find.text('TODAY · 6:10 AM'), findsOneWidget);
      expect(find.text('Ulan pero tuloy.'), findsOneWidget);
      expect(find.text('YESTERDAY · 6:10 AM'), findsOneWidget);
      expect(find.text('Good'), findsOneWidget);
      expect(find.text('THU · DEC 3'), findsOneWidget);
      final today = tester.getTopLeft(find.text('Ulan pero tuloy.')).dy;
      final older = tester
          .getTopLeft(find.text('Slow one. Legs still sore.'))
          .dy;
      expect(today, lessThan(older));
    });

    testWidgets('no check-ins yet', (tester) async {
      await openDetail(tester, run);

      expect(
        find.text('Your first bakas for this habit will show here.'),
        findsOneWidget,
      );
    });

    testWidgets('Edit opens the form and Back returns home', (tester) async {
      await openDetail(tester, run);

      await tester.tap(find.text('Edit'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.byType(HabitFormScreen), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('a recent bakas opens its day', (tester) async {
      await checkIn(1, note: 'New PB!');
      final router = await openDetail(tester, run);

      await tester.tap(find.text('New PB!'));
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (w) => w is StubScreen && w.route == AppRoute.day,
        ),
        findsOneWidget,
      );
      expect(
        router.routerDelegate.currentConfiguration.pathParameters,
        {RouteParams.date: '2026-12-05'},
      );
    });
  });

  group('thisMonthRate', () {
    List<LocalDate> days(List<int> dayOfMonth) => [
      for (final d in dayOfMonth) LocalDate.ymd(2026, 12, d),
    ];

    test('daily: done / days so far this month', () {
      expect(thisMonthRate(days([1, 2, 6]), today: _today), 0.5);
      expect(thisMonthRate(const [], today: _today), 0);
    });

    test('ignores other months', () {
      expect(
        thisMonthRate([LocalDate.ymd(2026, 11, 30)], today: _today),
        0,
      );
    });

    test('some days: only the habit’s weekdays are due', () {
      // Dec 2026: Mon 1? No — Tue 1 … Sun 6. Mon/Wed/Fri due: Wed 2, Fri 4.
      expect(
        thisMonthRate(days([2]), today: _today, customDays: [1, 3, 5]),
        0.5,
      );
      expect(
        thisMonthRate(days([2, 4]), today: _today, customDays: [1, 3, 5]),
        1,
      );
    });

    test('nothing due yet → 0', () {
      expect(
        thisMonthRate(
          const [],
          today: LocalDate.parse('2026-12-01'),
          customDays: [0],
        ),
        0,
      );
    });
  });
}
