import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/habits/data/freeze_providers.dart';
import 'package:bakas/features/profile/domain/year_stats.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Hand-written: riverpod_generator can't reference Drift's generated types.

/// The signed-in user's profile on this phone, or null before the first
/// sync or edit (then the screens fall back to the @username).
final StreamProvider<ProfileRow?> myProfileProvider =
    StreamProvider.autoDispose<ProfileRow?>((ref) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(null);
      return ref
          .watch(appDatabaseProvider)
          .profilesDao
          .watchProfile(user.userId);
    });

/// Weeks of the year grid in the You tab's header (prototype Profile: 30).
const int profileGridWeeks = 30;

/// Everything the You tab shows about the user's year.
typedef ProfileYear = ({
  List<GridWeek> weeks,
  YearStats stats,
  int currentStreak,
});

/// The signed-in user's year: the header grid, this year's stats and the
/// current streak (any habit), live.
final StreamProvider<ProfileYear> profileYearProvider =
    StreamProvider.autoDispose<ProfileYear>((ref) {
      final user = ref.watch(signedInUserProvider);
      final today = ref.watch(todayProvider);
      final gridStart = today.startOfWeek.addDays(-7 * (profileGridWeeks - 1));
      final yearStart = LocalDate.ymd(today.year, 1, 1);
      final from = gridStart.iso.compareTo(yearStart.iso) < 0
          ? gridStart
          : yearStart;
      final frozen = allFrozenDays(
        ref.watch(frozenDaysProvider).value ?? const {},
      );
      if (user == null) {
        return Stream.value((
          weeks: buildGrid(today: today, weeks: profileGridWeeks),
          stats: YearStats.of(const [], today: today),
          currentStreak: 0,
        ));
      }
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchUserCheckIns(user.userId, from: from, to: today)
          .map((checkIns) {
            final days = [
              for (final c in checkIns) LocalDate.parse(c.checkedDate),
            ];

            return (
              weeks: buildGrid(
                today: today,
                counts: countByDay(days),
                frozen: frozen.toSet(),
                weeks: profileGridWeeks,
              ),
              stats: YearStats.of(days, today: today),
              currentStreak: currentStreak(
                [...days, ...frozen],
                today: today,
              ),
            );
          });
    });
