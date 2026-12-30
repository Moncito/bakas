import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/combine_latest.dart';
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

/// The first day with a memory — a check-in or an imported photo — or
/// null before any: the Memories calendar goes back no further.
final StreamProvider<LocalDate?> firstMemoryDateProvider =
    StreamProvider.autoDispose<LocalDate?>((ref) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(null);
      final db = ref.watch(appDatabaseProvider);
      return combineLatest2(
        db.checkInsDao.watchFirstCheckInDate(user.userId),
        db.importedPhotosDao.watchFirstDate(user.userId),
        (checkIn, imported) => switch ((checkIn, imported)) {
          (final a?, final b?) => a.iso.compareTo(b.iso) <= 0 ? a : b,
          (final a?, null) => a,
          (null, final b) => b,
        },
      );
    });

/// One month of check-ins and imported photos (keyed by the month's first
/// day, `yyyy-MM-01`), counted for the Memories calendar, live.
final StreamProviderFamily<MonthMemory, String> monthMemoryProvider =
    StreamProvider.autoDispose.family<MonthMemory, String>((ref, iso) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(MonthMemory.from(const []));
      final month = LocalDate.parse(iso);
      final last = addMonths(month, 1).addDays(-1);
      final db = ref.watch(appDatabaseProvider);
      return combineLatest2(
        db.checkInsDao.watchUserCheckIns(user.userId, from: month, to: last),
        db.importedPhotosDao.watchDays(user.userId, from: month, to: last),
        (checkIns, imported) => MonthMemory.from(checkIns, imported: imported),
      );
    });

/// The "On this day" card: the same day in a past year, a month or a week
/// ago, whichever comes first with something left on it; null when none has.
final Provider<AsyncValue<OnThisDay?>> onThisDayProvider =
    Provider.autoDispose<AsyncValue<OnThisDay?>>((ref) {
      final today = ref.watch(todayProvider);
      final firstMemory = ref.watch(firstMemoryDateProvider);
      if (!firstMemory.hasValue) return const AsyncLoading();
      final first = firstMemory.value;
      if (first == null) return const AsyncData(null);
      for (final (gap, date) in OnThisDay.candidates(today, first: first)) {
        switch (ref.watch(dayMemoryProvider(date.iso))) {
          case AsyncData(:final value) when !value.isEmpty:
            return AsyncData(
              OnThisDay(
                gap: gap,
                years: today.year - date.year,
                date: date,
                memory: value,
              ),
            );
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
