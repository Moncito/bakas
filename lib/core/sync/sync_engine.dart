import 'dart:async';
import 'dart:io';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/db/tables/shared_photos.dart' show communityIdsOf;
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

/// How uploading one shared photo on its own ended
/// ([SyncEngine.uploadSharedPhoto]).
enum PhotoUpload {
  /// Uploaded and posted (now or earlier).
  uploaded,

  /// Not tried: low-data mode waits for Wi-Fi. Still queued.
  waitingForWifi,

  /// No connection. Still queued.
  offline,

  /// The upload took too long (a weak signal). Still queued.
  timedOut,

  /// Anything else: the server said no (logged). Still queued.
  failed,

  /// Nothing to upload: the check-in or the photo is gone.
  gone,
}

enum _Upload { uploaded, notYet, gone }

/// One sync run for one user: push what changed on the device, then pull
/// what changed on the server (PROJECT_PLAN.md §5.2).
///
/// Only habits, the fact a day was checked in and the photos the user
/// chose to share with friends leave the phone; notes, mood and every other
/// photo never do (§5.1). Safe to run any time and any number of times:
/// every step is idempotent and last write wins on `updatedAt`.
class SyncEngine {
  SyncEngine({
    required this.db,
    required this.remote,
    required this.userId,
    required this.readPhoto,
    Future<bool> Function()? mayUploadPhotos,
    this.photoUploadTimeout = const Duration(seconds: 45),
    this.pageSize = 500,
    this.pushChunk = 200,
    this.clock = DateTime.now,
  }) : mayUploadPhotos = mayUploadPhotos ?? _always;

  static Future<bool> _always() async => true;

  final AppDatabase db;
  final SyncRemote remote;
  final String userId;

  /// The bytes of a stored photo (a path relative to the documents folder,
  /// see `PhotoStore`), or null when the file is gone.
  final Future<Uint8List?> Function(String relativePath) readPhoto;

  final DateTime Function() clock;

  /// The Wi-Fi gate (low-data mode, PROJECT_PLAN.md §6.3): whether shared
  /// photos may upload now. Everything else syncs either way.
  final Future<bool> Function() mayUploadPhotos;

  /// How long a photo uploaded on its own ([uploadSharedPhoto]) may take
  /// before it counts as timed out (a weak signal).
  final Duration photoUploadTimeout;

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
      // First, so nothing else can hold up what the user took back.
      final removed = await _removeSharedPhotos();
      await _pushProfile();
      // Habits first: check-ins point at them on both sides.
      await _pushHabits();
      await _pushCheckIns();
      // After check-ins: a post needs its check-in on the server.
      await _pushSharedPhotos();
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
      return removed ? SyncOutcome.synced : SyncOutcome.failed;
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

  /// Takes the photos the user stopped sharing off the server now. Never
  /// throws; what fails stays queued for the next run.
  Future<SyncOutcome> removeSharedPhotos() async {
    try {
      return await _removeSharedPhotos()
          ? SyncOutcome.synced
          : SyncOutcome.failed;
    } on Object catch (error) {
      if (isOfflineError(error)) return SyncOutcome.offline;
      debugPrint('Removing shared photos failed: $error');
      return SyncOutcome.failed;
    }
  }

  /// Whether every queued removal is done; throws only when offline.
  Future<bool> _removeSharedPhotos() async {
    var done = true;
    for (final removal in await db.sharedPhotosDao.removals(userId)) {
      try {
        await _removeOne(removal);
      } on Object catch (error) {
        if (isOfflineError(error)) rethrow;
        done = false;
        debugPrint('Removing a shared photo failed: $error');
      }
    }
    return done;
  }

  Future<void> _removeOne(PhotoRemovalRow removal) async {
    await remote.removeSharedPhotos(
      userId: userId,
      habitId: removal.habitId,
      date: removal.date.isEmpty ? null : removal.date,
    );
    await db.sharedPhotosDao.markRemoved(removal);
  }

