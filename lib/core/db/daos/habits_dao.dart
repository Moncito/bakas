import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/utils/ids.dart';
import 'package:drift/drift.dart';

part 'habits_dao.g.dart';

/// Reads and writes habits. Deletes are soft (tombstones) so they can sync.
@DriftAccessor(tables: [Habits])
class HabitsDao extends DatabaseAccessor<AppDatabase> with _$HabitsDaoMixin {
  HabitsDao(super.attachedDatabase);

  /// The user's habits that are not deleted, oldest first.
  Stream<List<HabitRow>> watchHabits(String userId) {
    final query = select(habits)
      ..where((h) => h.userId.equals(userId) & h.deletedAt.isNull())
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
