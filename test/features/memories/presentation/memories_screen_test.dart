import 'dart:io';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/memories/presentation/day_screen.dart';
import 'package:bakas/features/memories/presentation/memories_screen.dart';
import 'package:bakas/features/memories/presentation/time_dial_screen.dart';
import 'package:bakas/features/onboarding/presentation/permissions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

// The test clock is Sunday 6 Dec 2026, noon (pump_app).

void main() {
  late AppDatabase db;
  late String run;
  late String read;

  setUp(() async {
    db = openTestDatabase();
    Future<String> habit(String name) => db.habitsDao.createHabit(
      userId: 'u1',
      name: name,
      icon: 'move',
      color: HabitColor.coral.hex,
      now: DateTime(2025),
    );
    run = await habit('Morning run');
    read = await habit('Read');
  });

  Future<void> checkIn(
    String habit,
    String day, {
    String? note,
    String? photo,
  }) => db.checkInsDao.checkIn(
    habitId: habit,
    userId: 'u1',
    date: LocalDate.parse(day),
    note: note,
    photoPath: photo,
    now: LocalDate.parse(day).toDateTime().add(const Duration(hours: 7)),
  );

  Future<GoRouter> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      overrides: [
        documentsDirectoryProvider.overrideWith(
          (ref) async => Directory.systemTemp,
        ),
      ],
    );
    final router = container.read(appRouterProvider)..go('/memories');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    return router;
  }

  String? openDate(GoRouter router) => router
      .routerDelegate
      .currentConfiguration
      .pathParameters[RouteParams.date];

  group('Memories, empty', () {
    testWidgets('shows what unlocks, and leads to a first check-in', (
      tester,
    ) async {
      await open(tester);

      expect(
        find.text('Nothing to look back on yet.', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('DAY 1'), findsOneWidget);
      expect(find.text('Your first week glows as one'), findsOneWidget);
      expect(find.text('DAY 30'), findsOneWidget);
      expect(find.text('Import past photos instead'), findsOneWidget);

      await tester.tap(find.text('Leave today’s bakas'));
      await tester.pumpAndSettle();
      expect(find.byType(CheckInSheet), findsOneWidget);
    });

    testWidgets('or to importing past photos, and back', (tester) async {
      await open(tester);

      await tester.tap(find.text('Import past photos instead'));
      await tester.pumpAndSettle();
      expect(find.byType(PermissionsScreen), findsOneWidget);

      await tester.tap(find.text('Maybe later'));
      await tester.pumpAndSettle();
      expect(find.byType(MemoriesScreen), findsOneWidget);
    });
  });

  group('Memories', () {
    testWidgets('the month calendar with its counts', (tester) async {
      await checkIn(run, '2026-12-01', photo: 'photos/a.jpg');
      await checkIn(read, '2026-12-01');
      await checkIn(run, '2026-12-05');
      await open(tester);

      expect(find.text('Memories'), findsWidgets);
      expect(find.text('DECEMBER 2026'), findsOneWidget);
      expect(find.text('2 days lit', findRichText: true), findsOneWidget);
      expect(find.text('1 photo', findRichText: true), findsOneWidget);
      // Nothing a year, a month or a week ago: no card.
      expect(find.textContaining('ON THIS DAY'), findsNothing);
    });

    testWidgets('steps back to earlier months, not past the first', (
      tester,
    ) async {
      await checkIn(run, '2026-11-10');
      await checkIn(run, '2026-12-05');
      await open(tester);

      // Nothing after this month.
      await tester.tap(find.bySemanticsLabel('Next month'));
      await tester.pumpAndSettle();
      expect(find.text('DECEMBER 2026'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('NOVEMBER 2026'), findsOneWidget);
      expect(find.text('1 day lit', findRichText: true), findsOneWidget);
      expect(find.text('0 photos', findRichText: true), findsOneWidget);

      // November holds the first check-in.
      await tester.tap(find.bySemanticsLabel('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('NOVEMBER 2026'), findsOneWidget);
    });

    testWidgets('imported photos fill the calendar as memories, not days lit', (
      tester,
    ) async {
      await db.importedPhotosDao.addAll(
        'u1',
        [
          (photoPath: 'photos/old-a.jpg', takenAt: DateTime(2026, 12, 3, 9)),
          (photoPath: 'photos/old-b.jpg', takenAt: DateTime(2026, 12, 3, 10)),
        ],
        newId: () => '${DateTime.now().microsecondsSinceEpoch}',
      );
      // No check-in yet: the imports alone make Memories worth opening.
      await open(tester);

      expect(find.text('DECEMBER 2026'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Open Dec 3, 2026, imported photos'),
        findsOneWidget,
      );
      expect(find.text('0 days lit', findRichText: true), findsOneWidget);
      expect(find.text('2 photos', findRichText: true), findsOneWidget);
      final cell = tester.widget<Material>(
        find
            .descendant(
              of: find.bySemanticsLabel('Open Dec 3, 2026, imported photos'),
              matching: find.byType(Material),
            )
            .first,
      );
      final shape = cell.shape! as RoundedRectangleBorder;
      expect(shape.side, isNot(BorderSide.none));
    });

    testWidgets('a day opens its Day; future days do not', (tester) async {
      await checkIn(run, '2026-12-05');
      final router = await open(tester);

      expect(find.bySemanticsLabel('Open Dec 7, 2026'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Open Dec 3, 2026'));
      await tester.pumpAndSettle();

      expect(find.byType(DayScreen), findsOneWidget);
      expect(openDate(router), '2026-12-03');
    });

    testWidgets('On this day: a year ago comes first', (tester) async {
      await checkIn(run, '2025-12-06', note: 'Your first 5K');
      await checkIn(run, '2026-11-06', note: 'Not this one');
      final router = await open(tester);

      expect(find.text('ON THIS DAY · 1 YEAR AGO'), findsOneWidget);
      expect(find.text('Your first 5K. Dec 6, 2025.'), findsOneWidget);

      await tester.tap(find.text('Your first 5K. Dec 6, 2025.'));
      await tester.pumpAndSettle();
      expect(openDate(router), '2025-12-06');
    });

    testWidgets('On this day goes back to older imported photos', (
      tester,
    ) async {
      await checkIn(run, '2026-12-05');
      await db.importedPhotosDao.addAll('u1', [
        (photoPath: 'photos/old.jpg', takenAt: DateTime(2023, 12, 6, 9)),
      ], newId: () => 'old');
      final router = await open(tester);

      expect(find.text('ON THIS DAY · 3 YEARS AGO'), findsOneWidget);
      // Nothing written that day: just its date.
      await tester.tap(find.text('Dec 6, 2023.'));
      await tester.pumpAndSettle();
      expect(openDate(router), '2023-12-06');
    });

    testWidgets('On this day falls back to a month, then a week ago', (
      tester,
    ) async {
      await checkIn(run, '2026-11-29');
      await checkIn(read, '2026-11-29');
      await open(tester);

      expect(find.text('ON THIS DAY · 1 WEEK AGO'), findsOneWidget);
      // No note that day: its habits.
      expect(find.text('Morning run · Read. Nov 29, 2026.'), findsOneWidget);
    });

    testWidgets('the time-dial button opens the time-dial', (tester) async {
      await checkIn(run, '2026-12-05');
      await open(tester);

      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.byIcon(Icons.history_rounded)),
        matchesSemantics(label: 'Open time-dial', isButton: true),
      );
      semantics.dispose();
      await tester.tap(find.byIcon(Icons.history_rounded));
      await tester.pumpAndSettle();

      expect(
        find.byType(TimeDialScreen),
        findsOneWidget,
      );
    });
  });

  testWidgets('MemoriesScreen is the Memories tab', (tester) async {
    await open(tester);
    expect(find.byType(MemoriesScreen), findsOneWidget);
  });
}
