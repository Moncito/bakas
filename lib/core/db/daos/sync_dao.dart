import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/settings.dart';
import 'package:drift/drift.dart';

part 'sync_dao.g.dart';

/// The device side of sync (PROJECT_PLAN.md §5.2).
///
/// A row is pending while its `syncedUpdatedAt` differs from `updatedAt`,
/// so every local write queues itself just by bumping `updatedAt`. Pulled
/// rows are applied last-write-wins and never touch private columns (note,
/// photo, mood).
@DriftAccessor(tables: [Habits, CheckIns, Settings])
class SyncDao extends DatabaseAccessor<AppDatabase> with _$SyncDaoMixin {
  SyncDao(super.attachedDatabase);

  /// `syncedUpdatedAt IS NOT updatedAt` — also true when never synced.
  Expression<bool> _pending(
    GeneratedColumn<DateTime> syncedUpdatedAt,
    GeneratedColumn<DateTime> updatedAt,
  ) => syncedUpdatedAt.isNotExp(updatedAt);

  /// The user's habits not yet pushed in their current version.
  Future<List<HabitRow>> pendingHabits(String userId) =>
      (select(
            habits,
          )..where(
            (h) =>
                h.userId.equals(userId) &
                _pending(h.syncedUpdatedAt, h.updatedAt),
          ))
          .get();

  /// The user's check-ins not yet pushed in their current version.
  Future<List<CheckInRow>> pendingCheckIns(String userId) =>
      (select(
            checkIns,
          )..where(
            (c) =>
                c.userId.equals(userId) &
                _pending(c.syncedUpdatedAt, c.updatedAt),
          ))
          .get();

