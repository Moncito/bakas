import 'dart:async';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/media/photo_store.dart';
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
/// * again after [retryAfter] when a run was offline or failed.
///
/// Runs never overlap; a request during a run queues one more.
class SyncController {
  SyncController({
    required SyncEngine engine,
    this.debounce = const Duration(seconds: 2),
    this.retryAfter = const Duration(minutes: 1),
  }) : _engine = engine;

  final SyncEngine _engine;
  final Duration debounce;
  final Duration retryAfter;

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
    unawaited(syncNow());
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
      outcome = await _engine.sync();
    } while (_again && outcome == SyncOutcome.synced);
    status.value = outcome;
    _running = null;
    if (outcome != SyncOutcome.synced) {
      _retryTimer = Timer(retryAfter, () => unawaited(syncNow()));
    }
    return outcome;
  }

  void dispose() {
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    unawaited(_changes?.cancel());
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
      final controller = SyncController(
        engine: SyncEngine(
          db: ref.watch(appDatabaseProvider),
          remote: remote,
          userId: user.userId,
          readPhoto: (path) async {
            final root = await ref.read(documentsDirectoryProvider.future);
            final file = resolvePhoto(root, path);
            return file.existsSync() ? file.readAsBytes() : null;
          },
        ),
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
