import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/habits/data/freeze_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Hand-written: riverpod_generator can't reference types made by another
// generator in the same build (Drift's `HabitRow`, `CheckInRow`).

/// One habit row on Home.
@immutable
class HomeHabit {
  const HomeHabit({
    required this.habit,
    required this.doneToday,
    required this.streak,
  });

  final HabitRow habit;
  final bool doneToday;

  /// Current streak of this habit, in days.
  final int streak;
}

/// Everything the Home screen shows, derived from Drift.
@immutable
class HomeData {
  const HomeData({
    required this.username,
    required this.weeks,
    required this.streak,
    required this.daysLit,
    required this.habits,
  });

  final String username;

  /// The contribution grid (all habits).
  final List<GridWeek> weeks;

  /// Days in a row with at least one check-in (any habit).
  final int streak;

  /// Distinct days with at least one check-in, within the grid.
  final int daysLit;

  final List<HomeHabit> habits;

  int get doneToday => habits.where((h) => h.doneToday).length;

  /// True before the very first check-in (EmptyHome's waiting grid).
  bool get isFresh => daysLit == 0;
}

/// The signed-in user's habits, live.
final StreamProvider<List<HabitRow>> homeHabitsProvider =
    StreamProvider.autoDispose<List<HabitRow>>((ref) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(const []);
      return ref.watch(appDatabaseProvider).habitsDao.watchHabits(user.userId);
    });

/// The signed-in user's check-ins over the grid's date range, live.
final StreamProvider<List<CheckInRow>> homeCheckInsProvider =
    StreamProvider.autoDispose<List<CheckInRow>>((
      ref,
    ) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(const []);
      final today = ref.watch(todayProvider);
      final from = today.startOfWeek.addDays(-7 * (GridMetrics.weeks - 1));
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchUserCheckIns(user.userId, from: from, to: today);
    });

/// Home's view of the data. Loading until both streams have emitted.
final Provider<AsyncValue<HomeData>> homeDataProvider =
    Provider.autoDispose<AsyncValue<HomeData>>((ref) {
      final user = ref.watch(signedInUserProvider);
      final habits = ref.watch(homeHabitsProvider);
      final checkIns = ref.watch(homeCheckInsProvider);
      final today = ref.watch(todayProvider);

      if (user == null) return const AsyncLoading();
      if (habits case AsyncError(:final error, :final stackTrace)) {
        return AsyncError(error, stackTrace);
      }
      if (checkIns case AsyncError(:final error, :final stackTrace)) {
        return AsyncError(error, stackTrace);
      }
      final (habitRows, checkInRows) = (habits.value, checkIns.value);
      if (habitRows == null || checkInRows == null) return const AsyncLoading();
      // Streak freezes keep streaks going (not lit); empty until loaded.
      final frozen = ref.watch(frozenDaysProvider).value ?? const {};
      final allFrozen = allFrozenDays(frozen);

      final days = [
        for (final c in checkInRows) LocalDate.parse(c.checkedDate),
      ];
      final daysByHabit = <String, List<LocalDate>>{};
      for (final c in checkInRows) {
        (daysByHabit[c.habitId] ??= []).add(LocalDate.parse(c.checkedDate));
      }

      return AsyncData(
        HomeData(
          username: user.username,
          weeks: buildGrid(
            today: today,
            counts: countByDay(days),
            frozen: allFrozen.toSet(),
          ),
          streak: currentStreak([...days, ...allFrozen], today: today),
          daysLit: totalDays(days, today: today),
          habits: [
            for (final habit in habitRows)
              HomeHabit(
                habit: habit,
                doneToday: daysByHabit[habit.id]?.contains(today) ?? false,
                streak: currentStreak(
                  [...?daysByHabit[habit.id], ...?frozen[habit.id]],
                  today: today,
                  isDue: dueFor(habit),
                ),
              ),
          ],
        ),
      );
    });
