import 'dart:typed_data';

import 'package:bakas/core/sync/sync_remote.dart';

/// An in-memory Supabase following the same rules as the migration
/// `…_create_habits_and_check_ins.sql`: last write wins on `updated_at`,
/// ids and owners never change, one check-in row per habit per day, and
/// `synced_at` from the server's own clock. Shared photos follow
/// `…_create_posts_and_grooves.sql`: one post per habit per day, only for a
/// live check-in.
class FakeSyncServer implements SyncRemote {
  final Map<String, RemoteRow> habits = {};
  final Map<String, RemoteRow> checkIns = {};

  /// `users` rows by id (only the profile columns).
  final Map<String, RemoteRow> profiles = {};

  /// `shared-photos` bucket objects by path.
  final Map<String, Uint8List> uploads = {};

  /// `posts` rows by id.
  final Map<String, RemoteRow> posts = {};

  /// When set, every call throws it (e.g. a `SocketException`).
  Exception? failWith;

  /// When it returns an error for an object path, uploading there throws
  /// it (one failing photo).
  Exception? Function(String objectPath)? failUpload;

  int upsertCalls = 0;

  /// Photo uploads take this long (a weak signal).
  Duration? uploadDelay;

  /// How many photo uploads were attempted.
  int uploadCalls = 0;

  /// Runs while check-ins are being pushed (e.g. an edit made meanwhile).
  Future<void> Function()? duringCheckInPush;

  DateTime _clock = DateTime.utc(2026, 12, 9, 8);

  String _tick() =>
      (_clock = _clock.add(const Duration(milliseconds: 1))).toIso8601String();

  DateTime _updated(RemoteRow r) => DateTime.parse(r['updated_at'] as String);

  void _check() {
    if (failWith case final error?) throw error;
  }

  @override
  Future<RemoteRow?> fetchProfile(String userId) async {
    _check();
    return profiles[userId];
  }

  @override
  Future<void> updateProfile(String userId, RemoteRow fields) async {
    _check();
    profiles[userId] = {
      ...?profiles[userId],
      ...fields,
      'updated_at': _tick(),
    };
  }

  @override
  Future<void> upsertHabits(List<RemoteRow> rows) async {
    _check();
    upsertCalls++;
    for (final r in rows) {
      final existing = habits[r['id']];
      if (existing != null && _updated(r).isBefore(_updated(existing))) {
        continue;
      }
      habits[r['id'] as String] = {
        ...r,
        if (existing != null) ...{
          'user_id': existing['user_id'],
          'created_at': existing['created_at'],
        },
        'synced_at': _tick(),
      };
    }
  }

  @override
  Future<void> upsertCheckIns(List<RemoteRow> rows) async {
    _check();
    upsertCalls++;
    await duringCheckInPush?.call();
    for (final r in rows) {
      if (!habits.containsKey(r['habit_id'])) {
        throw StateError('foreign key: habit ${r['habit_id']} missing');
      }
      final existing = checkIns.values
          .where(
            (c) =>
                c['habit_id'] == r['habit_id'] &&
                c['checked_date'] == r['checked_date'],
          )
          .firstOrNull;
      if (existing != null && _updated(r).isBefore(_updated(existing))) {
        continue;
      }
      final id = (existing?['id'] ?? r['id']) as String;
      checkIns[id] = {
        ...r,
        'id': id,
        if (existing != null) ...{
          'user_id': existing['user_id'],
          'created_at': existing['created_at'],
        },
        'synced_at': _tick(),
      };
    }
  }

  List<RemoteRow> _since(
    Map<String, RemoteRow> table,
    String userId,
    DateTime? since,
    int limit,
  ) {
    final rows =
        table.values
            .where(
              (r) =>
                  r['user_id'] == userId &&
                  (since == null ||
                      DateTime.parse(r['synced_at'] as String).isAfter(since)),
            )
            .toList()
          ..sort(
            (a, b) => (a['synced_at'] as String).compareTo(
              b['synced_at'] as String,
            ),
          );
    return rows.take(limit).map((r) => {...r}).toList();
  }

  @override
  Future<List<RemoteRow>> habitsSince(
    String userId,
    DateTime? since, {
    required int limit,
  }) async {
    _check();
    return _since(habits, userId, since, limit);
  }

  @override
  Future<List<RemoteRow>> checkInsSince(
    String userId,
    DateTime? since, {
    required int limit,
  }) async {
    _check();
    return _since(checkIns, userId, since, limit);
  }

  @override
  Future<void> uploadSharedPhoto(String objectPath, Uint8List bytes) async {
    uploadCalls++;
    _check();
    if (uploadDelay case final delay?) await Future<void>.delayed(delay);
    if (failUpload?.call(objectPath) case final error?) throw error;
    uploads[objectPath] = bytes;
  }

  @override
  Future<void> insertPost(RemoteRow row) async {
    _check();
    final duplicate = posts.values.any(
      (p) =>
          p['id'] == row['id'] ||
          (p['habit_id'] == row['habit_id'] &&
              p['checked_date'] == row['checked_date']),
    );
    // 23505 counts as done.
    if (duplicate) return;
    final checkedIn = checkIns.values.any(
      (c) =>
          c['habit_id'] == row['habit_id'] &&
          c['checked_date'] == row['checked_date'] &&
          c['deleted_at'] == null,
    );
    if (!checkedIn) {
      throw StateError('row-level security: no check-in for the post');
    }
    posts[row['id'] as String] = {...row, 'created_at': _tick()};
  }

  /// Community shares by post id: the community ids it was sent to.
  final Map<String, Set<String>> communityPosts = {};

  @override
  Future<void> shareToCommunities(
    String postId,
    List<String> communityIds,
  ) async {
    _check();
    if (!posts.containsKey(postId)) {
      throw StateError('row-level security: no such post');
    }
    (communityPosts[postId] ??= {}).addAll(communityIds);
  }

  /// When set, taking photos back throws it.
  Exception? removeFailWith;

  /// Every removal that went through: the habit and day, null for all days.
  final List<(String, String?)> removals = [];

  @override
  Future<void> removeSharedPhotos({
    required String userId,
    required String habitId,
    String? date,
  }) async {
    _check();
    if (removeFailWith case final error?) throw error;
    removals.add((habitId, date));
    posts.removeWhere(
      (id, p) =>
          p['habit_id'] == habitId &&
          (date == null || p['checked_date'] == date),
    );
    uploads.removeWhere(
      (path, _) => path.startsWith('$userId/${habitId}_${date ?? ''}'),
    );
  }
}
