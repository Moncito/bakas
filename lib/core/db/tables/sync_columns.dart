import 'package:drift/drift.dart';

/// Columns every synced table carries (PROJECT_PLAN.md §5.2).
///
/// * `updatedAt` drives last-write-wins conflict resolution.
/// * `deletedAt` is a tombstone: rows are hidden, not removed, until the
///   deletion has been pushed to Supabase.
/// * `syncedUpdatedAt` marks what has been synced (the sync queue).
mixin SyncColumns on Table {
  /// Client-generated UUID, the same id the row has in Supabase.
  TextColumn get id => text()();

  DateTimeColumn get createdAt => dateTime()();

  DateTimeColumn get updatedAt => dateTime()();

  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// The `updatedAt` this row last had when it was pushed to or pulled from
  /// Supabase; null if never synced. A row needs pushing whenever it
  /// differs from `updatedAt`, so every local write queues itself for sync
  /// just by bumping `updatedAt`. Device-only, added in schema v4.
  DateTimeColumn get syncedUpdatedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
