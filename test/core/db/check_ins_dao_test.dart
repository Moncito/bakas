import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  late String habitId;
  final day1 = LocalDate.parse('2026-12-05');
  final day2 = LocalDate.parse('2026-12-06');
  final t0 = DateTime.utc(2026, 12, 6, 8);
  final t1 = DateTime.utc(2026, 12, 6, 9);
  final t2 = DateTime.utc(2026, 12, 6, 10);

  setUp(() async {
    db = openTestDatabase();
    habitId = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Run',
      icon: 'run',
      color: '#E8472A',
      now: t0,
    );
  });

  Future<String> checkIn(LocalDate date, {String? note, DateTime? now}) =>
      db.checkInsDao.checkIn(
        habitId: habitId,
        userId: 'u1',
        date: date,
        note: note,
        now: now ?? t0,
      );

  Future<List<CheckInRow>> allRows() => db.select(db.checkIns).get();

  group('CheckInsDao', () {
    test('checks in a day with a private note', () async {
      await checkIn(day2, note: 'Ran by the bay');

      final rows = await db.checkInsDao
          .watchCheckIns(habitId, from: day1, to: day2)
          .first;
      expect(rows, hasLength(1));
      expect(rows.single.checkedDate, '2026-12-06');
      expect(rows.single.note, 'Ran by the bay');
    });

    test(
      'checking in twice on one day updates instead of duplicating',
      () async {
        final first = await checkIn(day2, note: 'first');
        final second = await checkIn(day2, note: 'second', now: t1);

        expect(second, first);
        final rows = await allRows();
        expect(rows, hasLength(1));
        expect(rows.single.note, 'second');
        expect(rows.single.updatedAt, t1);
      },
    );

    test('undo hides the check-in, and a new check-in revives it', () async {
      final id = await checkIn(day2);

      await db.checkInsDao.undoCheckIn(habitId: habitId, date: day2, now: t1);
      expect(
        await db.checkInsDao.watchCheckIns(habitId, from: day2, to: day2).first,
        isEmpty,
      );
      expect((await allRows()).single.deletedAt, t1);

      final revived = await checkIn(day2, now: t2);
      expect(revived, id);
      final row = (await allRows()).single;
      expect(row.deletedAt, isNull);
      expect(row.updatedAt, t2);
    });

    test('the database itself rejects a second row for the same day', () async {
      await checkIn(day2);

      await expectLater(
        db
            .into(db.checkIns)
            .insert(
              CheckInsCompanion.insert(
                id: 'duplicate',
                habitId: habitId,
                userId: 'u1',
                checkedDate: day2.iso,
                createdAt: t0,
                updatedAt: t0,
              ),
            ),
        throwsA(anything),
      );
    });

    test('check-ins must belong to an existing habit', () async {
      await expectLater(
        db.checkInsDao.checkIn(
          habitId: 'missing',
          userId: 'u1',
          date: day2,
          now: t0,
        ),
        throwsA(anything),
      );
    });

    test('range query is inclusive and ordered by day', () async {
      await checkIn(LocalDate.parse('2026-12-07'));
      await checkIn(day2);
      await checkIn(day1);
      await checkIn(LocalDate.parse('2026-12-04'));

      final rows = await db.checkInsDao
          .watchCheckIns(habitId, from: day1, to: LocalDate.parse('2026-12-07'))
          .first;
      expect(rows.map((r) => r.checkedDate), [
        '2026-12-05',
        '2026-12-06',
        '2026-12-07',
      ]);
    });

    test('watchDay returns every habit checked in that day', () async {
      final readId = await db.habitsDao.createHabit(
        userId: 'u1',
        name: 'Read',
        icon: 'book',
        color: '#EDB868',
        now: t0,
      );
      await checkIn(day2);
      await db.checkInsDao.checkIn(
        habitId: readId,
        userId: 'u1',
        date: day2,
        now: t0,
      );
      await checkIn(day1);

      final rows = await db.checkInsDao.watchDay('u1', day2).first;
      expect(rows.map((r) => r.habitId), unorderedEquals([habitId, readId]));
    });

    test('stores a private mood', () async {
      await db.checkInsDao.checkIn(
        habitId: habitId,
        userId: 'u1',
        date: day2,
        mood: Mood.good,
        now: t0,
      );

      expect((await allRows()).single.mood, Mood.good);
    });

    test('a quick check-in again keeps the earlier note and mood', () async {
      await db.checkInsDao.checkIn(
        habitId: habitId,
        userId: 'u1',
        date: day2,
        note: 'Ran by the bay',
        mood: Mood.great,
        now: t0,
      );
      await db.checkInsDao.undoCheckIn(habitId: habitId, date: day2, now: t1);

      // e.g. the round check button on Home: no note, no mood.
      await checkIn(day2, now: t2);

      final row = (await allRows()).single;
      expect(row.deletedAt, isNull);
      expect(row.note, 'Ran by the bay');
      expect(row.mood, Mood.great);
    });
  });

  group('watchDayWithHabits', () {
    Future<String> habit(String name) => db.habitsDao.createHabit(
      userId: 'u1',
      name: name,
      icon: 'book',
      color: '#2AA8E8',
      now: t0,
    );

    Future<List<(CheckInRow, HabitRow)>> day(LocalDate date) =>
        db.checkInsDao.watchDayWithHabits('u1', date).first;

    test('pairs each check-in with its habit, oldest first', () async {
      final read = await habit('Read');
      await db.checkInsDao.checkIn(
        habitId: read,
        userId: 'u1',
        date: day2,
        note: 'Ch. 3',
        now: t2,
      );
      await checkIn(day2, note: 'Ran', now: t1);

      final rows = await day(day2);

      expect([for (final (_, h) in rows) h.name], ['Run', 'Read']);
      expect([for (final (c, _) in rows) c.note], ['Ran', 'Ch. 3']);
    });

    test('leaves out other days, other users and undone days', () async {
      await checkIn(day1);
      await db.checkInsDao.checkIn(
        habitId: habitId,
        userId: 'u2',
        date: day2,
        now: t1,
      );
      final read = await habit('Read');
      await db.checkInsDao.checkIn(
        habitId: read,
        userId: 'u1',
        date: day2,
        now: t1,
      );
      await db.checkInsDao.undoCheckIn(habitId: read, date: day2, now: t2);

      expect(await day(day2), isEmpty);
      expect(await day(day1), hasLength(1));
    });

    test('keeps archived habits, drops deleted ones', () async {
      final read = await habit('Read');
      await checkIn(day2, now: t1);
      await db.checkInsDao.checkIn(
        habitId: read,
        userId: 'u1',
        date: day2,
        now: t1,
      );
      await db.habitsDao.archiveHabit(habitId, now: t2);
      await db.habitsDao.deleteHabit(read, now: t2);

      final rows = await day(day2);

      expect([for (final (_, h) in rows) h.name], ['Run']);
    });
  });

  group('watchFirstCheckInDate', () {
    Stream<LocalDate?> first() => db.checkInsDao.watchFirstCheckInDate('u1');

    test('null before any check-in', () async {
      expect(await first().first, isNull);
    });

    test('the earliest live day of the user', () async {
      await checkIn(day2);
      await checkIn(day1);
      await db.checkInsDao.checkIn(
        habitId: habitId,
        userId: 'u2',
        date: LocalDate.parse('2026-01-01'),
        now: t0,
      );

      expect((await first().first)?.iso, '2026-12-05');

      await db.checkInsDao.undoCheckIn(habitId: habitId, date: day1, now: t1);
      expect((await first().first)?.iso, '2026-12-06');
    });
  });

  group('streak freezes', () {
    Future<void> freeze(LocalDate date) => db.checkInsDao.freeze(
      habitId: habitId,
      userId: 'u1',
      date: date,
      now: t1,
    );

    test('a frozen day is stored and watched, not lit', () async {
      await freeze(day1);

      final frozen = await db.checkInsDao
          .watchFrozen('u1', from: day1, to: day2)
          .first;
      expect(frozen.single.checkedDate, day1.iso);
      expect(frozen.single.frozen, isTrue);
      expect(
        await db.checkInsDao.watchCheckIns(habitId, from: day1, to: day2).first,
        isEmpty,
      );
      expect(
        await db.checkInsDao
            .watchUserCheckIns('u1', from: day1, to: day2)
            .first,
        isEmpty,
      );
      expect(await db.checkInsDao.watchDay('u1', day1).first, isEmpty);
      expect(await db.checkInsDao.watchFirstCheckInDate('u1').first, isNull);
    });

    test('freezing a checked-in day leaves the check-in alone', () async {
      await checkIn(day1, note: 'Ran');
      await freeze(day1);

      final row = (await allRows()).single;
      expect(row.frozen, isFalse);
      expect(row.note, 'Ran');
      expect(row.updatedAt, t0);
    });

    test('checking in a frozen day makes it a real check-in', () async {
      await freeze(day1);
      await checkIn(day1, now: t2);

      final row = (await allRows()).single;
      expect(row.frozen, isFalse);
      expect(
        await db.checkInsDao.watchFrozen('u1', from: day1, to: day1).first,
        isEmpty,
      );
    });

    test('undo does not remove a freeze', () async {
      await freeze(day1);
      await db.checkInsDao.undoCheckIn(habitId: habitId, date: day1, now: t2);

      expect((await allRows()).single.deletedAt, isNull);
    });

    test('freezing an undone day revives it as frozen', () async {
      await checkIn(day1);
      await db.checkInsDao.undoCheckIn(habitId: habitId, date: day1, now: t1);
      await freeze(day1);

      final row = (await allRows()).single;
      expect(row.frozen, isTrue);
      expect(row.deletedAt, isNull);
    });
  });
}
