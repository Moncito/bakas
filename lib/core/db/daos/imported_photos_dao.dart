import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/imported_photos.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:drift/drift.dart';

part 'imported_photos_dao.g.dart';

/// A photo ready to be stored: its private copy and when it was taken.
typedef ImportedPhotoDraft = ({String photoPath, DateTime takenAt});

/// Reads and writes photos imported from the gallery.
@DriftAccessor(tables: [ImportedPhotos])
class ImportedPhotosDao extends DatabaseAccessor<AppDatabase>
    with _$ImportedPhotosDaoMixin {
  ImportedPhotosDao(super.attachedDatabase);

  /// The `takenAt` keys of every photo [userId] already imported, so the
  /// same photo isn't copied twice.
  Future<Set<String>> takenAtKeys(String userId) async {
    final query = selectOnly(importedPhotos)
      ..addColumns([importedPhotos.takenAt])
      ..where(importedPhotos.userId.equals(userId));
    return (await query.map((row) => row.read(importedPhotos.takenAt)!).get())
        .toSet();
  }

  /// Stores [photos] for [userId], each on the day it was taken. A photo
  /// already there (same moment) is skipped. Returns how many were added.
  Future<int> addAll(
    String userId,
    List<ImportedPhotoDraft> photos, {
    required String Function() newId,
    DateTime? now,
  }) => transaction(() async {
    final timestamp = (now ?? DateTime.now()).toUtc();
    final seen = await takenAtKeys(userId);
    var added = 0;
    for (final photo in photos) {
      final key = takenAtKey(photo.takenAt);
      if (!seen.add(key)) continue;
      await into(importedPhotos).insert(
        ImportedPhotosCompanion.insert(
          id: newId(),
          userId: userId,
          date: LocalDate.fromDateTime(photo.takenAt).iso,
          takenAt: key,
          photoPath: photo.photoPath,
          createdAt: timestamp,
        ),
      );
      added++;
    }
    return added;
  });

  /// [userId]'s imported photos taken on [date], oldest first; live.
  Stream<List<ImportedPhotoRow>> watchDay(String userId, LocalDate date) {
    final query = select(importedPhotos)
      ..where((p) => p.userId.equals(userId) & p.date.equals(date.iso))
      ..orderBy([(p) => OrderingTerm.asc(p.takenAt)]);
    return query.watch();
  }

  /// The days between [from] and [to] (inclusive) holding an imported
  /// photo, with how many; live.
  Stream<Map<String, int>> watchDays(
    String userId, {
    required LocalDate from,
    required LocalDate to,
  }) {
    final count = importedPhotos.id.count();
    final query = selectOnly(importedPhotos)
      ..addColumns([importedPhotos.date, count])
      ..where(
        importedPhotos.userId.equals(userId) &
            importedPhotos.date.isBetweenValues(from.iso, to.iso),
      )
      ..groupBy([importedPhotos.date]);
    return query.watch().map(
      (rows) => {
        for (final row in rows)
          row.read(importedPhotos.date)!: row.read(count)!,
      },
    );
  }

  /// The earliest day holding an imported photo, or null; live.
  Stream<LocalDate?> watchFirstDate(String userId) {
    final first = importedPhotos.date.min();
    final query = selectOnly(importedPhotos)
      ..addColumns([first])
      ..where(importedPhotos.userId.equals(userId));
    return query.watchSingle().map((row) {
      final iso = row.read(first);
      return iso == null ? null : LocalDate.parse(iso);
    });
  }
}

/// The stored form of a capture time: local wall clock, to the second,
/// no zone (`2024-03-05T18:42:10`).
String takenAtKey(DateTime takenAt) {
  String two(int n) => n.toString().padLeft(2, '0');
  final day = LocalDate.fromDateTime(takenAt).iso;
  return '${day}T${two(takenAt.hour)}:${two(takenAt.minute)}:'
      '${two(takenAt.second)}';
}

/// Reads a [takenAtKey] back as a local time.
DateTime parseTakenAt(String key) => DateTime.parse(key);
