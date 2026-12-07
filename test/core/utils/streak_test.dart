import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = LocalDate.parse('2026-12-07');
  List<LocalDate> days(List<String> isos) => isos.map(LocalDate.parse).toList();

  group('currentStreak (Groove calculateStreak)', () {
    test('no check-ins → 0', () {
      expect(currentStreak(const [], today: today), 0);
    });

    test('counts consecutive days ending today', () {
      expect(
        currentStreak(
          days(['2026-12-05', '2026-12-06', '2026-12-07']),
          today: today,
        ),
        3,
      );
    });

    test('a streak ending yesterday is still alive (grace day)', () {
      expect(
        currentStreak(days(['2026-12-05', '2026-12-06']), today: today),
        2,
      );
    });

    test('last check-in two days ago → 0', () {
      expect(
        currentStreak(days(['2026-12-04', '2026-12-05']), today: today),
        0,
      );
    });

    test('stops at the first gap', () {
      expect(
        currentStreak(
          days(['2026-12-01', '2026-12-02', '2026-12-05', '2026-12-06']),
          today: today,
        ),
        2,
      );
    });

    test('order and duplicates do not matter', () {
      expect(
        currentStreak(
          days(['2026-12-07', '2026-12-05', '2026-12-06', '2026-12-07']),
          today: today,
        ),
        3,
      );
    });

    test('crosses month and year boundaries', () {
      expect(
        currentStreak(
          days(['2026-12-30', '2026-12-31', '2027-01-01']),
          today: LocalDate.parse('2027-01-01'),
        ),
        3,
      );
    });

    test('ignores days after today (Groove returned 0 here)', () {
      expect(
        currentStreak(
          days(['2026-12-06', '2026-12-07', '2026-12-09']),
          today: today,
        ),
        2,
      );
    });
  });

  group('bestStreak (Groove calculateBestStreak)', () {
    test('no check-ins → 0, one day → 1', () {
      expect(bestStreak(const [], today: today), 0);
      expect(bestStreak(days(['2026-01-01']), today: today), 1);
    });

    test('longest run anywhere in history', () {
      expect(
        bestStreak(
          days([
            '2026-01-01', '2026-01-02', //
            '2026-03-10', '2026-03-11', '2026-03-12', '2026-03-13', //
            '2026-12-06', '2026-12-07',
          ]),
          today: today,
        ),
        4,
      );
    });

    test('a run that is still going counts', () {
      expect(
        bestStreak(
          days(['2026-01-01', '2026-12-05', '2026-12-06', '2026-12-07']),
          today: today,
        ),
        3,
      );
    });

    test('duplicates and leap days', () {
      expect(
        bestStreak(
          days(['2028-02-28', '2028-02-29', '2028-02-29', '2028-03-01']),
          today: LocalDate.parse('2028-03-02'),
        ),
        3,
      );
    });
  });

  group('totalDays (Groove calculateTotalDays)', () {
    test('counts distinct days up to today', () {
      expect(
        totalDays(
          days(['2026-12-01', '2026-12-01', '2026-12-07', '2026-12-20']),
          today: today,
        ),
        2,
      );
    });
  });

  test('streakStats returns all three', () {
    expect(
      streakStats(
        days(['2026-11-01', '2026-11-02', '2026-11-03', '2026-12-07']),
        today: today,
      ),
      (current: 1, best: 3, total: 4),
    );
  });
}
