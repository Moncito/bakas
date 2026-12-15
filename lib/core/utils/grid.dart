import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter/foundation.dart';

/// Contribution grid data, ported from Groove `lib/grid.ts`.
///
/// Changes from Groove:
/// * Weeks are aligned Sunday → Saturday (the prototype's S M T W T F S),
///   [GridMetrics.weeks] columns, the last one holding today. Groove took
///   "52 weeks ago → today", so columns started on a random weekday.
/// * Month labels are data ([GridWeek.newMonth]), formatted by the UI with
///   the user's locale — not English strings.
/// * Days after today are kept (the grid stays rectangular) but flagged.

/// Glow level 0–4 for a day's check-in count (Groove: 1, 2, 3, 4+).
int levelForCount(int count) => count <= 0 ? 0 : (count >= 4 ? 4 : count);

/// One square of the grid.
@immutable
class GridDay {
  const GridDay({
    required this.date,
    required this.count,
    required this.isToday,
    required this.isFuture,
    this.frozen = false,
  });

  final LocalDate date;

  /// Check-ins on this day (across the habits the grid shows).
  final int count;

  final bool isToday;

  /// After today: drawn empty, not tappable.
  final bool isFuture;

  /// Covered by a streak freeze: not lit, drawn as an ice-blue outline.
  final bool frozen;

  /// 0 = empty, 1–4 = glow1–glow4 (`BakasPalette.gridLevel`).
  int get level => isFuture ? 0 : levelForCount(count);
}

/// One column of the grid: Sunday at index 0 … Saturday at index 6.
@immutable
class GridWeek {
  const GridWeek({required this.days, required this.newMonth});

  final List<GridDay> days;

  /// The month (1–12) that starts in this week, if any — where the UI puts a
  /// month label. Null when no 1st-of-month falls in this column.
  final int? newMonth;
}

/// Builds [weeks] Sunday-aligned columns ending with the week of [today].
///
/// [counts] maps a day to its number of check-ins; days not in it are empty.
/// [frozen] days (streak freezes) are flagged.
List<GridWeek> buildGrid({
  required LocalDate today,
  Map<LocalDate, int> counts = const {},
  Set<LocalDate> frozen = const {},
  int weeks = GridMetrics.weeks,
}) {
  assert(weeks > 0, 'A grid needs at least one week');
  final firstDay = today.startOfWeek.addDays(-7 * (weeks - 1));

  return List.generate(weeks, (w) {
    final days = List.generate(GridMetrics.daysPerWeek, (d) {
      final date = firstDay.addDays(w * GridMetrics.daysPerWeek + d);
      return GridDay(
        date: date,
        count: counts[date] ?? 0,
        isToday: date == today,
        isFuture: date.isAfter(today),
        frozen: frozen.contains(date),
      );
    });
    final firstOfMonth = days.where((day) => day.date.day == 1).firstOrNull;
    return GridWeek(days: days, newMonth: firstOfMonth?.date.month);
  });
}

/// Check-in counts per day from a list of check-in days (one entry per
/// check-in, so a day with three habits done counts 3).
Map<LocalDate, int> countByDay(Iterable<LocalDate> checkInDays) {
  final counts = <LocalDate, int>{};
  for (final day in checkInDays) {
    counts[day] = (counts[day] ?? 0) + 1;
  }
  return counts;
}
