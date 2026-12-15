import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';

/// Streak freezes a month, across all habits (decided Dec 2026; the
/// prototype's "1 left this month"). Unused ones don't carry over.
const int freezesPerMonth = 1;

/// The shortest streak worth rescuing: losing a 1- or 2-day run doesn't
/// get its own screen.
const int minStreakToRescue = 3;

/// Freezes left for the month of [day], given every day the user has
/// frozen (any habit).
int freezesLeft(Iterable<LocalDate> frozenDays, {required LocalDate day}) {
  final used = frozenDays
      .where((d) => d.year == day.year && d.month == day.month)
      .length;
  return (freezesPerMonth - used).clamp(0, freezesPerMonth);
}

/// The streak a habit lost by missing yesterday, or null when there's
/// nothing to rescue: yesterday wasn't due, was kept (checked in or
/// frozen), or the run before it was shorter than [minStreakToRescue] —
/// which includes missing two or more due days in a row.
///
/// [kept] are the habit's checked-in and frozen days.
int? streakLostYesterday(
  Iterable<LocalDate> kept, {
  required LocalDate today,
  required IsDue isDue,
}) {
  final yesterday = today.addDays(-1);
  final keptSet = kept.toSet();
  if (!isDue(yesterday) || keptSet.contains(yesterday)) return null;
  // Yesterday unchecked, so this counts the run ending before it, and stops
  // at the first missed due day.
  final run = currentStreak(keptSet, today: yesterday, isDue: isDue);
  return run >= minStreakToRescue ? run : null;
}
