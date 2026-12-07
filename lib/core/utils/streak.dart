import 'package:bakas/core/utils/local_date.dart';

/// Streak math, ported from Groove `lib/streak.ts` (and the duplicate in
/// `lib/grid.ts` / the `calculate-streaks` edge function).
///
/// Input is any collection of check-in days; order and duplicates don't
/// matter. Days after [today] are ignored (a clock running ahead on another
/// device must not wipe a streak — Groove returned 0 in that case).

/// Consecutive checked-in days ending today — or yesterday, so a streak
/// isn't "broken" before the user has had a chance to check in today.
int currentStreak(Iterable<LocalDate> days, {required LocalDate today}) {
  final checked = _pastAndToday(days, today);
  var cursor = checked.contains(today) ? today : today.addDays(-1);
  var streak = 0;
  while (checked.contains(cursor)) {
    streak++;
    cursor = cursor.addDays(-1);
  }
  return streak;
}

/// The longest run of consecutive checked-in days ever.
int bestStreak(Iterable<LocalDate> days, {required LocalDate today}) {
  final sorted = _pastAndToday(days, today).toList()..sort(_compare);
  if (sorted.isEmpty) return 0;
  var best = 1;
  var run = 1;
  for (var i = 1; i < sorted.length; i++) {
    run = sorted[i - 1].daysUntil(sorted[i]) == 1 ? run + 1 : 1;
    if (run > best) best = run;
  }
  return best;
}

/// How many distinct days were checked in.
int totalDays(Iterable<LocalDate> days, {required LocalDate today}) =>
    _pastAndToday(days, today).length;

/// All three numbers at once (HabitDetail: current · best · total).
({int current, int best, int total}) streakStats(
  Iterable<LocalDate> days, {
  required LocalDate today,
}) {
  final checked = _pastAndToday(days, today);
  return (
    current: currentStreak(checked, today: today),
    best: bestStreak(checked, today: today),
    total: checked.length,
  );
}

Set<LocalDate> _pastAndToday(Iterable<LocalDate> days, LocalDate today) => {
  for (final day in days)
    if (!day.isAfter(today)) day,
};

int _compare(LocalDate a, LocalDate b) => a.iso.compareTo(b.iso);
