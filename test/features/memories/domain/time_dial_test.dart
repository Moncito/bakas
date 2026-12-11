import 'dart:math' as math;

import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/memories/domain/time_dial.dart';
import 'package:flutter_test/flutter_test.dart';

LocalDate _d(String iso) => LocalDate.parse(iso);

void main() {
  const month = TimeDial.monthAngle;

  test('one big tick is a month; a full turn is a year', () {
    expect(month * 12, closeTo(2 * math.pi, 1e-9));
  });

  group('monthsBackFor', () {
    test('rounds to the nearest month', () {
      expect(TimeDial.monthsBackFor(0, maxMonths: 24), 0);
      expect(TimeDial.monthsBackFor(month * 0.49, maxMonths: 24), 0);
      expect(TimeDial.monthsBackFor(month * 0.51, maxMonths: 24), 1);
      expect(TimeDial.monthsBackFor(month * 13.2, maxMonths: 24), 13);
    });

    test('stays between this month and the first check-in', () {
      expect(TimeDial.monthsBackFor(-month, maxMonths: 5), 0);
      expect(TimeDial.monthsBackFor(month * 9, maxMonths: 5), 5);
    });
  });

  test('clampAngle gives a little past either end', () {
    expect(TimeDial.clampAngle(month * 2, maxMonths: 5), month * 2);
    expect(TimeDial.clampAngle(-month, maxMonths: 5), -month / 3);
    expect(TimeDial.clampAngle(month * 9, maxMonths: 5), month * 5 + month / 3);
  });

  group('turn', () {
    test('clockwise on screen is positive', () {
      const top = Offset(0, -1);
      const right = Offset(1, 0);
      expect(TimeDial.turn(top, right), closeTo(math.pi / 2, 1e-9));
      expect(TimeDial.turn(right, top), closeTo(-math.pi / 2, 1e-9));
    });

    test('ignores the length of the vectors and the center itself', () {
      expect(
        TimeDial.turn(const Offset(0, -5), const Offset(3, 0)),
        closeTo(math.pi / 2, 1e-9),
      );
      expect(TimeDial.turn(Offset.zero, const Offset(1, 0)), 0);
    });
  });

  test('maxMonthsBack counts whole months to the first check-in', () {
    final today = _d('2026-12-06');
    expect(TimeDial.maxMonthsBack(today: today), 0);
    expect(TimeDial.maxMonthsBack(today: today, first: _d('2026-12-01')), 0);
    expect(TimeDial.maxMonthsBack(today: today, first: _d('2026-11-30')), 1);
    expect(TimeDial.maxMonthsBack(today: today, first: _d('2025-10-14')), 14);
  });

  test('dayFor keeps the day of the month, clamped', () {
    expect(TimeDial.dayFor(_d('2026-12-06'), 0).iso, '2026-12-06');
    expect(TimeDial.dayFor(_d('2026-12-06'), 2).iso, '2026-10-06');
    expect(TimeDial.dayFor(_d('2026-12-31'), 1).iso, '2026-11-30');
  });
}
