import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/profile/domain/year_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = LocalDate.parse('2026-12-06');
  List<LocalDate> days(List<String> isos) => [
    for (final iso in isos) LocalDate.parse(iso),
  ];

  test('counts this year only, up to today, each day once', () {
    final stats = YearStats.of(
      days([
        '2025-12-31', // last year
        '2026-01-01',
        '2026-01-01', // two habits, one day
        '2026-03-10',
        '2026-12-07', // tomorrow
      ]),
      today: today,
    );

    expect(stats.daysLit, 2);
  });

  test('finds the longest run and when it ended', () {
    final stats = YearStats.of(
      days([
        '2026-10-01', '2026-10-02', '2026-10-03', '2026-10-04', //
        '2026-11-20', '2026-11-21',
      ]),
      today: today,
    );

    expect(stats.longestRun, 4);
    expect(stats.longestRunEnd!.iso, '2026-10-04');
    expect(stats.runIsOngoing(today), isFalse);
  });

  test('a run that reaches today (or yesterday) is still going', () {
    final upToToday = YearStats.of(
      days(['2026-12-04', '2026-12-05', '2026-12-06']),
      today: today,
    );
    final upToYesterday = YearStats.of(
      days(['2026-12-04', '2026-12-05']),
      today: today,
    );

    expect(upToToday.runIsOngoing(today), isTrue);
    expect(upToYesterday.runIsOngoing(today), isTrue);
  });

  test('ties go to the more recent run', () {
    final stats = YearStats.of(
      days(['2026-02-01', '2026-02-02', '2026-06-01', '2026-06-02']),
      today: today,
    );

    expect(stats.longestRunEnd!.iso, '2026-06-02');
  });

  test('nothing this year', () {
    final stats = YearStats.of(const [], today: today);

    expect(stats.daysLit, 0);
    expect(stats.longestRun, 0);
    expect(stats.longestRunEnd, isNull);
  });
}
