import 'dart:async';
import 'dart:io';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/sync/sync_remote.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// How a sync run ended.
enum SyncOutcome {
  /// Everything pending was pushed and the server's changes pulled.
  synced,

  /// No connection; nothing lost, the next run picks up where this left.
  offline,

  /// Anything else (logged). Also retried by the next run.
  failed,
}

/// One sync run for one user: push what changed on the device, then pull
/// what changed on the server (PROJECT_PLAN.md §5.2).
///
/// Only habits and the fact a day was checked in leave the phone; notes,
/// photos and mood never do (§5.1). Safe to run any time and any number of
/// times: every step is idempotent and last write wins on `updatedAt`.
class SyncEngine {
  SyncEngine({
    required this.db,
    required this.remote,
    required this.userId,
    this.pageSize = 500,
    this.pushChunk = 200,
  });

  final AppDatabase db;
  final SyncRemote remote;
  final String userId;

  /// Rows asked for per pull request.
  final int pageSize;

  /// Rows sent per push request.
  final int pushChunk;

  /// Pulls look back this far before the stored cursor, so a write that
  /// committed late (a slow transaction on the server) is not skipped.
  /// Re-applying a row is harmless.
  static const Duration pullOverlap = Duration(minutes: 1);

  String _cursorKey(String table) => 'sync.cursor.$table.$userId';

  Future<SyncOutcome> sync() async {
    try {
      await _pushProfile();
      // Habits first: check-ins point at them on both sides.
      await _pushHabits();
      await _pushCheckIns();
      await _pull(
        'habits',
        (since, {required limit}) =>
            remote.habitsSince(userId, since, limit: limit),
        (rows) =>
            db.syncDao.applyRemoteHabits(rows.map(habitFromRemote).toList()),
      );
      await _pull(
        'check_ins',
        (since, {required limit}) =>
            remote.checkInsSince(userId, since, limit: limit),
        (rows) => db.syncDao.applyRemoteCheckIns(
          rows.map(checkInFromRemote).toList(),
        ),
      );
      await _pullProfile();
      return SyncOutcome.synced;
    } on Object catch (error) {
      if (isOfflineError(error)) return SyncOutcome.offline;
      debugPrint('Sync failed: $error');
      return SyncOutcome.failed;
    }
  }

  /// A profile edit made on this phone goes up first, so the pull below
  /// can't undo it.
  Future<void> _pushProfile() async {
    final pending = await db.profilesDao.pendingProfile(userId);
    if (pending == null) return;
    await remote.updateProfile(userId, profileToRemote(pending));
    await db.profilesDao.markPushed(userId, pending.updatedAt);
  }

  Future<void> _pullProfile() async {
    final row = await remote.fetchProfile(userId);
    if (row == null) return;
    await db.profilesDao.applyRemote(
      userId: userId,
      displayName: row['display_name'] as String?,
      bio: row['bio'] as String?,
      squareLight: squareLightFromRemote(row['square_light']),
      gridPublic: row['grid_public'] as bool? ?? true,
      updatedAt: _utc(row['updated_at']),
    );
  }

  Future<void> _pushHabits() async {
    final pending = await db.syncDao.pendingHabits(userId);
    for (var i = 0; i < pending.length; i += pushChunk) {
      final chunk = pending.skip(i).take(pushChunk).toList();
      await remote.upsertHabits(chunk.map(habitToRemote).toList());
      await db.syncDao.markHabitsSynced(chunk.map((h) => (h.id, h.updatedAt)));
    }
  }

  Future<void> _pushCheckIns() async {
    final pending = await db.syncDao.pendingCheckIns(userId);
    for (var i = 0; i < pending.length; i += pushChunk) {
      final chunk = pending.skip(i).take(pushChunk).toList();
      await remote.upsertCheckIns(chunk.map(checkInToRemote).toList());
      await db.syncDao.markCheckInsSynced(
        chunk.map((c) => (c.id, c.updatedAt)),
      );
    }
  }

