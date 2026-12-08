import 'package:bakas/core/demo/demo_mode.dart';
import 'package:bakas/core/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A row as Supabase stores it: column name → JSON value.
typedef RemoteRow = Map<String, dynamic>;

/// The server side of sync: Supabase's `habits` and `check_ins` tables.
///
/// Rules live on the server (migration `…_create_habits_and_check_ins`):
/// last write wins on `updated_at`, ids never change, and `synced_at` is the
/// server's clock, used here as the pull cursor.
abstract interface class SyncRemote {
  /// Inserts or updates habits by id.
  Future<void> upsertHabits(List<RemoteRow> rows);

  /// Inserts or updates check-ins by (habit, day), so two devices checking
  /// in the same habit on the same day share one row.
  Future<void> upsertCheckIns(List<RemoteRow> rows);

  /// Habits written after [since] (oldest first), at most [limit].
  Future<List<RemoteRow>> habitsSince(DateTime? since, {required int limit});

  /// Check-ins written after [since] (oldest first), at most [limit].
  Future<List<RemoteRow>> checkInsSince(DateTime? since, {required int limit});
}

/// [SyncRemote] over Supabase (PostgREST + RLS: users only see their own).
class SupabaseSyncRemote implements SyncRemote {
  SupabaseSyncRemote(this._client);

  final SupabaseClient _client;

  @override
  Future<void> upsertHabits(List<RemoteRow> rows) =>
      _client.from('habits').upsert(rows, onConflict: 'id');

  @override
  Future<void> upsertCheckIns(List<RemoteRow> rows) => _client
      .from('check_ins')
      .upsert(rows, onConflict: 'habit_id,checked_date');

  @override
  Future<List<RemoteRow>> habitsSince(DateTime? since, {required int limit}) =>
      _since('habits', since, limit);

  @override
  Future<List<RemoteRow>> checkInsSince(
    DateTime? since, {
    required int limit,
  }) => _since('check_ins', since, limit);

  Future<List<RemoteRow>> _since(
    String table,
    DateTime? since,
    int limit,
  ) async {
    var query = _client.from(table).select();
    if (since != null) {
      query = query.gt('synced_at', since.toUtc().toIso8601String());
    }
    return query.order('synced_at', ascending: true).limit(limit);
  }
}

/// The sync server, or null where there is none: demo mode (no Supabase)
/// and widget tests (which override this to null).
final Provider<SyncRemote?> syncRemoteProvider = Provider<SyncRemote?>(
  (ref) =>
      kDemoMode ? null : SupabaseSyncRemote(ref.watch(supabaseClientProvider)),
);
