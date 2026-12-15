import 'dart:io';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/memories/data/gallery_import.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/exif_jpeg.dart';

void main() {
  group('parseExifDate', () {
    test('reads the camera clock as local time', () {
      expect(
        parseExifDate('2024:03:05 18:42:10'),
        DateTime(2024, 3, 5, 18, 42, 10),
      );
    });

    test('rejects empty, unset and impossible dates', () {
      expect(parseExifDate(null), isNull);
      expect(parseExifDate(''), isNull);
      expect(parseExifDate('0000:00:00 00:00:00'), isNull);
      expect(parseExifDate('2024:02:31 10:00:00'), isNull);
      expect(parseExifDate('March 5, 2024'), isNull);
    });
  });

  group('readTakenAt', () {
    test('finds DateTimeOriginal in a JPEG', () async {
      expect(
        await readTakenAt(exifJpeg('2024:03:05 18:42:10')),
        DateTime(2024, 3, 5, 18, 42, 10),
      );
    });

    test('is null without EXIF, or for bytes that are no image', () async {
      expect(await readTakenAt(exifJpeg(null)), isNull);
      expect(await readTakenAt([1, 2, 3]), isNull);
    });
  });

  group('GalleryImport', () {
    late Directory temp;
    late AppDatabase db;
    late List<String> picked;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('bakas_import');
      db = openTestDatabase();
      picked = [];
    });

    tearDown(() async {
      await db.close();
      await temp.delete(recursive: true);
    });

    Future<String> photo(String name, String? taken) async {
      final file = File('${temp.path}/$name.jpg');
      await file.writeAsBytes(exifJpeg(taken));
      return file.path;
    }

    GalleryImport importer() => GalleryImport(
      db: db,
      picker: () async => picked,
      photoStore: () async => PhotoStore(
        picker: (_) async => null,
        root: Directory('${temp.path}/docs'),
      ),
      clock: () => DateTime(2026, 12, 6, 12),
    );

    test('picking nothing imports nothing', () async {
      expect(await importer().run('u1'), isNull);
    });

    test('places each dated photo on its day, privately kept', () async {
      picked = [
        await photo('a', '2024:03:05 18:42:10'),
        await photo('b', '2024:03:05 07:10:00'),
        await photo('c', '2025:12:31 23:59:59'),
      ];

      final result = await importer().run('u1');

      expect(result, (photos: 3, days: 2, skipped: 0));
      final march = await db.importedPhotosDao
          .watchDay('u1', LocalDate.parse('2024-03-05'))
          .first;
      expect(
        [for (final p in march) p.takenAt],
        [
          '2024-03-05T07:10:00',
          '2024-03-05T18:42:10',
        ],
      );
      for (final p in march) {
        expect(p.photoPath, startsWith('photos/'));
        expect(File('${temp.path}/docs/${p.photoPath}').existsSync(), isTrue);
      }
      // Memories, never check-ins.
      expect(await db.select(db.checkIns).get(), isEmpty);
    });

    test('leaves out undated, future and already imported photos', () async {
      picked = [await photo('a', '2024:03:05 18:42:10')];
      await importer().run('u1');

      picked = [
        await photo('again', '2024:03:05 18:42:10'),
        await photo('screenshot', null),
        await photo('future', '2027:01:01 09:00:00'),
        await photo('new', '2024:03:06 08:00:00'),
      ];
      final result = await importer().run('u1');

      expect(result, (photos: 1, days: 1, skipped: 3));
      expect(await db.select(db.importedPhotos).get(), hasLength(2));
      // Nothing left behind for the skipped ones.
      final kept = Directory('${temp.path}/docs/photos').listSync();
      expect(kept, hasLength(2));
    });
  });
}
