import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/habits/grid/habit_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/golden.dart';

final _today = LocalDate.parse('2026-12-07'); // Monday

/// A deterministic year of activity: busier recently, some gaps.
Map<LocalDate, int> _activity({int days = 371}) => {
  for (var i = 0; i < days; i++)
    if ((i * 37 + 11) % 9 > 1) _today.addDays(-i): (i * 7 + 3) % 5,
};

void main() {
  group('gridDayAt', () {
    final weeks = buildGrid(today: _today, weeks: 3);
    GridDay? at(double x, double y) => gridDayAt(
      Offset(x, y),
      weeks: weeks,
      cellSize: 12,
      gap: 3,
    );

    test('finds the square under a point', () {
      expect(at(1, 1)!.date, weeks[0].days[0].date);
      expect(at(15 + 6, 2 * 15 + 6)!.date, weeks[1].days[2].date);
      expect(at(2 * 15 + 11.9, 6 * 15 + 11.9)!.date, weeks[2].days[6].date);
    });

    test('returns null in the gaps and outside', () {
      expect(at(13, 5), isNull); // horizontal gap
      expect(at(5, 13), isNull); // vertical gap
      expect(at(-1, 5), isNull);
      expect(at(3 * 15 + 1, 5), isNull); // past the last column
      expect(at(5, 7 * 15 + 1), isNull); // below Saturday
    });
  });

  group('HabitGrid', () {
    late List<MethodCall> platformCalls;

    setUp(() {
      platformCalls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            platformCalls.add(call);
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    Future<void> pumpGrid(
      WidgetTester tester, {
      Map<LocalDate, int> counts = const {},
      ValueChanged<LocalDate>? onDayTap,
      bool disableAnimations = false,
      double width = 390,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.day,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: disableAnimations),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: HabitGrid(
                    weeks: buildGrid(today: _today, counts: counts),
                    onDayTap: onDayTap,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    /// Centre of the square for [column] (0 = first) and [row] (0 = Sunday)
    /// in the painted grid.
    Offset squareCenter(WidgetTester tester, int column, int row) {
      final origin = tester.getTopLeft(find.byType(CustomPaint).last);
      const stride = GridMetrics.cellSize + GridMetrics.cellGap;
      return origin +
          Offset(
            column * stride + GridMetrics.cellSize / 2,
            row * stride + GridMetrics.cellSize / 2,
          );
    }

    testWidgets('opens scrolled to the end, with today visible', (
      tester,
    ) async {
      LocalDate? tapped;
      await pumpGrid(
        tester,
        counts: {_today: 1},
        onDayTap: (d) => tapped = d,
      );

      // Today is Monday (row 1) in the last column.
      await tester.tapAt(squareCenter(tester, GridMetrics.weeks - 1, 1));
      expect(tapped, _today);
      final todayRect = Rect.fromCenter(
        center: squareCenter(tester, GridMetrics.weeks - 1, 1),
        width: 1,
        height: 1,
      );
      final viewport = tester.getRect(find.byType(HabitGrid));
      expect(viewport.contains(todayRect.center), isTrue);
    });

    testWidgets('tapping a past day plays a selection haptic', (tester) async {
      LocalDate? tapped;
      await pumpGrid(tester, counts: _activity(), onDayTap: (d) => tapped = d);

      await tester.tapAt(squareCenter(tester, GridMetrics.weeks - 2, 3));

      expect(tapped, _today.startOfWeek.addDays(-7 + 3));
      expect(
        platformCalls.where((c) => c.method == 'HapticFeedback.vibrate'),
        [
          isA<MethodCall>().having(
            (c) => c.arguments,
            'type',
            'HapticFeedbackType.selectionClick',
          ),
        ],
      );
    });

    testWidgets('future days and gaps do nothing', (tester) async {
      var taps = 0;
      await pumpGrid(tester, counts: _activity(), onDayTap: (_) => taps++);

      // Saturday of this week is still in the future.
      await tester.tapAt(squareCenter(tester, GridMetrics.weeks - 1, 6));
      // A gap between two squares.
      await tester.tapAt(
        squareCenter(tester, GridMetrics.weeks - 3, 2) +
            const Offset(GridMetrics.cellSize / 2 + 1, 0),
      );

      expect(taps, 0);
      expect(
        platformCalls.where((c) => c.method == 'HapticFeedback.vibrate'),
        isEmpty,
      );
    });

    testWidgets('pulses today while it waits for a first check-in', (
      tester,
    ) async {
      await pumpGrid(tester);
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('stays still once today is checked in', (tester) async {
      await pumpGrid(tester, counts: {_today: 1});
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('stays still with Reduce Motion', (tester) async {
      await pumpGrid(tester, disableAnimations: true);
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('exposes the summary to screen readers', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.day,
          home: Scaffold(
            body: HabitGrid(
              weeks: buildGrid(today: _today),
              semanticLabel: 'Your year: 0 days lit',
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Your year: 0 days lit'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('HabitGridPainter', () {
    test('repaints only when its inputs change', () {
      final weeks = buildGrid(today: _today, weeks: 2);
      HabitGridPainter painter({Color? habitColor}) => HabitGridPainter(
        weeks: weeks,
        palette: AppTheme.day.extension()!,
        cellSize: 12,
        gap: 3,
        habitColor: habitColor,
      );

      expect(painter().shouldRepaint(painter()), isFalse);
      expect(
        painter().shouldRepaint(painter(habitColor: DayColors.accent)),
        isTrue,
      );
    });
  });

  unawaited(
    goldenTest(
      'HabitGrid',
      pumpBeforeTest: pumpOnce,
      fileName: 'habit_grid',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios(width: 390, [
          (
            'year of activity',
            HabitGrid(
              weeks: buildGrid(today: _today, counts: _activity(), weeks: 21),
            ),
          ),
          (
            'brand new · today waiting',
            HabitGrid(weeks: buildGrid(today: _today, weeks: 21)),
          ),
          (
            'one habit · coral',
            HabitGrid(
              weeks: buildGrid(today: _today, counts: _activity(), weeks: 26),
              habitColor: DayColors.accent,
              cellSize: 9,
            ),
          ),
        ]),
      ),
    ),
  );
}
