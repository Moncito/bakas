import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/settings.dart';
import 'package:drift/drift.dart';

part 'account_dao.g.dart';

/// Whole-account operations on this phone's data.
@DriftAccessor(tables: [Habits, CheckIns, Settings])
class AccountDao extends DatabaseAccessor<AppDatabase> with _$AccountDaoMixin {
  AccountDao(super.attachedDatabase);

  /// Everything [userId] has on this phone, for their data export: habits
  /// (oldest first) and check-ins (by day), without deleted ones.
  Future<({List<HabitRow> habits, List<CheckInRow> checkIns})> exportUser(
    String userId,
  ) => transaction(() async {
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
    return (habits: habitRows, checkIns: checkInRows);
  });

  /// Erases everything stored for [userId] — habits, check-ins (with their
  /// private notes and moods) and sync bookkeeping — and returns the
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
    // Sync cursors are stored as `sync.cursor.<table>.<userId>`.
    await (delete(settings)..where((s) => s.key.like('%.$userId'))).go();
    return photos;
  });
}
