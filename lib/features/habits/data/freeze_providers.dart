import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/habits/domain/streak_freeze.dart';
import 'package:bakas/features/habits/presentation/home_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Hand-written: riverpod_generator can't reference Drift's generated types.

/// How far back freezes are read: as far as habits' history (ten years).
const int _freezeHistoryDays = 3650;

/// The signed-in user's streak freezes, by habit: days that keep a streak
/// going without being lit.
final StreamProvider<Map<String, List<LocalDate>>> frozenDaysProvider =
    StreamProvider.autoDispose<Map<String, List<LocalDate>>>((ref) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(const {});
      final today = ref.watch(todayProvider);
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchFrozen(
            user.userId,
            from: today.addDays(-_freezeHistoryDays),
            to: today,
          )
          .map((rows) {
            final byHabit = <String, List<LocalDate>>{};
            for (final row in rows) {
              (byHabit[row.habitId] ??= []).add(
                LocalDate.parse(row.checkedDate),
              );
            }
            return byHabit;
          });
    });

/// Every day the user has frozen, any habit.
List<LocalDate> allFrozenDays(Map<String, List<LocalDate>> byHabit) => [
  for (final days in byHabit.values) ...days,
];

/// When a habit is due: its weekdays for a "some days" habit.
IsDue dueFor(HabitRow habit) => dueOn(
  habit.frequency == HabitFrequency.custom ? habit.customDays : null,
);

/// Settings key: the last missed day a StreakBroken screen was shown for
/// (once a day, for the habit with the longest lost streak). Ends in
/// `.<userId>`, so deleting the account erases it.
String streakAskedKey(String userId) => 'streak.asked.$userId';

/// The habit whose streak of [minStreakToRescue]+ days broke yesterday and
/// hasn't been offered a rescue yet — the longest one if several — or
/// null. Opened by the app shell (not at night, when "How was today?" is
/// the one to show).
final StreamProvider<String?> streakToRescueProvider =
    StreamProvider.autoDispose<String?>((ref) async* {
      final user = ref.watch(signedInUserProvider);
      if (user == null || ref.watch(ambientNightProvider)) {
        yield null;
        return;
      }
      final habits = ref.watch(homeHabitsProvider).value;
      final checkIns = ref.watch(homeCheckInsProvider).value;
      final frozen = ref.watch(frozenDaysProvider).value;
      if (habits == null || checkIns == null || frozen == null) {
        yield null;
        return;
      }
      final today = ref.watch(todayProvider);
      final yesterday = today.addDays(-1);

      String? best;
      var bestRun = 0;
      for (final habit in habits) {
        final kept = [
          for (final c in checkIns)
            if (c.habitId == habit.id) LocalDate.parse(c.checkedDate),
          ...?frozen[habit.id],
        ];
        final run = streakLostYesterday(
          kept,
          today: today,
          isDue: dueFor(habit),
        );
        if (run != null && run > bestRun) {
          best = habit.id;
          bestRun = run;
        }
      }
      if (best == null) {
        yield null;
        return;
      }
      yield* ref
          .watch(appDatabaseProvider)
          .settingsDao
          .watchValue(streakAskedKey(user.userId))
          .map((asked) => asked == yesterday.iso ? null : best);
    });

/// Remembers that today's rescue was offered (whatever the choice).
Future<void> markStreakAsked(WidgetRef ref) async {
  final user = ref.read(signedInUserProvider);
  if (user == null) return;
  final yesterday = ref.read(todayProvider).addDays(-1);
  await ref
      .read(appDatabaseProvider)
      .settingsDao
      .setValue(streakAskedKey(user.userId), yesterday.iso);
}
