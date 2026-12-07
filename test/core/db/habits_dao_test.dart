import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  final t0 = DateTime.utc(2026, 12, 6, 8);
  final t1 = DateTime.utc(2026, 12, 6, 9);

  setUp(() => db = openTestDatabase());

  Future<String> create({
    String userId = 'u1',
    String name = 'Run',
    DateTime? now,
    HabitFrequency frequency = HabitFrequency.daily,
    List<int>? customDays,
  }) => db.habitsDao.createHabit(
    userId: userId,
    name: name,
    icon: 'run',
    color: '#E8472A',
    frequency: frequency,
    customDays: customDays,
    now: now ?? t0,
  );

  group('HabitsDao', () {
    test('creates a habit with sync timestamps', () async {
      final id = await create();

      final habit = await db.habitsDao.watchHabit(id).first;
      expect(habit, isNotNull);
      expect(habit!.name, 'Run');
      expect(habit.frequency, HabitFrequency.daily);
      expect(habit.customDays, isNull);
      expect(habit.isActive, isTrue);
      expect(habit.createdAt, t0);
      expect(habit.updatedAt, t0);
      expect(habit.deletedAt, isNull);
    });

    test('stores custom weekdays only for custom habits', () async {
      final custom = await create(
        frequency: HabitFrequency.custom,
        customDays: [1, 3, 5],
      );
      final daily = await create(customDays: [1, 3, 5]);

      expect((await db.habitsDao.watchHabit(custom).first)!.customDays, [
        1,
        3,
        5,
      ]);
      expect((await db.habitsDao.watchHabit(daily).first)!.customDays, isNull);
    });

    test("lists only the user's live habits, oldest first", () async {
      final second = await create(name: 'Read', now: t1);
      final first = await create();
      await create(userId: 'someone-else');
      final deleted = await create(name: 'Gone');
      await db.habitsDao.deleteHabit(deleted);

      final habits = await db.habitsDao.watchHabits('u1').first;
      expect(habits.map((h) => h.id), [first, second]);
    });

    test('update changes fields and bumps updatedAt', () async {
      final id = await create();

      await db.habitsDao.updateHabit(
        id,
        const HabitsCompanion(name: Value('Run 5k')),
        now: t1,
      );

      final habit = (await db.habitsDao.watchHabit(id).first)!;
      expect(habit.name, 'Run 5k');
      expect(habit.createdAt, t0);
      expect(habit.updatedAt, t1);
    });

    test('delete leaves a tombstone instead of removing the row', () async {
      final id = await create();

      await db.habitsDao.deleteHabit(id, now: t1);

      expect(await db.habitsDao.watchHabit(id).first, isNull);
      final row = await (db.select(
        db.habits,
      )..where((h) => h.id.equals(id))).getSingle();
      expect(row.deletedAt, t1);
      expect(row.updatedAt, t1);
    });

    test('watchHabits emits again when a habit changes', () async {
      final sizes = <int>[];
      final subscription = db.habitsDao
          .watchHabits('u1')
          .listen((habits) => sizes.add(habits.length));
      addTearDown(subscription.cancel);

      await pumpEventQueue();
      await create();
      await pumpEventQueue();

      expect(sizes, [0, 1]);
    });

    test('archived habits leave the list but can be included', () async {
      final kept = await create();
      final archived = await create(name: 'Read', now: t1);

      await db.habitsDao.archiveHabit(archived, now: t1);

      expect(
        (await db.habitsDao.watchHabits('u1').first).map((h) => h.id),
        [kept],
      );
      expect(
        (await db.habitsDao.watchHabits('u1', includeArchived: true).first).map(
          (h) => h.id,
        ),
        [kept, archived],
      );

      await db.habitsDao.unarchiveHabit(archived);
      expect(await db.habitsDao.watchHabits('u1').first, hasLength(2));
    });

    test('deleteHabitAndCheckIns tombstones the habit and its days', () async {
      final id = await create();
      final other = await create(name: 'Read');
      for (final habit in [id, other]) {
        await db.checkInsDao.checkIn(
          habitId: habit,
          userId: 'u1',
          date: LocalDate.parse('2026-12-06'),
          now: t0,
        );
      }

      await db.habitsDao.deleteHabitAndCheckIns(id, now: t1);

      expect(await db.habitsDao.watchHabit(id).first, isNull);
      final rows = await db.select(db.checkIns).get();
      expect(
        rows.where((c) => c.deletedAt != null).map((c) => c.habitId),
        [id],
      );
      expect(
        rows.where((c) => c.deletedAt == null).map((c) => c.habitId),
        [other],
      );
    });
  });
}
