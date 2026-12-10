import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/memories/domain/month_memory.dart';
import 'package:bakas/features/memories/presentation/day_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;

// Hand-written: riverpod_generator can't reference Drift's generated types.

/// The day of the signed-in user's first check-in, or null before any.
final StreamProvider<LocalDate?> firstCheckInDateProvider =
    StreamProvider.autoDispose<LocalDate?>((ref) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(null);
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchFirstCheckInDate(user.userId);
    });

/// One month of check-ins (keyed by the month's first day, `yyyy-MM-01`),
/// counted for the Memories calendar, live.
final StreamProviderFamily<MonthMemory, String> monthMemoryProvider =
    StreamProvider.autoDispose.family<MonthMemory, String>((ref, iso) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(MonthMemory.from(const []));
      final month = LocalDate.parse(iso);
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchUserCheckIns(
            user.userId,
            from: month,
            to: addMonths(month, 1).addDays(-1),
          )
          .map(MonthMemory.from);
    });

/// The "On this day" card: a year, a month or a week ago, whichever comes
/// first with something left on it; null when none has.
final Provider<AsyncValue<OnThisDay?>> onThisDayProvider =
    Provider.autoDispose<AsyncValue<OnThisDay?>>((ref) {
      final today = ref.watch(todayProvider);
      for (final (gap, date) in OnThisDay.candidates(today)) {
        switch (ref.watch(dayMemoryProvider(date.iso))) {
          case AsyncData(:final value) when !value.isEmpty:
            return AsyncData(OnThisDay(gap: gap, date: date, memory: value));
          case AsyncData():
            continue;
          case AsyncError(:final error, :final stackTrace):
            return AsyncError(error, stackTrace);
          default:
            return const AsyncLoading();
        }
      }
      return const AsyncData(null);
    });

/// The signed-in user's check-ins between two days, inclusive (keyed
/// `yyyy-MM-dd|yyyy-MM-dd`), live — the time-dial's mini grid.
final StreamProviderFamily<List<CheckInRow>, String> checkInsBetweenProvider =
    StreamProvider.autoDispose.family<List<CheckInRow>, String>((ref, range) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(const []);
      final [from, to] = range.split('|');
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchUserCheckIns(
            user.userId,
            from: LocalDate.parse(from),
            to: LocalDate.parse(to),
          );
    });
