import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_database.dart';

void main() {
  late AppDatabase db;
  final day = LocalDate.parse('2026-12-06');

  setUp(() => db = openTestDatabase());

  test('saves how the day felt, with its line', () async {
    await db.dayEntriesDao.saveEntry(
      userId: 'u1',
      date: day,
      mood: Mood.good,
      line: '  Ulan pero tuloy.  ',
    );

    final entry = await db.dayEntriesDao.watchEntry('u1', day).first;
    expect(entry!.mood, Mood.good);
    expect(entry.line, 'Ulan pero tuloy.');
  });

  test('answering again replaces the day; an empty line is none', () async {
    await db.dayEntriesDao.saveEntry(
      userId: 'u1',
      date: day,
      mood: Mood.good,
      line: 'First',
    );
    await db.dayEntriesDao.saveEntry(
      userId: 'u1',
      date: day,
      mood: Mood.rough,
      line: ' ',
    );

    final rows = await db.select(db.dayEntries).get();
    expect(rows, hasLength(1));
    expect(rows.single.mood, Mood.rough);
    expect(rows.single.line, isNull);
  });

  test("one user's day isn't another's", () async {
    await db.dayEntriesDao.saveEntry(userId: 'u2', date: day, mood: Mood.great);

    expect(await db.dayEntriesDao.watchEntry('u1', day).first, isNull);
  });
}
