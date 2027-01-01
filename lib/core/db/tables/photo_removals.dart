import 'package:drift/drift.dart';

/// Shared photos to take off the server (PROJECT_PLAN §5.1): the user
/// stopped sharing one, undid its check-in or deleted its habit. An outbox,
/// device-only, so no `SyncColumns`.
///
/// Queued whether or not this phone knows of a share: it may have been
/// shared from another phone, and removing nothing is harmless.
@DataClassName('PhotoRemovalRow')
class PhotoRemovals extends Table {
  TextColumn get userId => text()();

  TextColumn get habitId => text()();

  /// The check-in's local calendar day, `yyyy-MM-dd` (a `LocalDate`); empty
  /// for every day of the habit.
  TextColumn get date => text()();

  /// When it was asked for (UTC).
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {habitId, date};
}
