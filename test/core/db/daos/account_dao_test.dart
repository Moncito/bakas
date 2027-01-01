import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/db/tables/profiles.dart';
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
    await db.dayEntriesDao.saveEntry(
      userId: 'u1',
      date: LocalDate.parse('2026-12-01'),
      mood: Mood.good,
      line: 'private',
    );
    await db.settingsDao.setValue('night.asked.u1', '2026-12-01');
    await db.profilesDao.saveEdit(
      userId: 'u1',
      displayName: 'Sainty',
      bio: null,
      squareLight: SquareLight.green,
    );

    final photos = await db.accountDao.eraseUser('u1');

    expect(photos, unorderedEquals(['photos/a.jpg', 'photos/b.jpg']));
    expect(await db.select(db.dayEntries).get(), isEmpty);
    expect(await db.select(db.profiles).get(), isEmpty);
    expect(await db.settingsDao.watchValue('night.asked.u1').first, isNull);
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

  test('exports the live habits and check-ins, in order', () async {
    final mine = await habitFor('u1');
    final theirs = await habitFor('u2');
    await checkIn(mine, 'u1', '2026-12-03');
    await checkIn(mine, 'u1', '2026-12-01', photo: 'photos/a.jpg');
    await checkIn(mine, 'u1', '2026-12-02');
    await db.checkInsDao.undoCheckIn(
      habitId: mine,
      date: LocalDate.parse('2026-12-02'),
    );
    await checkIn(theirs, 'u2', '2026-12-01');

    final data = await db.accountDao.exportUser('u1');

    expect(data.habits.map((h) => h.id), [mine]);
    expect(data.checkIns.map((c) => c.checkedDate), [
      '2026-12-01',
      '2026-12-03',
    ]);
    expect(data.checkIns.first.photoPath, 'photos/a.jpg');
    expect(data.days, isEmpty);
  });

  test('erases imported photos and returns their files too', () async {
    await db.importedPhotosDao.addAll(
      'u1',
      [(photoPath: 'photos/old.jpg', takenAt: DateTime(2024, 3, 5, 18))],
      newId: () => 'i1',
    );
    await db.importedPhotosDao.addAll(
      'u2',
      [(photoPath: 'photos/theirs.jpg', takenAt: DateTime(2024, 3, 5, 18))],
      newId: () => 'i2',
    );

    final photos = await db.accountDao.eraseUser('u1');

    expect(photos, contains('photos/old.jpg'));
    final left = await db.select(db.importedPhotos).get();
    expect([for (final p in left) p.userId], ['u2']);
  });

  test('erases the shared-photo outbox and exports it', () async {
    final mine = await habitFor('u1');
    await checkIn(mine, 'u1', '2026-12-02', photo: 'photos/b.jpg');
    await checkIn(mine, 'u1', '2026-12-01', photo: 'photos/a.jpg');
    for (final (id, day, photo) in [
      ('s2', '2026-12-02', 'photos/b.jpg'),
      ('s1', '2026-12-01', 'photos/a.jpg'),
    ]) {
      await db.sharedPhotosDao.share(
        userId: 'u1',
        habitId: mine,
        date: LocalDate.parse(day),
        photoPath: photo,
        id: () => id,
      );
    }
    await db.sharedPhotosDao.share(
      userId: 'u2',
      habitId: 'theirs',
      date: LocalDate.parse('2026-12-01'),
      photoPath: 'photos/theirs.jpg',
      id: () => 's3',
    );

    await db.sharedPhotosDao.stopSharing(userId: 'u1', habitId: 'gone');
    await db.sharedPhotosDao.stopSharing(userId: 'u2', habitId: 'other');

    final data = await db.accountDao.exportUser('u1');
    expect(data.shared.map((s) => s.id), ['s1', 's2']);

    final photos = await db.accountDao.eraseUser('u1');

    // The files are the check-ins' own photos, listed once.
    expect(photos, unorderedEquals(['photos/a.jpg', 'photos/b.jpg']));
    final left = await db.select(db.sharedPhotos).get();
    expect([for (final s in left) s.id], ['s3']);
    expect(await db.sharedPhotosDao.removals('u1'), isEmpty);
    expect(await db.sharedPhotosDao.removals('u2'), hasLength(1));
  });
}
