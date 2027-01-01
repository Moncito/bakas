import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/utils/ids.dart';
import 'package:drift/drift.dart';

part 'habits_dao.g.dart';

/// Reads and writes habits. Deletes are soft (tombstones) so they can sync.
@DriftAccessor(tables: [Habits])
class HabitsDao extends DatabaseAccessor<AppDatabase> with _$HabitsDaoMixin {
  HabitsDao(super.attachedDatabase);

  /// The user's habits that are not deleted, oldest first. Archived habits
  /// are left out unless [includeArchived] is true.
  Stream<List<HabitRow>> watchHabits(
    String userId, {
    bool includeArchived = false,
  }) {
    final query = select(habits)
      ..where(
        (h) =>
            h.userId.equals(userId) &
            h.deletedAt.isNull() &
            (includeArchived ? const Constant(true) : h.isActive.equals(true)),
      )
      ..orderBy([(h) => OrderingTerm.asc(h.createdAt)]);
    return query.watch();
  }

  /// One habit, or null if it doesn't exist or was deleted.
  Stream<HabitRow?> watchHabit(String id) {
    final query = select(habits)
      ..where((h) => h.id.equals(id) & h.deletedAt.isNull());
    return query.watchSingleOrNull();
  }

  /// Creates a habit and returns its new id.
  Future<String> createHabit({
    required String userId,
    required String name,
    required String icon,
    required String color,
    HabitFrequency frequency = HabitFrequency.daily,
    List<int>? customDays,
    DateTime? now,
  }) async {
    final id = newId();
    final timestamp = (now ?? DateTime.now()).toUtc();
    await into(habits).insert(
      HabitsCompanion.insert(
        id: id,
        userId: userId,
        name: name,
        icon: icon,
        color: color,
        frequency: frequency,
        customDays: Value(
          frequency == HabitFrequency.custom ? customDays : null,
        ),
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    return id;
  }

  /// Applies [changes] to a habit and bumps `updatedAt`.
  Future<void> updateHabit(
    String id,
    HabitsCompanion changes, {
    DateTime? now,
  }) async {
    await (update(habits)..where((h) => h.id.equals(id))).write(
      changes.copyWith(updatedAt: Value((now ?? DateTime.now()).toUtc())),
    );
  }

  /// Archives a habit: it leaves Today and stops counting as a habit, but
  /// its check-ins (and squares on the grid) stay (prototype EditHabit).
  Future<void> archiveHabit(String id, {DateTime? now}) => updateHabit(
    id,
    const HabitsCompanion(isActive: Value(false)),
    now: now,
  );

  /// Brings an archived habit back.
  Future<void> unarchiveHabit(String id, {DateTime? now}) => updateHabit(
    id,
    const HabitsCompanion(isActive: Value(true)),
    now: now,
  );

  /// Deletes a habit **and its check-ins** (prototype EditHabit: "Delete
  /// habit and its check-ins"), as tombstones so the deletion can sync, and
  /// takes back the photos shared for it.
  Future<void> deleteHabitAndCheckIns(String id, {DateTime? now}) {
    final timestamp = (now ?? DateTime.now()).toUtc();
    return transaction(() async {
      await (update(
        attachedDatabase.checkIns,
      )..where((c) => c.habitId.equals(id) & c.deletedAt.isNull())).write(
        CheckInsCompanion(
          deletedAt: Value(timestamp),
          updatedAt: Value(timestamp),
        ),
      );
      await deleteHabit(id, now: timestamp);
      final habit = await (select(
        habits,
      )..where((h) => h.id.equals(id))).getSingleOrNull();
      if (habit == null) return;
      await attachedDatabase.sharedPhotosDao.stopSharing(
        userId: habit.userId,
        habitId: id,
        now: timestamp,
      );
    });
  }

  /// Marks a habit deleted. Its check-ins stay for history and sync.
  Future<void> deleteHabit(String id, {DateTime? now}) async {
    final timestamp = (now ?? DateTime.now()).toUtc();
    await (update(habits)..where((h) => h.id.equals(id))).write(
      HabitsCompanion(
        deletedAt: Value(timestamp),
        updatedAt: Value(timestamp),
      ),
    );
  }
}
