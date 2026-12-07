import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;

// Hand-written: riverpod_generator can't reference Drift's generated types.

/// One habit, live (null if it doesn't exist or was deleted).
final StreamProviderFamily<HabitRow?, String> habitProvider = StreamProvider
    .autoDispose
    .family<HabitRow?, String>(
      (ref, id) => ref.watch(appDatabaseProvider).habitsDao.watchHabit(id),
    );

/// How far back a habit's history is read (streaks, totals): ten years.
const int habitHistoryDays = 3650;

/// All of one habit's live check-ins up to today, oldest first.
final StreamProviderFamily<List<CheckInRow>, String> habitCheckInsProvider =
    StreamProvider.autoDispose.family<List<CheckInRow>, String>((ref, id) {
      final today = ref.watch(todayProvider);
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchCheckIns(
            id,
            from: today.addDays(-habitHistoryDays),
            to: today,
          );
    });

/// Share (0–1) of this month's due days so far that were checked in
/// (HabitDetail: "87% this month").
///
/// Due days are every day for a daily habit, or the habit's weekdays
/// ([customDays], 0 = Sunday) for a "some days" habit. 0 when none are due
/// yet.
double thisMonthRate(
  Iterable<LocalDate> checkedDays, {
  required LocalDate today,
  List<int>? customDays,
}) {
  bool isDue(LocalDate day) =>
      customDays == null || customDays.contains(day.weekday);
  final due = [
    for (var d = 1; d <= today.day; d++)
      if (isDue(LocalDate.ymd(today.year, today.month, d)))
        LocalDate.ymd(today.year, today.month, d),
  ];
  if (due.isEmpty) return 0;
  final checked = checkedDays.toSet();
  return due.where(checked.contains).length / due.length;
}
