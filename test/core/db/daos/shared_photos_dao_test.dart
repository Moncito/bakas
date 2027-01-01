import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/shared_photos.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  final day = LocalDate.ymd(2026, 12, 17);
  DateTime at(int minute) => DateTime.utc(2026, 12, 17, 8, minute);

  Future<String> share({
    String userId = 'u1',
    String habitId = 'h1',
    LocalDate? date,
    String photoPath = 'photos/a.jpg',
    String id = 'p1',
    int minute = 0,
    List<String> communityIds = const [],
  }) => db.sharedPhotosDao.share(
    userId: userId,
    habitId: habitId,
    date: date ?? day,
    photoPath: photoPath,
    communityIds: communityIds,
    id: () => id,
    now: at(minute),
  );

  test('share queues a photo for upload', () async {
    expect(await share(), 'p1');

    final row = (await db.sharedPhotosDao.pending('u1')).single;
    expect(row.id, 'p1');
    expect(row.habitId, 'h1');
    expect(row.date, '2026-12-17');
    expect(row.photoPath, 'photos/a.jpg');
    expect(row.createdAt, at(0));
    expect(row.uploadedAt, isNull);
  });

  test('sharing the same habit and day again replaces the photo and '
      'queues it again, keeping the id', () async {
    await share();
    await db.sharedPhotosDao.markUploaded('p1', at(5));
    expect(await db.sharedPhotosDao.pending('u1'), isEmpty);

    expect(await share(photoPath: 'photos/b.jpg', id: 'p2'), 'p1');

    final rows = await db.select(db.sharedPhotos).get();
    expect(rows, hasLength(1));
    expect(rows.single.id, 'p1');
    expect(rows.single.photoPath, 'photos/b.jpg');
    expect(rows.single.uploadedAt, isNull);
  });

  test('share keeps the communities it also goes to', () async {
    await share(communityIds: ['c1', 'c2']);
    var row = (await db.sharedPhotosDao.pending('u1')).single;
    expect(communityIdsOf(row.communityIds), ['c1', 'c2']);

    // Sharing again replaces them.
    await share();
    row = (await db.sharedPhotosDao.pending('u1')).single;
    expect(communityIdsOf(row.communityIds), isEmpty);
  });

  test(
    'pending lists only the user’s unuploaded photos, oldest first',
    () async {
      await share(habitId: 'h2', id: 'late', minute: 9);
      await share(id: 'early', minute: 1);
      await share(habitId: 'h3', id: 'done', minute: 2);
      await share(userId: 'u2', habitId: 'h4', id: 'other', minute: 3);
      await db.sharedPhotosDao.markUploaded('done', at(4));

      final pending = await db.sharedPhotosDao.pending('u1');
      expect(pending.map((r) => r.id), ['early', 'late']);
    },
  );

  test('markUploaded stamps the upload time', () async {
    await share();
    await db.sharedPhotosDao.markUploaded('p1', at(7));

    final row = await db.select(db.sharedPhotos).getSingle();
    expect(row.uploadedAt, at(7));
  });

  test('remove drops the row', () async {
    await share();
    await share(habitId: 'h2', id: 'p2');

    await db.sharedPhotosDao.remove('p1');

    final rows = await db.select(db.sharedPhotos).get();
    expect(rows.map((r) => r.id), ['p2']);
  });

  test('a removal asked for again meanwhile stays queued', () async {
    final day = LocalDate.parse('2026-12-09');
    Future<void> stop(int minute) => db.sharedPhotosDao.stopSharing(
      userId: 'u1',
      habitId: 'h1',
      date: day,
      now: at(minute),
    );
    await stop(1);
    final first = (await db.sharedPhotosDao.removals('u1')).single;
    await stop(2);

    await db.sharedPhotosDao.markRemoved(first);
    final second = (await db.sharedPhotosDao.removals('u1')).single;
    expect(second.createdAt, at(2));

    await db.sharedPhotosDao.markRemoved(second);
    expect(await db.sharedPhotosDao.hasPending('u1'), isFalse);
  });
}
