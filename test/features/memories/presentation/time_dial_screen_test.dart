import 'dart:math' as math;

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/memories/presentation/day_screen.dart';
import 'package:bakas/features/memories/presentation/memories_screen.dart';
import 'package:bakas/features/memories/presentation/time_dial_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

// The test clock is Sunday 6 Dec 2026, noon (pump_app).

void main() {
  late AppDatabase db;
  late String run;
  late List<MethodCall> haptics;

  setUp(() async {
    db = openTestDatabase();
    run = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'move',
      color: HabitColor.coral.hex,
      now: DateTime(2025),
    );
  });

  Future<void> checkIn(String day) => db.checkInsDao.checkIn(
    habitId: run,
    userId: 'u1',
    date: LocalDate.parse(day),
    now: LocalDate.parse(day).toDateTime().add(const Duration(hours: 7)),
  );

  Future<GoRouter> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    haptics = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final container = await pumpBakasApp(tester, database: db);
    final router = container.read(appRouterProvider)..go('/memories/time-dial');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    return router;
  }

  Finder dial() => find.byKey(const Key('timeDial'));

  /// Drags one finger around the dial, clockwise from the top by [degrees].
  Future<void> dragRing(WidgetTester tester, double degrees) async {
    final center = tester.getCenter(dial());
    const radius = 120.0;
    Offset at(double deg) {
      final a = deg * math.pi / 180 - math.pi / 2;
      return center + Offset(math.cos(a), math.sin(a)) * radius;
    }

    final gesture = await tester.startGesture(at(0));
    for (var d = 5.0; d <= degrees; d += 5) {
      await gesture.moveTo(at(d));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  /// Twists two fingers on the dial by [degrees] (clockwise).
  Future<void> twist(WidgetTester tester, double degrees) async {
    final center = tester.getCenter(dial());
    const radius = 80.0;
    Offset at(double deg, double start) {
      final a = (start + deg) * math.pi / 180;
      return center + Offset(math.cos(a), math.sin(a)) * radius;
    }

    final a = await tester.startGesture(at(0, -90), pointer: 1);
    final b = await tester.startGesture(at(0, 90), pointer: 2);
    for (var d = 3.0; d <= degrees; d += 3) {
      await a.moveTo(at(d, -90));
      await b.moveTo(at(d, 90));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
  }

  String? openDate(GoRouter router) => router
      .routerDelegate
      .currentConfiguration
      .pathParameters[RouteParams.date];

  testWidgets('opens on this month', (tester) async {
    await checkIn('2026-01-15');
    await open(tester);

    expect(find.text('TRAVELLING TO'), findsOneWidget);
    expect(find.text('December 2026', findRichText: true), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('THIS MONTH'), findsOneWidget);
    expect(find.text('Twist two fingers to travel through time'), findsOne);
    expect(find.text('Step into Dec 6'), findsOneWidget);
  });

  testWidgets('one finger around the ring goes back a month per tick', (
    tester,
  ) async {
    await checkIn('2026-01-15');
    await open(tester);

    await dragRing(tester, 90);

    expect(find.text('−3'), findsOneWidget);
    expect(find.text('MONTHS AGO'), findsOneWidget);
    expect(find.text('September 2026', findRichText: true), findsOneWidget);
    expect(find.text('Step into Sep 6'), findsOneWidget);
    // A click for each month crossed (Motion spec 03).
    expect(
      haptics.where((c) => c.arguments == 'HapticFeedbackType.selectionClick'),
      hasLength(3),
    );
  });

  testWidgets('two fingers twist it too', (tester) async {
    await checkIn('2026-01-15');
    await open(tester);

    await twist(tester, 60);

    expect(find.text('−2'), findsOneWidget);
    expect(find.text('October 2026', findRichText: true), findsOneWidget);
  });

  testWidgets('stops at the month of the first check-in', (tester) async {
    await checkIn('2026-11-20');
    await open(tester);

    await dragRing(tester, 180);

    expect(find.text('−1'), findsOneWidget);
    expect(find.text('November 2026', findRichText: true), findsOneWidget);
  });

  testWidgets('before any check-in it stays on this month', (tester) async {
    await open(tester);

    await dragRing(tester, 90);

    expect(find.text('0'), findsOneWidget);
    expect(find.text('No days lit'), findsOneWidget);
  });

  testWidgets('says how the month went', (tester) async {
    for (final day in [
      '2026-12-01',
      '2026-12-02',
      '2026-12-03',
      '2026-12-05',
    ]) {
      await checkIn(day);
    }
    await open(tester);

    expect(
      find.text('4 days lit · your longest run was 3 days'),
      findsOneWidget,
    );
  });

  testWidgets('screen readers step it a month at a time', (tester) async {
    final semantics = tester.ensureSemantics();
    await checkIn('2026-01-15');
    await open(tester);

    final node = tester.getSemantics(dial());
    expect(node.label, 'Time-dial');
    expect(node.value, 'This month');
    node.owner!.performAction(
      node.id,
      SemanticsAction.increase,
    );
    await tester.pumpAndSettle();

    expect(find.text('−1'), findsOneWidget);
    expect(tester.getSemantics(dial()).value, '1 month ago');
    semantics.dispose();
  });

  testWidgets('steps into the chosen day', (tester) async {
    await checkIn('2026-01-15');
    final router = await open(tester);
    await dragRing(tester, 60);

    await tester.tap(find.text('Step into Oct 6'));
    await tester.pumpAndSettle();

    expect(find.byType(DayScreen), findsOneWidget);
    expect(openDate(router), '2026-10-06');
  });

  testWidgets('close returns to Memories', (tester) async {
    await open(tester);

    await tester.tap(find.bySemanticsLabel('Close time-dial'));
    await tester.pumpAndSettle();

    expect(find.byType(TimeDialScreen), findsNothing);
    expect(find.byType(MemoriesScreen), findsOneWidget);
  });
}
