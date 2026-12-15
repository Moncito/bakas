import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:bakas/features/habits/domain/streak_freeze.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = LocalDate.parse('2026-12-07'); // Monday
  List<LocalDate> days(List<String> isos) => isos.map(LocalDate.parse).toList();
  final everyDay = dueOn(null);

  group('freezesLeft', () {
    test('one a month, shared by all habits', () {
      expect(freezesLeft(const [], day: today), 1);
      expect(freezesLeft(days(['2026-12-01']), day: today), 0);
    });

    test("last month's freeze doesn't count", () {
      expect(freezesLeft(days(['2026-11-30']), day: today), 1);
      expect(freezesLeft(days(['2025-12-03']), day: today), 1);
    });

    test('never below zero', () {
      expect(freezesLeft(days(['2026-12-01', '2026-12-02']), day: today), 0);
    });
  });

  group('streakLostYesterday', () {
    test('the run before a missed yesterday', () {
      expect(
        streakLostYesterday(
          days(['2026-12-02', '2026-12-03', '2026-12-04', '2026-12-05']),
          today: today,
          isDue: everyDay,
        ),
        4,
      );
    });

    test('null when yesterday was kept', () {
      expect(
        streakLostYesterday(
          days(['2026-12-04', '2026-12-05', '2026-12-06']),
          today: today,
          isDue: everyDay,
        ),
        isNull,
      );
    });

    test('null for runs shorter than $minStreakToRescue days', () {
      expect(
        streakLostYesterday(
          days(['2026-12-04', '2026-12-05']),
          today: today,
          isDue: everyDay,
        ),
        isNull,
      );
    });

    test('null when two days were missed', () {
      expect(
        streakLostYesterday(
          days(['2026-12-01', '2026-12-02', '2026-12-03', '2026-12-04']),
          today: today,
          isDue: everyDay,
        ),
        isNull,
      );
    });

    test('null when yesterday was not due', () {
      // Sunday 6 Dec is not a Mon/Wed/Fri day.
      expect(
        streakLostYesterday(
          days(['2026-11-30', '2026-12-02', '2026-12-04']),
          today: today,
          isDue: dueOn(const [1, 3, 5]),
        ),
        isNull,
      );
    });

    test('a freeze inside the run counts', () {
      expect(
        streakLostYesterday(
          days(['2026-12-03', '2026-12-04', '2026-12-05']),
          today: today,
          isDue: everyDay,
        ),
        3,
      );
    });
  });
}
