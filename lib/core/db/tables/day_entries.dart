import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:drift/drift.dart';

/// How a whole day felt, from the nightly "How was today?" (prototype
/// Night): a mood and an optional line, one entry per user per day.
///
/// Private like check-in notes and moods (§5.1): it never syncs, so no
/// `SyncColumns`. It's in the data export and erased with the account.
@DataClassName('DayEntryRow')
class DayEntries extends Table {
  TextColumn get userId => text()();

  /// The day it's about, `yyyy-MM-dd` (a `LocalDate`). Answered after
  /// midnight, it's still about the day before.
  TextColumn get date => text()();

  IntColumn get mood => intEnum<Mood>()();

  /// The optional line ("Isang linya lang…").
  TextColumn get line => text().nullable()();

  /// When it was first saved and last changed (UTC).
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId, date};
}
