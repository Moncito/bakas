import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/memories/domain/day_memory.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';

void main() {
  group('PartOfDay.of', () {
    PartOfDay at(int hour, [int minute = 0]) =>
        PartOfDay.of(DateTime(2026, 12, 5, hour, minute));

    test('splits the day at 5, 12, 17 and 22', () {
      expect(at(4, 59), PartOfDay.night);
      expect(at(5), PartOfDay.morning);
      expect(at(11, 59), PartOfDay.morning);
      expect(at(12), PartOfDay.afternoon);
      expect(at(16, 59), PartOfDay.afternoon);
      expect(at(17), PartOfDay.evening);
      expect(at(21, 59), PartOfDay.evening);
      expect(at(22), PartOfDay.night);
      expect(at(0), PartOfDay.night);
    });
  });

  group('DayMemory.from', () {
    late AppDatabase db;
    final day = LocalDate.parse('2026-12-05');

    setUp(() => db = openTestDatabase());

    Future<String> habit(String name) => db.habitsDao.createHabit(
      userId: 'u1',
      name: name,
      icon: 'move',
      color: '#E8472A',
      now: DateTime(2026),
    );

    Future<void> checkIn(
      String habitId, {
      required DateTime at,
      String? note,
      String? photo,
      Mood? mood,
    }) => db.checkInsDao.checkIn(
      habitId: habitId,
      userId: 'u1',
      date: day,
      note: note,
      photoPath: photo,
      mood: mood,
      now: at,
    );

    Future<DayMemory> memory() async => DayMemory.from(
      await db.checkInsDao.watchDayWithHabits('u1', day).first,
    );

    test(
      'a day with only imported photos is a memory, in taken order',
      () async {
        await db.importedPhotosDao.addAll('u1', [
          (photoPath: 'photos/late.jpg', takenAt: DateTime(2026, 12, 5, 19, 5)),
          (photoPath: 'photos/early.jpg', takenAt: DateTime(2026, 12, 5, 9)),
        ], newId: () => '${DateTime.now().microsecondsSinceEpoch}');

        final m = DayMemory.from(
          const [],
          imported: await db.importedPhotosDao.watchDay('u1', day).first,
        );

        expect(m.isEmpty, isFalse);
        expect(m.habits, isEmpty);
        expect(
          [for (final p in m.photos) p.path],
          [
            'photos/early.jpg',
            'photos/late.jpg',
          ],
        );
        expect(m.photos.first.time, DateTime(2026, 12, 5, 9));
        expect(m.partOfDay, PartOfDay.evening);
      },
    );

    test('an empty day has nothing and no part of day', () async {
      final m = await memory();

      expect(m.isEmpty, isTrue);
      expect(m.partOfDay, isNull);
      expect(m.photos, isEmpty);
    });

    test('merges every habit of the day in check-in order', () async {
      final run = await habit('Morning run');
      final read = await habit('Read');
      final water = await habit('Drink water');
      await checkIn(
        run,
        at: DateTime(2026, 12, 5, 7),
        note: 'Ulan pero tuloy.',
        photo: 'photos/run.jpg',
        mood: Mood.good,
      );
      await checkIn(
        read,
        at: DateTime(2026, 12, 5, 19, 30),
        note: '  ',
        photo: 'photos/book.jpg',
        mood: Mood.good,
      );
      await checkIn(water, at: DateTime(2026, 12, 5, 20), mood: Mood.great);

      final m = await memory();

      expect(
        [for (final h in m.habits) h.name],
        [
          'Morning run',
          'Read',
          'Drink water',
        ],
      );
      expect(
        [for (final p in m.photos) p.path],
        [
          'photos/run.jpg',
          'photos/book.jpg',
        ],
      );
      expect(m.photos.first.time, DateTime(2026, 12, 5, 7));
      // Blank notes are left out; each note keeps its habit.
      expect(m.notes, [(text: 'Ulan pero tuloy.', habitName: 'Morning run')]);
      // Each mood once.
      expect(m.moods, [Mood.good, Mood.great]);
      // The title follows the last check-in (8 PM).
      expect(m.partOfDay, PartOfDay.evening);
    });
  });
}