  /// Uploads the photos the user chose to share and posts them, once their
  /// check-in is on the server. A row whose check-in or photo is gone is
  /// dropped; one that fails stays queued for the next run. Nothing goes
  /// while the Wi-Fi gate ([mayUploadPhotos]) is shut: the rows wait.
  Future<void> _pushSharedPhotos() async {
    final pending = await db.sharedPhotosDao.pending(userId);
    if (pending.isEmpty || !await mayUploadPhotos()) return;
    for (final shared in pending) {
      try {
        await _uploadOne(shared);
      } on Object catch (error) {
        if (isOfflineError(error)) rethrow;
        // Kept: the next run tries again.
        debugPrint('Sharing a photo failed: $error');
      }
    }
  }

  /// Uploads the queued shared photo [id] now: pushes its habit and
  /// check-in first if needed, then the photo, then the post. Through the
  /// Wi-Fi gate unless [force] ("Retry now"). Never throws.
  Future<PhotoUpload> uploadSharedPhoto(String id, {bool force = false}) async {
    final shared = await db.sharedPhotosDao.byId(id);
    if (shared == null) return PhotoUpload.gone;
    if (shared.uploadedAt != null) return PhotoUpload.uploaded;
    if (!force && !await mayUploadPhotos()) return PhotoUpload.waitingForWifi;
    try {
      // The post needs its check-in on the server.
      await _pushHabits();
      await _pushCheckIns();
      return switch (await _uploadOne(shared, timeout: photoUploadTimeout)) {
        _Upload.uploaded => PhotoUpload.uploaded,
        _Upload.gone => PhotoUpload.gone,
        // The check-in was pushed above, so this means it couldn't be.
        _Upload.notYet => PhotoUpload.failed,
      };
    } on TimeoutException {
      return PhotoUpload.timedOut;
    } on Object catch (error) {
      if (isOfflineError(error)) return PhotoUpload.offline;
      debugPrint('Sharing a photo failed: $error');
      return PhotoUpload.failed;
    }
  }

  /// Uploads one queued photo and posts it; throws when that fails.
  Future<_Upload> _uploadOne(SharedPhotoRow shared, {Duration? timeout}) async {
    final checkIn = await db.syncDao.checkInOn(shared.habitId, shared.date);
    if (checkIn == null || checkIn.deletedAt != null) {
      await db.sharedPhotosDao.remove(shared.id);
      return _Upload.gone;
    }
    // Not on the server yet (pushed by a later run).
    if (!db.syncDao.isPushed(checkIn)) return _Upload.notYet;
    final bytes = await _readPhoto(shared.photoPath);
    if (bytes == null) {
      await db.sharedPhotosDao.remove(shared.id);
      return _Upload.gone;
    }
    // Shared again after being taken back: the old one goes first.
    for (final removal in await db.sharedPhotosDao.removals(userId)) {
      if (removal.habitId == shared.habitId && removal.date == shared.date) {
        await _removeOne(removal);
      }
    }
    final objectPath = sharedPhotoObjectPath(
      userId: userId,
      habitId: shared.habitId,
      date: shared.date,
    );
    final upload = remote.uploadSharedPhoto(objectPath, bytes);
    await (timeout == null ? upload : upload.timeout(timeout));
    await remote.insertPost({
      'id': shared.id,
      'habit_id': shared.habitId,
      'checked_date': shared.date,
      'photo_path': objectPath,
    });
    final communities = communityIdsOf(shared.communityIds);
    if (communities.isNotEmpty) {
      await remote.shareToCommunities(shared.id, communities);
    }
    await db.sharedPhotosDao.markUploaded(shared.id, clock());
    return _Upload.uploaded;
  }

  Future<Uint8List?> _readPhoto(String path) async {
    try {
      return await readPhoto(path);
    } on FileSystemException {
      return null;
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

/// Where a shared photo lives in the `shared-photos` bucket:
/// `<user_id>/<habit_id>_<day>.jpg`.
String sharedPhotoObjectPath({
  required String userId,
  required String habitId,
  required String date,
}) => '$userId/${habitId}_$date.jpg';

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
