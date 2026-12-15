import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/db/tables/day_entries.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/db/tables/settings.dart';
import 'package:drift/drift.dart';

part 'account_dao.g.dart';

/// Whole-account operations on this phone's data.
@DriftAccessor(tables: [Habits, CheckIns, Settings, DayEntries, Profiles])
class AccountDao extends DatabaseAccessor<AppDatabase> with _$AccountDaoMixin {
  AccountDao(super.attachedDatabase);

  /// Everything [userId] has on this phone, for their data export: habits
  /// (oldest first), check-ins and "How was today?" entries (by day),
  /// without deleted ones.
  Future<
    ({
      List<HabitRow> habits,
      List<CheckInRow> checkIns,
      List<DayEntryRow> days,
    })
  >
  exportUser(String userId) => transaction(() async {
    final habitRows =
        await (select(habits)
              ..where((h) => h.userId.equals(userId) & h.deletedAt.isNull())
              ..orderBy([(h) => OrderingTerm.asc(h.createdAt)]))
            .get();
    final checkInRows =
        await (select(checkIns)
              ..where((c) => c.userId.equals(userId) & c.deletedAt.isNull())
              ..orderBy([
                (c) => OrderingTerm.asc(c.checkedDate),
                (c) => OrderingTerm.asc(c.createdAt),
              ]))
            .get();
    final dayRows =
        await (select(dayEntries)
              ..where((d) => d.userId.equals(userId))
              ..orderBy([(d) => OrderingTerm.asc(d.date)]))
            .get();
    return (habits: habitRows, checkIns: checkInRows, days: dayRows);
  });

  /// Erases everything stored for [userId] — habits, check-ins (with their
  /// private notes and moods), "How was today?" entries and per-user
  /// settings (sync bookkeeping, the night prompt) — and returns the
  /// relative paths of the user's photos so the caller can delete the
  /// files.
  ///
  /// A hard delete, unlike the tombstones used everywhere else: the account
  /// is gone, so there is nothing left to sync. Device-wide settings (the
  /// app language) stay.
  Future<List<String>> eraseUser(String userId) => transaction(() async {
    final photoQuery = selectOnly(checkIns)
      ..addColumns([checkIns.photoPath])
      ..where(checkIns.userId.equals(userId) & checkIns.photoPath.isNotNull());
    final photos = await photoQuery
        .map((row) => row.read(checkIns.photoPath)!)
        .get();
    await (delete(checkIns)..where((c) => c.userId.equals(userId))).go();
    await (delete(habits)..where((h) => h.userId.equals(userId))).go();
    await (delete(dayEntries)..where((d) => d.userId.equals(userId))).go();
    await (delete(profiles)..where((p) => p.userId.equals(userId))).go();
    // Per-user settings end in `.<userId>` (`sync.cursor.<table>.<userId>`,
    // `night.asked.<userId>`).
    await (delete(settings)..where((s) => s.key.like('%.$userId'))).go();
    return photos;
  });
}
