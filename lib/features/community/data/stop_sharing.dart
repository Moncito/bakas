import 'dart:async';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/sync/sync_controller.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How "Stop sharing" ended, as far as the user needs to know.
enum StopSharingResult {
  /// Nobody sees the photo any more.
  done,

  /// No connection: it happens by itself once there is one.
  whenOnline,

  /// The server didn't answer well: Bakas keeps trying.
  keepsTrying,
}

/// How long "Stop sharing" waits for the server before it says it will
/// finish later (a weak signal).
const Duration stopSharingPatience = Duration(seconds: 10);

/// Takes back the photo shared for a habit on a day (PROJECT_PLAN §5.1).
/// Saved on the phone first, then done on the server; offline, sync does it
/// later. The check-in and the photo on the phone stay.
final Provider<StopSharing> stopSharingProvider = Provider<StopSharing>(
  StopSharing.new,
);

/// See [stopSharingProvider].
class StopSharing {
  StopSharing(this._ref);

  final Ref _ref;

  /// [onServer]: the photo is known to be there (the list of shared photos),
  /// even if this phone didn't upload it.
  Future<StopSharingResult> call({
    required String habitId,
    required LocalDate date,
    bool onServer = false,
  }) async {
    final user = _ref.read(signedInUserProvider);
    if (user == null) return StopSharingResult.done;
    final uploaded = await _ref
        .read(appDatabaseProvider)
        .sharedPhotosDao
        .stopSharing(userId: user.userId, habitId: habitId, date: date);
    // None in demo mode: nothing was ever uploaded.
    final sync = _ref.read(syncControllerProvider);
    if (sync == null) return StopSharingResult.done;
    final removing = sync.removeSharedPhotos();
    if (!uploaded && !onServer) {
      // It was still waiting here, so it never went up.
      unawaited(removing);
      return StopSharingResult.done;
    }
    final outcome = await removing.timeout(
      stopSharingPatience,
      onTimeout: () => SyncOutcome.offline,
    );
    return switch (outcome) {
      SyncOutcome.synced => StopSharingResult.done,
      SyncOutcome.offline => StopSharingResult.whenOnline,
      SyncOutcome.failed => StopSharingResult.keepsTrying,
    };
  }
}
