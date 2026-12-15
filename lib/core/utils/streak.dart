import 'package:bakas/core/utils/local_date.dart';

/// Streak math, ported from Groove `lib/streak.ts` (and the duplicate in
/// `lib/grid.ts` / the `calculate-streaks` edge function).
///
/// Input is any collection of check-in days; order and duplicates don't
/// matter. Days after `today` are ignored (a clock running ahead on another
/// device must not wipe a streak — Groove returned 0 in that case).
///
/// Schedules (decided Dec 2026): pass `isDue` for a "some days" habit, and
/// a day it isn't due neither breaks the streak nor counts toward it — a
/// Mon/Wed/Fri habit's Tuesday is just skipped. Streak freezes count as
/// days kept, so callers pass frozen days along with the checked ones.

/// Whether a habit is due on a day.
typedef IsDue = bool Function(LocalDate day);

/// The [IsDue] for a habit's weekdays (0 = Sunday), or every day for null.
IsDue dueOn(List<int>? weekdays) =>
    weekdays == null ? _everyDay : (day) => weekdays.contains(day.weekday);

bool _everyDay(LocalDate day) => true;

/// Consecutive checked-in days ending today — or yesterday, so a streak
/// isn't "broken" before the user has had a chance to check in today.
int currentStreak(
  Iterable<LocalDate> days, {
  required LocalDate today,
  IsDue isDue = _everyDay,
}) {
  final checked = _pastAndToday(days, today);
  if (checked.isEmpty) return 0;
  final earliest = checked.reduce((a, b) => a.isAfter(b) ? b : a);
  var streak = checked.contains(today) ? 1 : 0;
  var cursor = today.addDays(-1);
  while (!earliest.isAfter(cursor)) {
    if (checked.contains(cursor)) {
      streak++;
    } else if (isDue(cursor)) {
      break;
    }
    cursor = cursor.addDays(-1);
  }
  return streak;
}

/// The longest run of consecutive checked-in days ever.
int bestStreak(
  Iterable<LocalDate> days, {
  required LocalDate today,
  IsDue isDue = _everyDay,
}) {
  final checked = _pastAndToday(days, today);
  if (checked.isEmpty) return 0;
  final sorted = checked.toList()..sort(_compare);
  var best = 0;
  var run = 0;
  for (
    var day = sorted.first;
    !day.isAfter(sorted.last);
    day = day.addDays(1)
  ) {
    if (checked.contains(day)) {
      run++;
      if (run > best) best = run;
    } else if (isDue(day)) {
      run = 0;
    }
  }
  return best;
}

/// How many distinct days were checked in.
int totalDays(Iterable<LocalDate> days, {required LocalDate today}) =>
    _pastAndToday(days, today).length;

/// All three numbers at once (HabitDetail: current · best · total).
///
/// [frozen] days keep the streaks going but aren't in the total.
({int current, int best, int total}) streakStats(
  Iterable<LocalDate> days, {
  required LocalDate today,
  Iterable<LocalDate> frozen = const [],
  IsDue isDue = _everyDay,
}) {
  final checked = _pastAndToday(days, today);
  final kept = {...checked, ..._pastAndToday(frozen, today)};
  return (
    current: currentStreak(kept, today: today, isDue: isDue),
    best: bestStreak(kept, today: today, isDue: isDue),
    total: checked.length,
  );
}

Set<LocalDate> _pastAndToday(Iterable<LocalDate> days, LocalDate today) => {
  for (final day in days)
    if (!day.isAfter(today)) day,
};

int _compare(LocalDate a, LocalDate b) => a.iso.compareTo(b.iso);
