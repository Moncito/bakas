import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/sync_columns.dart';
import 'package:drift/drift.dart';

/// Check-ins — one per habit per day (PROJECT_PLAN.md §5.2).
///
/// `note` and `photoPath` are private and stay on the device (§5.1); only
/// the fact that the day was checked in is synced.
@DataClassName('CheckInRow')
class CheckIns extends Table with SyncColumns {
  TextColumn get habitId => text().references(Habits, #id)();

  TextColumn get userId => text()();

  /// The local calendar day, `yyyy-MM-dd` (see `LocalDate`).
  TextColumn get checkedDate => text()();

  /// Private note. Never synced.
  TextColumn get note => text().nullable()();

  /// Path of the photo in app storage. Never synced as a path.
  TextColumn get photoPath => text().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {habitId, checkedDate},
  ];
}
