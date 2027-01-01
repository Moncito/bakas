import 'dart:async';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/network/network_status.dart';
import 'package:bakas/core/settings/low_data_mode.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:bakas/core/sync/sync_remote.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Decides when to sync, in the background, never blocking the UI (§2
/// rule 9):
///
/// * when the user is signed in (app start),
/// * when the app comes back to the foreground,
/// * shortly after a local change ([debounce]), if anything is pending,
/// * again after [retryAfter] when a run was offline or failed,
/// * when the phone joins Wi-Fi (`networkChanges`) and something waits —
///   shared photos held back by low-data mode go then.
///
/// Runs never overlap; a request during a run queues one more. Uploading
/// one photo ([uploadSharedPhoto]) or taking some back
/// ([removeSharedPhotos]) on its own takes turns with runs too.
class SyncController {
  SyncController({
    required SyncEngine engine,
    Stream<NetworkKind>? networkChanges,
    this.debounce = const Duration(seconds: 2),
    this.retryAfter = const Duration(minutes: 1),
  }) : _engine = engine,
       _networkChanges = networkChanges;

  final SyncEngine _engine;
  final Stream<NetworkKind>? _networkChanges;
  final Duration debounce;
  final Duration retryAfter;

  /// The tail of the queue of engine jobs, so they never overlap.
  Future<void> _queue = Future<void>.value();
  StreamSubscription<NetworkKind>? _network;
  NetworkKind? _lastNetwork;

  Future<SyncOutcome>? _running;
  bool _again = false;
  Timer? _debounceTimer;
  Timer? _retryTimer;
  StreamSubscription<void>? _changes;
  AppLifecycleListener? _lifecycle;

  /// The outcome of the last finished run, or null before the first.
  SyncOutcome? get lastOutcome => status.value;

  /// [lastOutcome], listenable: Home shows "You're offline" from it.
  final ValueNotifier<SyncOutcome?> status = ValueNotifier(null);

  void start() {
    final db = _engine.db;
    _changes = db
        .tableUpdates(
          TableUpdateQuery.onAllTables([db.habits, db.checkIns]),
        )
        .listen((_) => _scheduleAfterChange());
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(syncNow()));
    _network = _networkChanges?.listen(_networkChanged);
    unawaited(syncNow());
  }

  /// Joining Wi-Fi starts one run if anything waits. Only the change *to*
  /// Wi-Fi counts (repeats of the same network are ignored), and a run
  /// never changes the network, so this can't loop.
  Future<void> _networkChanged(NetworkKind kind) async {
    final joinedWifi = kind.isWifi && _lastNetwork?.isWifi != true;
    _lastNetwork = kind;
    if (!joinedWifi) return;
    final db = _engine.db;
    final userId = _engine.userId;
    if (await db.sharedPhotosDao.hasPending(userId) ||
        await db.syncDao.hasPending(userId)) {
      unawaited(syncNow());
    }
  }

  /// Runs [job] after every engine job queued before it.
  Future<T> _serial<T>(Future<T> Function() job) {
    final result = _queue.then((_) => job());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Uploads the queued shared photo [id] now (after any run in progress),
  /// through low-data mode's Wi-Fi gate unless [force] ("Retry now").
  Future<PhotoUpload> uploadSharedPhoto(String id, {bool force = false}) =>
      _serial(() => _engine.uploadSharedPhoto(id, force: force));

  /// Takes the photos the user stopped sharing off the server now (after
  /// any run in progress); tries again later by itself when that fails.
  Future<SyncOutcome> removeSharedPhotos() async {
    final outcome = await _serial(_engine.removeSharedPhotos);
    if (outcome != SyncOutcome.synced && !_disposed) {
      _retryTimer?.cancel();
      _retryTimer = Timer(retryAfter, () => unawaited(syncNow()));
    }
    return outcome;
  }

  void _scheduleAfterChange() {
    // Writes made by a pull also land here; they are never pending, so the
    // check below keeps them from starting another run.
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () async {
      if (await _engine.db.syncDao.hasPending(_engine.userId)) {
        unawaited(syncNow());
      }
    });
  }

  /// Runs a sync now, or one more right after the current run.
  Future<SyncOutcome> syncNow() {
    if (_running case final running?) {
      _again = true;
      return running;
    }
    return _running = _run();
  }

  Future<SyncOutcome> _run() async {
    _retryTimer?.cancel();
    SyncOutcome outcome;
    do {
      _again = false;
      outcome = await _serial(_engine.sync);
    } while (_again && outcome == SyncOutcome.synced);
    status.value = outcome;
    _running = null;
    if (outcome != SyncOutcome.synced) {
      _retryTimer = Timer(retryAfter, () => unawaited(syncNow()));
    }
    return outcome;
  }

  bool _disposed = false;

  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    unawaited(_changes?.cancel());
    unawaited(_network?.cancel());
    _lifecycle?.dispose();
  }
}

/// Background sync for the signed-in user, or null when there is no one to
/// sync for or nowhere to sync to (demo mode, widget tests). `BakasApp`
/// watches it so it runs for as long as the app does.
final Provider<SyncController?> syncControllerProvider =
    Provider.autoDispose<SyncController?>((ref) {
      final remote = ref.watch(syncRemoteProvider);
      final user = ref.watch(signedInUserProvider);
      if (remote == null || user == null) return null;
      final db = ref.watch(appDatabaseProvider);
      final network = ref.watch(networkStatusProvider);
      final controller = SyncController(
        engine: SyncEngine(
          db: db,
          remote: remote,
          userId: user.userId,
          readPhoto: (path) async {
            final root = await ref.read(documentsDirectoryProvider.future);
            final file = resolvePhoto(root, path);
            return file.existsSync() ? file.readAsBytes() : null;
          },
          mayUploadPhotos: () async => sharedPhotosMayUpload(
            lowDataMode: await readLowDataMode(db),
            network: await network.current(),
          ),
        ),
        networkChanges: network.changes,
      )..start();
      ref.onDispose(controller.dispose);
      return controller;
    });

/// Whether the last sync found no connection — Home's "You're offline".
/// False with no sync at all (demo mode, tests) and until a run finishes.
final Provider<bool> syncOfflineProvider = Provider.autoDispose<bool>((ref) {
  final controller = ref.watch(syncControllerProvider);
  if (controller == null) return false;
  void changed() => ref.invalidateSelf();
  controller.status.addListener(changed);
  ref.onDispose(() => controller.status.removeListener(changed));
  return controller.status.value == SyncOutcome.offline;
});

/// How many of the signed-in user's check-ins wait to be pushed.
final StreamProvider<int> pendingCheckInCountProvider =
    StreamProvider.autoDispose<int>((ref) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(0);
      return ref
          .watch(appDatabaseProvider)
          .syncDao
          .watchPendingCheckInCount(user.userId);
    });
