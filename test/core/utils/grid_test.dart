import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  LocalDate d(String iso) => LocalDate.parse(iso);
  final today = d('2026-12-07'); // Monday

  group('levelForCount (Groove intensity)', () {
    test('0 → 0, 1–3 → same, 4+ → 4', () {
      expect(
        [-1, 0, 1, 2, 3, 4, 9].map(levelForCount),
        [0, 0, 1, 2, 3, 4, 4],
      );
    });
  });

  group('buildGrid', () {
    test('53 weeks × 7 days by default', () {
      final grid = buildGrid(today: today);
      expect(grid, hasLength(GridMetrics.weeks));
      expect(grid.every((w) => w.days.length == 7), isTrue);
    });

    test('columns run Sunday → Saturday and the last holds today', () {
      final grid = buildGrid(today: today);
      for (final week in grid) {
        expect(week.days.first.date.weekday, 0);
        expect(week.days.last.date.weekday, 6);
      }
      expect(grid.last.days.map((d) => d.date), contains(today));
      expect(grid.last.days[1].isToday, isTrue);
    });

    test('days are continuous with no gaps or repeats', () {
      final all = [for (final w in buildGrid(today: today)) ...w.days];
      for (var i = 1; i < all.length; i++) {
        expect(all[i - 1].date.daysUntil(all[i].date), 1);
      }
      expect(all.first.date, d('2025-12-07'));
    });

    test('flags today and the rest of this week as future', () {
      final last = buildGrid(today: today).last.days;
      expect(last.where((d) => d.isToday).single.date, today);
      expect(last.where((d) => d.isFuture).map((d) => d.date), [
        d('2026-12-08'),
        d('2026-12-09'),
        d('2026-12-10'),
        d('2026-12-11'),
        d('2026-12-12'),
      ]);
    });

    test('maps counts to levels; future days stay empty', () {
      final grid = buildGrid(
        today: today,
        counts: {
          today: 2,
          d('2026-12-06'): 5,
          d('2026-12-08'): 3, // future: ignored for the level
        },
      );
      final byDate = {
        for (final w in grid)
          for (final day in w.days) day.date: day,
      };
      expect(byDate[today]!.level, 2);
      expect(byDate[d('2026-12-06')]!.level, 4);
      expect(byDate[d('2026-12-08')]!.level, 0);
      expect(byDate[d('2026-12-05')]!.level, 0);
    });

    test('marks the week where each month starts', () {
      final grid = buildGrid(today: today, weeks: 6);
      // Columns start Sun Nov 1 … Sun Dec 6 2026.
      expect(grid.map((w) => w.newMonth), [11, null, null, null, 12, null]);
    });

    test('a month starting on Sunday is labelled on its own column', () {
      final grid = buildGrid(today: d('2026-11-03'), weeks: 1);
      expect(grid.single.days.first.date, d('2026-11-01'));
      expect(grid.single.newMonth, 11);
    });

    test('works on a Sunday and a Saturday today', () {
      final sunday = buildGrid(today: d('2026-12-06'), weeks: 1).single;
      expect(sunday.days.first.isToday, isTrue);
      expect(sunday.days.skip(1).every((d) => d.isFuture), isTrue);

      final saturday = buildGrid(today: d('2026-12-12'), weeks: 1).single;
      expect(saturday.days.last.isToday, isTrue);
      expect(saturday.days.any((d) => d.isFuture), isFalse);
    });
  });

  test('countByDay counts one per check-in', () {
    expect(
      countByDay([d('2026-12-07'), d('2026-12-07'), d('2026-12-06')]),
      {d('2026-12-07'): 2, d('2026-12-06'): 1},
    );
  });

  test('frozen days are marked, and stay unlit', () {
    final grid = buildGrid(
      today: d('2026-12-07'),
      weeks: 2,
      counts: {d('2026-12-06'): 1},
      frozen: {d('2026-12-05')},
    );
    final days = {
      for (final week in grid)
        for (final day in week.days) day.date: day,
    };
    expect(days[d('2026-12-05')]!.frozen, isTrue);
    expect(days[d('2026-12-05')]!.count, 0);
    expect(days[d('2026-12-06')]!.frozen, isFalse);
  });
}
