import 'package:drift/drift.dart';

/// Past photos brought in from the phone's gallery (Permissions: "Fill your
/// grid with past days?"; PROJECT_PLAN §6.1).
///
/// Each sits on the day it was taken as a memory, never a check-in, so
/// habit grids and streaks stay honest. Private like check-in photos
/// (§5.1): it never syncs, so no `SyncColumns`. It's in the data export
/// and erased with the account.
@DataClassName('ImportedPhotoRow')
class ImportedPhotos extends Table {
  TextColumn get id => text()();

  TextColumn get userId => text()();

  /// The day it was taken, `yyyy-MM-dd` (a `LocalDate`).
  TextColumn get date => text()();

  /// When it was taken, as the camera wrote it: local wall-clock time
  /// without a zone (`2024-03-05T18:42:10`). Also what keeps the same photo
  /// from being imported twice.
  TextColumn get takenAt => text()();

  /// Path of the private copy, relative to the documents folder.
  TextColumn get photoPath => text()();

  /// When it was imported (UTC).
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {userId, takenAt},
  ];
}
