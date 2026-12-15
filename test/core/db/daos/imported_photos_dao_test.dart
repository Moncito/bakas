import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/imported_photos_dao.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_database.dart';

void main() {
  late AppDatabase db;
  var ids = 0;

  setUp(() => db = openTestDatabase());

  Future<int> add(String userId, List<DateTime> taken) =>
      db.importedPhotosDao.addAll(userId, [
        for (final (i, t) in taken.indexed)
          (photoPath: 'photos/$userId-${ids + i}.jpg', takenAt: t),
      ], newId: () => 'id${ids++}');

  test('places each photo on the day it was taken', () async {
    final added = await add('u1', [
      DateTime(2024, 3, 5, 18, 42, 10),
      DateTime(2024, 3, 5, 7, 10),
      DateTime(2024, 3, 6, 0, 0, 1),
    ]);

    expect(added, 3);
    final day = await db.importedPhotosDao
        .watchDay('u1', LocalDate.parse('2024-03-05'))
        .first;
    expect(
      [for (final p in day) p.takenAt],
      [
        '2024-03-05T07:10:00',
        '2024-03-05T18:42:10',
      ],
    );
  });

  test('the same moment is never imported twice', () async {
    await add('u1', [DateTime(2024, 3, 5, 18)]);

    final added = await add('u1', [
      DateTime(2024, 3, 5, 18),
      DateTime(2024, 3, 5, 18),
      DateTime(2024, 3, 5, 19),
    ]);

    expect(added, 1);
    expect(await db.importedPhotosDao.takenAtKeys('u1'), {
      '2024-03-05T18:00:00',
      '2024-03-05T19:00:00',
    });
    // Another account may hold the same moment.
    expect(await add('u2', [DateTime(2024, 3, 5, 18)]), 1);
  });

  test('counts photos per day in a range, for the calendar', () async {
    await add('u1', [
      DateTime(2024, 2, 29, 9),
      DateTime(2024, 3, 1, 9),
      DateTime(2024, 3, 1, 10),
      DateTime(2024, 3, 31, 23),
      DateTime(2024, 4, 1, 1),
    ]);
    await add('u2', [DateTime(2024, 3, 2, 9)]);

    final days = await db.importedPhotosDao
        .watchDays(
          'u1',
          from: LocalDate.parse('2024-03-01'),
          to: LocalDate.parse('2024-03-31'),
        )
        .first;

    expect(days, {'2024-03-01': 2, '2024-03-31': 1});
  });

  test('knows the earliest imported day', () async {
    expect(await db.importedPhotosDao.watchFirstDate('u1').first, isNull);

    await add('u1', [DateTime(2024, 3, 5), DateTime(2019, 7, 2)]);

    expect(
      await db.importedPhotosDao.watchFirstDate('u1').first,
      LocalDate.parse('2019-07-02'),
    );
  });

  test('takenAtKey round-trips through parseTakenAt', () {
    final taken = DateTime(2024, 3, 5, 8, 4, 2);
    expect(takenAtKey(taken), '2024-03-05T08:04:02');
    expect(parseTakenAt(takenAtKey(taken)), taken);
  });
}