  /// How many of the user's check-ins wait to be pushed — "2 bakas waiting
  /// to sync" (prototype Offline); follows every change.
  Stream<int> watchPendingCheckInCount(String userId) {
    final count = checkIns.id.count();
    final query = selectOnly(checkIns)
      ..addColumns([count])
      ..where(
        checkIns.userId.equals(userId) &
            _pending(checkIns.syncedUpdatedAt, checkIns.updatedAt),
      );
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  /// Whether anything of the user's waits to be pushed.
  Future<bool> hasPending(String userId) async =>
      (await (select(habits)
                ..where(
                  (h) =>
                      h.userId.equals(userId) &
                      _pending(h.syncedUpdatedAt, h.updatedAt),
                )
                ..limit(1))
              .get())
          .isNotEmpty ||
      (await (select(checkIns)
                ..where(
                  (c) =>
                      c.userId.equals(userId) &
                      _pending(c.syncedUpdatedAt, c.updatedAt),
                )
                ..limit(1))
              .get())
          .isNotEmpty;

  /// Marks habits pushed at the given versions. A row changed since then
  /// (another `updatedAt`) stays pending.
  Future<void> markHabitsSynced(Iterable<(String, DateTime)> pushed) =>
      batch((b) {
        for (final (id, updatedAt) in pushed) {
          b.update(
            habits,
            HabitsCompanion(syncedUpdatedAt: Value(updatedAt)),
            where: (h) => h.id.equals(id) & h.updatedAt.equals(updatedAt),
          );
        }
      });

  /// Marks check-ins pushed at the given versions (see [markHabitsSynced]).
  Future<void> markCheckInsSynced(Iterable<(String, DateTime)> pushed) =>
      batch((b) {
        for (final (id, updatedAt) in pushed) {
          b.update(
            checkIns,
            CheckInsCompanion(syncedUpdatedAt: Value(updatedAt)),
            where: (c) => c.id.equals(id) & c.updatedAt.equals(updatedAt),
          );
        }
      });

  /// Applies habits from the server, last write wins on `updatedAt`.
  Future<void> applyRemoteHabits(List<HabitsCompanion> remote) => transaction(
    () async {
      for (final r in remote) {
        final id = r.id.value;
        final updatedAt = r.updatedAt.value;
        final local = await (select(
          habits,
        )..where((h) => h.id.equals(id))).getSingleOrNull();
        if (local == null) {
          await into(habits).insert(
            r.copyWith(syncedUpdatedAt: Value(updatedAt)),
          );
        } else if (updatedAt.isAfter(local.updatedAt)) {
          await (update(habits)..where((h) => h.id.equals(id))).write(
            r.copyWith(syncedUpdatedAt: Value(updatedAt)),
          );
        } else if (updatedAt.isAtSameMomentAs(local.updatedAt) &&
            !_same(local.syncedUpdatedAt, updatedAt)) {
          await (update(habits)..where((h) => h.id.equals(id))).write(
            HabitsCompanion(syncedUpdatedAt: Value(updatedAt)),
          );
        }
        // Local is newer (or already synced): keep it; push sends it.
      }
    },
  );

  /// Applies check-ins from the server, last write wins on `updatedAt`.
  ///
  /// A day checked in on two devices has one server row: if this device
  /// has that day under another id, the local row takes the server's id
  /// and keeps its private note, photo and mood. Check-ins of habits this
  /// device doesn't have are skipped (habits are pulled first).
  Future<void> applyRemoteCheckIns(List<CheckInsCompanion> remote) =>
      transaction(() async {
        for (final r in remote) {
          final id = r.id.value;
          final updatedAt = r.updatedAt.value;
          final habitKnown =
              await (select(habits)..where((h) => h.id.equals(r.habitId.value)))
                  .getSingleOrNull() !=
              null;
          if (!habitKnown) continue;

          var local = await (select(
            checkIns,
          )..where((c) => c.id.equals(id))).getSingleOrNull();
          if (local == null) {
            final sameDay =
                await (select(checkIns)..where(
                      (c) =>
                          c.habitId.equals(r.habitId.value) &
                          c.checkedDate.equals(r.checkedDate.value),
                    ))
                    .getSingleOrNull();
            if (sameDay != null) {
              await (update(checkIns)..where(
                    (c) => c.id.equals(sameDay.id),
                  ))
                  .write(CheckInsCompanion(id: Value(id)));
              local = sameDay.copyWith(id: id);
            }
          }

          // Only what syncs; private columns stay as they are.
          final public = CheckInsCompanion(
            frozen: r.frozen,
            deletedAt: r.deletedAt,
            updatedAt: r.updatedAt,
            syncedUpdatedAt: Value(updatedAt),
          );
          if (local == null) {
            await into(checkIns).insert(
              r.copyWith(syncedUpdatedAt: Value(updatedAt)),
            );
          } else if (updatedAt.isAfter(local.updatedAt)) {
            await (update(
              checkIns,
            )..where((c) => c.id.equals(id))).write(public);
          } else if (updatedAt.isAtSameMomentAs(local.updatedAt) &&
              !_same(local.syncedUpdatedAt, updatedAt)) {
            await (update(checkIns)..where((c) => c.id.equals(id))).write(
              CheckInsCompanion(syncedUpdatedAt: Value(updatedAt)),
            );
          }
        }
      });

  /// The check-in for [habitId] on [date] (`yyyy-MM-dd`), tombstoned or
  /// not, or null if there is none.
  Future<CheckInRow?> checkInOn(String habitId, String date) =>
      (select(checkIns)..where(
            (c) => c.habitId.equals(habitId) & c.checkedDate.equals(date),
          ))
          .getSingleOrNull();

  /// Whether [checkIn]'s current version is on the server.
  bool isPushed(CheckInRow checkIn) =>
      checkIn.syncedUpdatedAt == checkIn.updatedAt;

  /// The pull cursor stored under [key] (server time), or null.
  Future<DateTime?> cursor(String key) async {
    final row = await (select(
      settings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row == null ? null : DateTime.tryParse(row.value)?.toUtc();
  }

  /// Stores the pull cursor under [key].
  Future<void> setCursor(String key, DateTime value) =>
      into(settings).insertOnConflictUpdate(
        SettingsCompanion.insert(
          key: key,
          value: value.toUtc().toIso8601String(),
        ),
      );
}

bool _same(DateTime? a, DateTime b) => a != null && a.isAtSameMomentAs(b);