  Future<void> _pull(
    String table,
    Future<List<RemoteRow>> Function(DateTime?, {required int limit}) fetch,
    Future<void> Function(List<RemoteRow>) apply,
  ) async {
    final key = _cursorKey(table);
    final cursor = await db.syncDao.cursor(key);
    var since = cursor?.subtract(pullOverlap);
    var newest = cursor;
    while (true) {
      final rows = await fetch(since, limit: pageSize);
      if (rows.isEmpty) break;
      await apply(rows);
      final last = DateTime.parse(rows.last['synced_at'] as String).toUtc();
      if (newest == null || last.isAfter(newest)) newest = last;
      if (rows.length < pageSize) break;
      since = last;
    }
    if (newest != null && newest != cursor) {
      await db.syncDao.setCursor(key, newest);
    }
  }
}

/// Whether [error] means "no connection" rather than a real failure.
///
/// Supabase surfaces lost connections as `dart:io` errors or as the http
/// package's `ClientException` (not a direct dependency, so matched by
/// name).
bool isOfflineError(Object error) =>
    error is SocketException ||
    error is TimeoutException ||
    error is HandshakeException ||
    error is AuthRetryableFetchException ||
    error.runtimeType.toString() == 'ClientException';

DateTime _utc(Object? value) => DateTime.parse(value! as String).toUtc();

DateTime? _utcOrNull(Object? value) => value == null ? null : _utc(value);

String? _iso(DateTime? value) => value?.toUtc().toIso8601String();

/// The editable profile fields as the server stores them.
RemoteRow profileToRemote(ProfileRow p) => {
  'display_name': p.displayName,
  'bio': p.bio,
  'square_light': p.squareLight.name,
  'grid_public': p.gridPublic,
};

/// A server `square_light`, amber for anything unknown.
SquareLight squareLightFromRemote(Object? value) =>
    SquareLight.values.where((l) => l.name == value).firstOrNull ??
    SquareLight.amber;

/// What of a habit goes to the server.
RemoteRow habitToRemote(HabitRow h) => {
  'id': h.id,
  'user_id': h.userId,
  'name': h.name,
  'icon': h.icon,
  'color': h.color,
  'frequency': h.frequency.name,
  'custom_days': h.customDays,
  'is_active': h.isActive,
  'created_at': _iso(h.createdAt),
  'updated_at': _iso(h.updatedAt),
  'deleted_at': _iso(h.deletedAt),
};

/// A server habit as a row for the device.
HabitsCompanion habitFromRemote(RemoteRow r) => HabitsCompanion(
  id: Value(r['id'] as String),
  userId: Value(r['user_id'] as String),
  name: Value(r['name'] as String),
  icon: Value(r['icon'] as String),
  color: Value(r['color'] as String),
  frequency: Value(HabitFrequency.values.byName(r['frequency'] as String)),
  customDays: Value(
    (r['custom_days'] as List<dynamic>?)?.map((d) => d as int).toList(),
  ),
  isActive: Value(r['is_active'] as bool),
  createdAt: Value(_utc(r['created_at'])),
  updatedAt: Value(_utc(r['updated_at'])),
  deletedAt: Value(_utcOrNull(r['deleted_at'])),
);

/// What of a check-in goes to the server: whether it's a streak freeze, but
/// never the note, photo or mood.
RemoteRow checkInToRemote(CheckInRow c) => {
  'id': c.id,
  'habit_id': c.habitId,
  'user_id': c.userId,
  'checked_date': c.checkedDate,
  'frozen': c.frozen,
  'created_at': _iso(c.createdAt),
  'updated_at': _iso(c.updatedAt),
  'deleted_at': _iso(c.deletedAt),
};

/// A server check-in as a row for the device (no private fields).
CheckInsCompanion checkInFromRemote(RemoteRow r) => CheckInsCompanion(
  id: Value(r['id'] as String),
  habitId: Value(r['habit_id'] as String),
  userId: Value(r['user_id'] as String),
  checkedDate: Value(r['checked_date'] as String),
  frozen: Value(r['frozen'] as bool? ?? false),
  createdAt: Value(_utc(r['created_at'])),
  updatedAt: Value(_utc(r['updated_at'])),
  deletedAt: Value(_utcOrNull(r['deleted_at'])),
);
