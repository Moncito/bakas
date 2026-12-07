import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/habits/presentation/habit_form_screen.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  Future<GoRouter> open(WidgetTester tester, String location) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester, database: db);
    final router = container.read(appRouterProvider)..go(location);
    // Let Drift's query timers fire (fake time) so Edit loads its habit.
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    return router;
  }

  Future<List<HabitRow>> habits(
    WidgetTester tester, {
    bool includeArchived = false,
  }) async => (await tester.runAsync(
    () =>
        db.habitsDao.watchHabits('u1', includeArchived: includeArchived).first,
  ))!;

  Future<String> seedHabit() => db.habitsDao.createHabit(
    userId: 'u1',
    name: 'Morning run',
    icon: defaultHabitIcon,
    color: HabitColor.coral.hex,
    now: DateTime.utc(2026),
  );

  group('New habit', () {
    testWidgets('Home links to it', (tester) async {
      await open(tester, '/');

      await tester.tap(find.text('New habit'));
      await tester.pumpAndSettle();

      expect(find.byType(HabitFormScreen), findsOneWidget);
    });

    testWidgets('creates a "some days" habit in the chosen color', (
      tester,
    ) async {
      await open(tester, '/habits/new');

      await tester.enterText(find.byType(TextField), '  Read 20 pages ');
      await tester.tap(find.bySemanticsLabel('Blue'));
      await tester.tap(find.text('Some days'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Saturday'));
      await tester.pump();
      await tester.tap(find.text('Create habit'));
      await tester.pumpAndSettle();

      final created = (await habits(tester)).single;
      expect(created.name, 'Read 20 pages');
      expect(created.color, HabitColor.blue.hex);
      expect(created.frequency, HabitFrequency.custom);
      expect(created.customDays, [1, 3, 5, 6]);
      // Back on Home with the new habit.
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Read 20 pages'), findsOneWidget);
    });

    testWidgets('every day stores no weekdays', (tester) async {
      await open(tester, '/habits/new');

      await tester.enterText(find.byType(TextField), 'Move');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final created = (await habits(tester)).single;
      expect(created.frequency, HabitFrequency.daily);
      expect(created.customDays, isNull);
      expect(created.color, HabitColor.coral.hex);
    });

    testWidgets('needs a name', (tester) async {
      await open(tester, '/habits/new');

      await tester.tap(find.text('Create habit'));
      await tester.pumpAndSettle();

      expect(find.text('Give your habit a name'), findsOneWidget);
      expect(find.byType(HabitFormScreen), findsOneWidget);
      expect(await habits(tester), isEmpty);
    });

    testWidgets('"some days" needs at least one day', (tester) async {
      await open(tester, '/habits/new');

      await tester.enterText(find.byType(TextField), 'Gym');
      await tester.tap(find.text('Some days'));
      await tester.pump();
      for (final day in ['Monday', 'Wednesday', 'Friday']) {
        await tester.tap(find.bySemanticsLabel(day));
        await tester.pump();
      }
      await tester.tap(find.text('Create habit'));
      await tester.pumpAndSettle();

      expect(find.text('Pick at least one day'), findsOneWidget);
      expect(await habits(tester), isEmpty);
    });

    testWidgets('Cancel saves nothing', (tester) async {
      await open(tester, '/habits/new');

      await tester.enterText(find.byType(TextField), 'Gym');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.byType(HabitFormScreen), findsNothing);
      expect(await habits(tester), isEmpty);
    });
  });

  group('Edit habit', () {
    testWidgets('is prefilled and saves changes', (tester) async {
      final id = await seedHabit();
      await open(tester, '/habits/$id/edit');

      expect(find.text('Edit habit'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Morning run',
      );
      expect(find.text('Create habit'), findsNothing);

      await tester.enterText(find.byType(TextField), 'Morning run 5k');
      await tester.tap(find.bySemanticsLabel('Teal'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final edited = (await habits(tester)).single;
      expect(edited.name, 'Morning run 5k');
      expect(edited.color, HabitColor.teal.hex);
    });

    testWidgets('archive asks first, then hides it from Today', (
      tester,
    ) async {
      final id = await seedHabit();
      await db.checkInsDao.checkIn(
        habitId: id,
        userId: 'u1',
        date: LocalDate.parse('2026-12-05'),
      );
      await open(tester, '/habits/$id/edit');

      await tester.tap(find.text('Archive habit'));
      await tester.pumpAndSettle();
      expect(
        find.text('Archive Morning run?', findRichText: true),
        findsOneWidget,
      );

      await tester.tap(find.text('Archive habit').last);
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(await habits(tester), isEmpty);
      expect(await habits(tester, includeArchived: true), hasLength(1));
      // Its lit day stays on the grid.
      final rows = (await tester.runAsync(
        () => db.select(db.checkIns).get(),
      ))!;
      expect(rows.single.deletedAt, isNull);
    });

    testWidgets('"Keep it" leaves the habit alone', (tester) async {
      final id = await seedHabit();
      await open(tester, '/habits/$id/edit');

      await tester.tap(find.text('Archive habit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();

      expect(find.byType(HabitFormScreen), findsOneWidget);
      expect(await habits(tester), hasLength(1));
    });

    testWidgets('delete asks first, then removes habit and check-ins', (
      tester,
    ) async {
      final id = await seedHabit();
      await db.checkInsDao.checkIn(
        habitId: id,
        userId: 'u1',
        date: LocalDate.parse('2026-12-05'),
      );
      await open(tester, '/habits/$id/edit');

      await tester.tap(find.text('Delete habit and its check-ins'));
      await tester.pumpAndSettle();
      expect(
        find.text('Delete Morning run?', findRichText: true),
        findsOneWidget,
      );
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(await habits(tester, includeArchived: true), isEmpty);
      final rows = (await tester.runAsync(
        () => db.select(db.checkIns).get(),
      ))!;
      expect(rows.single.deletedAt, isNotNull);
    });
  });
}
