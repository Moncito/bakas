import 'package:drift/drift.dart';

/// Columns every synced table carries (PROJECT_PLAN.md §5.2).
///
/// * `updatedAt` drives last-write-wins conflict resolution.
/// * `deletedAt` is a tombstone: rows are hidden, not removed, until the
///   deletion has been pushed to Supabase.
mixin SyncColumns on Table {
  /// Client-generated UUID, the same id the row has in Supabase.
  TextColumn get id => text()();

  DateTimeColumn get createdAt => dateTime()();

  DateTimeColumn get updatedAt => dateTime()();

  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
