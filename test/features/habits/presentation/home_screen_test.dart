import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/demo/demo_auth_repository.dart';
import 'package:bakas/core/demo/demo_seed.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/router/stub_screen.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/habits/grid/habit_grid.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

/// Sunday 6 Dec 2026, 9:58 PM — the prototype's "SAT · DEC 5 · 9:58 PM"
/// moved to the test clock's day.
DateTime _evening() => DateTime(2026, 12, 6, 21, 58);
final _today = LocalDate.parse('2026-12-06');

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  Future<String> addHabit(String name, {String color = '#E8472A'}) =>
      db.habitsDao.createHabit(
        userId: 'u1',
        name: name,
        icon: 'run',
        color: color,
        now: DateTime.utc(2026),
      );

  Future<void> checkIn(String habitId, LocalDate day) =>
      db.checkInsDao.checkIn(habitId: habitId, userId: 'u1', date: day);

  Future<GoRouter> pumpHome(
    WidgetTester tester, {
    DateTime Function()? clock,
  }) async {
    // The prototype's phone: 390 × 844 points.
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      clock: clock ?? _evening,
    );
    return container.read(appRouterProvider);
  }

  group('Home with check-ins', () {
    late String run;
    late String read;

    setUp(() async {
      run = await addHabit('Morning run');
      read = await addHabit('Read 20 pages', color: '#2AA8E8');
      for (var i = 0; i < 3; i++) {
        await checkIn(run, _today.addDays(-i));
      }
      await checkIn(read, _today.addDays(-1));
    });

    testWidgets('greets by time of day with the name in italics', (
      tester,
    ) async {
      await pumpHome(tester);

      expect(
        find.text('Magandang gabi, Sainty.', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('SUN · DEC 6 · 9:58 PM'), findsOneWidget);
    });

    testWidgets('shows streak, days lit and done today', (tester) async {
      await pumpHome(tester);

      // Any-habit streak: Dec 4, 5, 6 → 3. Days lit: 3. Done today: 1/2.
      expect(find.text('3'), findsNWidgets(2));
      expect(find.text('day streak'), findsOneWidget);
      expect(find.text('days lit'), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
    });

    testWidgets('lists habits with their streaks', (tester) async {
      await pumpHome(tester);

      expect(find.text('Morning run'), findsOneWidget);
      expect(find.text('3 DAYS'), findsOneWidget);
      expect(find.text('Read 20 pages'), findsOneWidget);
      expect(find.text('1 DAY'), findsOneWidget);
      expect(find.byType(HabitGrid), findsOneWidget);
    });

    testWidgets('the check button checks in for today, and undoes it', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.ensureVisible(
        find.bySemanticsLabel('Mark Read 20 pages done'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mark Read 20 pages done'));
      await tester.pumpAndSettle();
      expect(find.text('2/2'), findsOneWidget);
      // Real async: Drift's query stream needs real timers.
      final todays = await tester.runAsync(
        () => db.checkInsDao.watchDay('u1', _today).first,
      );
      expect(todays, hasLength(2));

      await tester.ensureVisible(find.bySemanticsLabel('Read 20 pages, done'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Read 20 pages, done'));
      await tester.pumpAndSettle();
      expect(find.text('1/2'), findsOneWidget);
    });

    testWidgets('tapping a habit opens its detail', (tester) async {
      final router = await pumpHome(tester);

      await tester.tap(find.text('Morning run'));
      await tester.pumpAndSettle();

      expect(
        router.routerDelegate.currentConfiguration.pathParameters,
        {RouteParams.habitId: run},
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is StubScreen && w.route == AppRoute.habitDetail,
        ),
        findsOneWidget,
      );
    });

    testWidgets('the main button opens the check-in', (tester) async {
      await pumpHome(tester);

      await tester.tap(find.text('Leave today’s bakas'));
      await tester.pumpAndSettle();

      expect(find.byType(CheckInSheet), findsOneWidget);
    });
  });

  group('Home before the first check-in', () {
    testWidgets('shows the EmptyHome welcome', (tester) async {
      await addHabit('Move');
      await pumpHome(tester);

      expect(
        find.text('Welcome, Sainty.', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Your grid starts today.'), findsOneWidget);
      expect(find.text('Your habits'), findsOneWidget);
      expect(find.text('NOT YET'), findsOneWidget);
      expect(find.text('Leave your first bakas'), findsOneWidget);
      expect(find.text('day streak'), findsNothing);
    });
  });

  group('greetingFor', () {
    testWidgets('morning, noon, afternoon, evening', (tester) async {
      await pumpHome(tester);
      final l10n = tester.element(find.byType(HomeScreen)).l10n;
      String at(int hour) => greetingFor(l10n, DateTime(2026, 1, 1, hour));

      expect(at(5), 'Magandang umaga');
      expect(at(11), 'Magandang tanghali');
      expect(at(13), 'Magandang hapon');
      expect(at(18), 'Magandang gabi');
      expect(at(2), 'Magandang gabi');
    });
  });

  test('displayName capitalizes the first letter', () {
    expect(displayName('sainty'), 'Sainty');
    expect(displayName(''), '');
  });

  group('Demo mode', () {
    test('seeds the three prototype habits with their streaks', () async {
      await seedDemoData(db, today: _today, userId: demoUserId);

      final habits = await db.habitsDao.watchHabits(demoUserId).first;
      expect(habits.map((h) => h.name), [
        'Morning run',
        'Read 20 pages',
        'Journal one line',
      ]);

      Future<List<LocalDate>> daysOf(String id) async => [
        for (final c
            in await db.checkInsDao
                .watchCheckIns(id, from: _today.addDays(-400), to: _today)
                .first)
          LocalDate.parse(c.checkedDate),
      ];
      expect(currentStreak(await daysOf(habits[0].id), today: _today), 34);
      expect(currentStreak(await daysOf(habits[1].id), today: _today), 12);
      expect(await daysOf(habits[2].id), isNot(contains(_today)));
      // History reaches back about a year (sparser in the oldest months).
      final earliest = (await db.select(db.checkIns).get())
          .map((c) => c.checkedDate)
          .reduce((a, b) => a.compareTo(b) < 0 ? a : b);
      expect(
        LocalDate.parse(earliest).daysUntil(_today),
        greaterThan(300),
      );
    });

    test('is the same on every launch', () async {
      final other = openTestDatabase();
      await seedDemoData(db, today: _today, userId: demoUserId);
      await seedDemoData(other, today: _today, userId: demoUserId);

      Future<int> count(AppDatabase d) async =>
          (await d.select(d.checkIns).get()).length;
      expect(await count(db), await count(other));
    });

    test('the demo user is signed in as sainty', () {
      expect(
        DemoAuthRepository().currentStatus,
        const AuthStatus.signedIn(userId: demoUserId, username: demoUsername),
      );
    });
  });
}
