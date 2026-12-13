import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  Future<String> habitFor(String userId) => db.habitsDao.createHabit(
    userId: userId,
    name: 'Morning run',
    icon: 'move',
    color: HabitColor.coral.hex,
  );

  Future<void> checkIn(
    String habit,
    String userId,
    String day, {
    String? photo,
  }) => db.checkInsDao.checkIn(
    habitId: habit,
    userId: userId,
    date: LocalDate.parse(day),
    note: 'private',
    photoPath: photo,
  );

  test("erases the user's habits, check-ins and sync cursors", () async {
    final mine = await habitFor('u1');
    await checkIn(mine, 'u1', '2026-12-01', photo: 'photos/a.jpg');
    await checkIn(mine, 'u1', '2026-12-02');
    await checkIn(mine, 'u1', '2026-12-03', photo: 'photos/b.jpg');
    await db.syncDao.setCursor('sync.cursor.habits.u1', DateTime.utc(2026));

    final photos = await db.accountDao.eraseUser('u1');

    expect(photos, unorderedEquals(['photos/a.jpg', 'photos/b.jpg']));
    expect(await db.select(db.habits).get(), isEmpty);
    expect(await db.select(db.checkIns).get(), isEmpty);
    expect(await db.syncDao.cursor('sync.cursor.habits.u1'), isNull);
  });

  test('leaves other accounts and the app language alone', () async {
    final mine = await habitFor('u1');
    final theirs = await habitFor('u2');
    await checkIn(mine, 'u1', '2026-12-01');
    await checkIn(theirs, 'u2', '2026-12-01', photo: 'photos/theirs.jpg');
    await db.syncDao.setCursor('sync.cursor.habits.u2', DateTime.utc(2026));
    await db.settingsDao.setValue(SettingsKeys.language, 'fil');

    final photos = await db.accountDao.eraseUser('u1');

    expect(photos, isEmpty);
    final habits = await db.select(db.habits).get();
    expect(habits.map((h) => h.id), [theirs]);
    final checkIns = await db.select(db.checkIns).get();
    expect(checkIns.single.userId, 'u2');
    expect(await db.syncDao.cursor('sync.cursor.habits.u2'), isNotNull);
    expect(
      await db.settingsDao.watchValue(SettingsKeys.language).first,
      'fil',
    );
  });
}
