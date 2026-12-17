import 'dart:async';

import 'package:bakas/core/network/network_status.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/sync/sync_controller.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Why a shared photo didn't upload, as far as the phone can tell (the
/// "Upload failed" screen's status line and error code).
enum UploadFailure {
  /// The upload took too long: a weak signal (`UPLOAD_TIMEOUT`).
  weakSignal,

  /// The phone has a network but couldn't reach the server (`NETWORK`).
  noConnection,

  /// The server refused or broke (`SERVER`).
  server,
}

/// Uploads the photo shared with a check-in right away, in the background,
/// and asks for the "Upload failed" screen when that fails for a real
/// reason (PROJECT_PLAN.md §6.3):
///
/// * waiting for Wi-Fi on purpose (low-data mode) is not a failure;
/// * neither is having no network at all (the offline banner says so);
/// * a timeout, a network error while connected or a server error is —
///   and the screen is asked for once per photo.
///
/// Either way the photo stays queued and sync uploads it later.
class SharedPhotoUploads {
  SharedPhotoUploads({
    required this.upload,
    required this.network,
    required this.showFailed,
  });

  /// Uploads one queued photo (see `SyncController.uploadSharedPhoto`).
  final Future<PhotoUpload> Function(String id, {bool force}) upload;

  final NetworkStatus network;

  /// Opens the "Upload failed" screen for the queued photo `id`.
  final void Function(String id) showFailed;

  final Map<String, UploadFailure> _failures = {};
  final Set<String> _shown = {};

  /// Why [id] last failed to upload, or null if it hasn't.
  UploadFailure? failureOf(String id) => _failures[id];

  /// Right after "Light up today" with sharing on: tries [id] now (through
  /// the Wi-Fi gate) and asks for the screen if it really failed.
  Future<void> afterCheckIn(String id) async {
    final result = await upload(id);
    if (_done(result) || result == PhotoUpload.waitingForWifi) return;
    // No network at all: just queued, not worth a screen.
    final kind = await network.current();
    if (kind == NetworkKind.none) return;
    _failures[id] = _failureFor(result);
    if (_shown.add(id)) showFailed(id);
  }

  /// "Retry now": uploads [id] even on mobile data. Null when it went (or
  /// there is nothing left to upload), else why it failed again.
  Future<UploadFailure?> retry(String id) async {
    final result = await upload(id, force: true);
    if (_done(result)) {
      _failures.remove(id);
      return null;
    }
    return _failures[id] = _failureFor(result);
  }

  static bool _done(PhotoUpload result) =>
      result == PhotoUpload.uploaded || result == PhotoUpload.gone;

  static UploadFailure _failureFor(PhotoUpload result) => switch (result) {
    PhotoUpload.timedOut => UploadFailure.weakSignal,
    PhotoUpload.offline => UploadFailure.noConnection,
    _ => UploadFailure.server,
  };
}

/// [SharedPhotoUploads] for the signed-in user, or null with no sync (demo
/// mode, widget tests). `BakasApp` watches it so it lives as long as sync.
final Provider<SharedPhotoUploads?> sharedPhotoUploadsProvider =
    Provider.autoDispose<SharedPhotoUploads?>((ref) {
      final controller = ref.watch(syncControllerProvider);
      if (controller == null) return null;
      return SharedPhotoUploads(
        upload: controller.uploadSharedPhoto,
        network: ref.watch(networkStatusProvider),
        showFailed: (id) => showUploadFailed(ref.read(appRouterProvider), id),
      );
    });

/// Pushes "Upload failed" for the queued photo [id] over whatever is open
/// (it's an important notice). Over CheckInDone, "Wait for Wi-Fi" then goes
/// on to where CheckInDone leads.
void showUploadFailed(GoRouter router, String id) {
  final overDone = router.state.name == AppRoute.checkInDone.name;
  unawaited(
    router.pushNamed<void>(
      AppRoute.uploadFailed.name,
      pathParameters: {RouteParams.sharedPhotoId: id},
      queryParameters: {if (overDone) 'done': 'true'},
    ),
  );
}
