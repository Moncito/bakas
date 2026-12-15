import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter/foundation.dart';

/// The You tab's year in sentences (prototype Profile: "You showed up 128
/// days this year. Your longest run was 41 days, back in October.").
@immutable
class YearStats {
  const YearStats({
    required this.daysLit,
    required this.longestRun,
    required this.longestRunEnd,
  });

  /// Computed from the days checked in (any habit) — only this calendar
  /// year's, up to [today].
  factory YearStats.of(Iterable<LocalDate> days, {required LocalDate today}) {
    final isos = {
      for (final day in days)
        if (day.year == today.year && day.iso.compareTo(today.iso) <= 0)
          day.iso,
    }.toList()..sort();
    final year = [for (final iso in isos) LocalDate.parse(iso)];

    var best = 0;
    LocalDate? bestEnd;
    var run = 0;
    LocalDate? previous;
    for (final day in year) {
      run = previous != null && previous.addDays(1).iso == day.iso
          ? run + 1
          : 1;
      // Ties go to the more recent run.
      if (run >= best) {
        best = run;
        bestEnd = day;
      }
      previous = day;
    }
    return YearStats(
      daysLit: year.length,
      longestRun: best,
      longestRunEnd: bestEnd,
    );
  }

  /// Days this year with at least one check-in.
  final int daysLit;

  /// The most days in a row this year.
  final int longestRun;

  /// The last day of [longestRun], or null with no check-ins this year.
  final LocalDate? longestRunEnd;

  /// Whether the longest run is still going (it reaches [today] or
  /// yesterday, so today can still continue it).
  bool runIsOngoing(LocalDate today) {
    final end = longestRunEnd;
    if (end == null) return false;
    return end.iso == today.iso || end.iso == today.addDays(-1).iso;
  }
}
