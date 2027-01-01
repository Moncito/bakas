import 'dart:typed_data';

import 'package:bakas/core/demo/demo_mode.dart';
import 'package:bakas/core/supabase/supabase_providers.dart';
import 'package:bakas/core/sync/sync_engine.dart' show sharedPhotoObjectPath;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A row as Supabase stores it: column name → JSON value.
typedef RemoteRow = Map<String, dynamic>;

/// The server side of sync: Supabase's `habits` and `check_ins` tables, the
/// user's own row in `users` (profile), and the photos they chose to share
/// (`posts` and the `shared-photos` bucket).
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

  /// [userId]'s own habits written after [since] (oldest first), at most
  /// [limit]. Only their own: followers can read friends' habits too.
  Future<List<RemoteRow>> habitsSince(
    String userId,
    DateTime? since, {
    required int limit,
  });

  /// [userId]'s own check-ins written after [since] (oldest first), at most
  /// [limit].
  Future<List<RemoteRow>> checkInsSince(
    String userId,
    DateTime? since, {
    required int limit,
  });

  /// The user's own profile row (`display_name`, `bio`, `square_light`,
  /// `grid_public`, `updated_at`), or null if the server has none.
  Future<RemoteRow?> fetchProfile(String userId);

  /// Saves the user's editable profile fields; the server stamps
  /// `updated_at`.
  Future<void> updateProfile(String userId, RemoteRow fields);

  /// Uploads a shared photo (JPEG) to the `shared-photos` bucket at
  /// [objectPath] (`<user_id>/<habit_id>_<day>.jpg`), replacing what's
  /// there.
  Future<void> uploadSharedPhoto(String objectPath, Uint8List bytes);

  /// Inserts a `posts` row (`id`, `habit_id`, `checked_date`,
  /// `photo_path`). A post already there (same id or habit and day) counts
  /// as done.
  Future<void> insertPost(RemoteRow row);

  /// Sends the post [postId] to the communities [communityIds] too. One
  /// already there counts as done; one the user left is skipped.
  Future<void> shareToCommunities(String postId, List<String> communityIds);

  /// Takes back what [userId] shared for [habitId] on [date] (`yyyy-MM-dd`),
  /// or on every day when null: the post, with its grooves and community
  /// shares, then the photo itself. Nothing there counts as done.
  Future<void> removeSharedPhotos({
    required String userId,
    required String habitId,
    String? date,
  });
}

/// The `shared-photos` Storage bucket (migration
/// `…_create_posts_and_grooves`).
const String sharedPhotosBucket = 'shared-photos';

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
  Future<List<RemoteRow>> habitsSince(
    String userId,
    DateTime? since, {
    required int limit,
  }) => _since('habits', userId, since, limit);

  @override
  Future<List<RemoteRow>> checkInsSince(
    String userId,
    DateTime? since, {
    required int limit,
  }) => _since('check_ins', userId, since, limit);

  @override
  Future<RemoteRow?> fetchProfile(String userId) => _client
      .from('users')
      .select('display_name, bio, square_light, grid_public, updated_at')
      .eq('id', userId)
      .maybeSingle();

  @override
  Future<void> updateProfile(String userId, RemoteRow fields) =>
      _client.from('users').update(fields).eq('id', userId);

  @override
  Future<void> uploadSharedPhoto(String objectPath, Uint8List bytes) => _client
      .storage
      .from(sharedPhotosBucket)
      .uploadBinary(
        objectPath,
        bytes,
        fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
      );

  @override
  Future<void> insertPost(RemoteRow row) async {
    try {
      await _client.from('posts').insert(row);
    } on PostgrestException catch (e) {
      // unique_violation: posted on an earlier run (or another phone).
      if (e.code != '23505') rethrow;
    }
  }

  @override
  Future<void> shareToCommunities(
    String postId,
    List<String> communityIds,
  ) async {
    for (final id in communityIds) {
      try {
        await _client.from('community_posts').insert({
          'post_id': postId,
          'community_id': id,
        });
      } on PostgrestException catch (e) {
        // unique_violation: shared on an earlier run. RLS refusal
        // (insufficient_privilege): no longer a member.
        if (e.code != '23505' && e.code != '42501') rethrow;
      }
    }
  }

  @override
  Future<void> removeSharedPhotos({
    required String userId,
    required String habitId,
    String? date,
  }) async {
    // The post first: nobody can open the photo from then on.
    var posts = _client
        .from('posts')
        .delete()
        .eq('user_id', userId)
        .eq('habit_id', habitId);
    if (date != null) posts = posts.eq('checked_date', date);
    await posts;
    final bucket = _client.storage.from(sharedPhotosBucket);
    if (date != null) {
      await bucket.remove([
        sharedPhotoObjectPath(userId: userId, habitId: habitId, date: date),
      ]);
      return;
    }
    // What's removed leaves the list, so the first page is always next.
    while (true) {
      final page = await bucket.list(
        path: userId,
        searchOptions: SearchOptions(
          limit: _storagePage,
          search: '${habitId}_',
        ),
      );
      if (page.isEmpty) return;
      final removed = await bucket.remove([
        for (final file in page) '$userId/${file.name}',
      ]);
      if (page.length < _storagePage) return;
      if (removed.isEmpty) throw StateError('Shared photos were not removed');
    }
  }

  /// Objects listed or removed per Storage request (Storage's maximum).
  static const int _storagePage = 1000;

  Future<List<RemoteRow>> _since(
    String table,
    String userId,
    DateTime? since,
    int limit,
  ) async {
    var query = _client.from(table).select().eq('user_id', userId);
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
