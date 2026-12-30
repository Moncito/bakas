import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/memories/domain/month_memory.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';

LocalDate _d(String iso) => LocalDate.parse(iso);

void main() {
  group('calendar math', () {
    test('daysInMonth, leap years included', () {
      expect(daysInMonth(2026, 12), 31);
      expect(daysInMonth(2026, 11), 30);
      expect(daysInMonth(2026, 2), 28);
      expect(daysInMonth(2028, 2), 29);
    });

    test('monthOf and addMonths cross years', () {
      expect(monthOf(_d('2026-12-06')).iso, '2026-12-01');
      expect(addMonths(_d('2026-12-01'), 1).iso, '2027-01-01');
      expect(addMonths(_d('2026-01-01'), -1).iso, '2025-12-01');
    });

    test('monthsBefore clamps to the end of a shorter month', () {
      expect(monthsBefore(_d('2026-12-06'), 1).iso, '2026-11-06');
      expect(monthsBefore(_d('2026-03-31'), 1).iso, '2026-02-28');
      expect(monthsBefore(_d('2028-02-29'), 12).iso, '2027-02-28');
    });
  });

  group('MonthMemory', () {
    late AppDatabase db;
    late String run;
    late String read;

    setUp(() async {
      db = openTestDatabase();
      Future<String> habit(String name) => db.habitsDao.createHabit(
        userId: 'u1',
        name: name,
        icon: 'move',
        color: '#E8472A',
      );
      run = await habit('Run');
      read = await habit('Read');
    });

    test('counts days lit, photos, and lights days like the grid', () async {
      Future<void> checkIn(String habit, String day, {String? photo}) =>
          db.checkInsDao.checkIn(
            habitId: habit,
            userId: 'u1',
            date: _d(day),
            photoPath: photo,
          );
      await checkIn(run, '2026-12-01', photo: 'photos/a.jpg');
      await checkIn(read, '2026-12-01');
      await checkIn(run, '2026-12-05');

      final month = MonthMemory.from(await db.select(db.checkIns).get());

      expect(month.daysLit, 2);
      expect(month.photos, 1);
      expect(month.levelOf(_d('2026-12-01')), 2);
      expect(month.levelOf(_d('2026-12-05')), 1);
      expect(month.levelOf(_d('2026-12-02')), 0);
    });
  });

  group('MonthMemory imported photos', () {
    test('count as photos and memories, never as days lit', () {
      final month = MonthMemory.from(
        const [],
        imported: const {'2026-12-03': 2, '2026-12-04': 1},
      );

      expect(month.daysLit, 0);
      expect(month.photos, 3);
      expect(month.levelOf(_d('2026-12-03')), 0);
      expect(month.hasImported(_d('2026-12-03')), isTrue);
      expect(month.hasImported(_d('2026-12-05')), isFalse);
    });
  });

  group('OnThisDay.candidates', () {
    test('past years from the most recent, a month, then a week ago', () {
      expect(
        [
          for (final (gap, date) in OnThisDay.candidates(
            _d('2026-12-06'),
            first: _d('2024-12-31'),
          ))
            '${gap.name} ${date.iso}',
        ],
        [
          'year 2025-12-06',
          'year 2024-12-06',
          'month 2026-11-06',
          'week 2026-11-29',
        ],
      );
    });
  });
}
