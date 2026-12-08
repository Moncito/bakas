import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Hand-written: riverpod_generator can't reference types made by another
// generator in the same build (freezed's `SignedIn`).

/// The current [AuthStatus], starting with the stored session (offline-safe)
/// and following every change.
final authStatusProvider = StreamProvider<AuthStatus>((ref) async* {
  final auth = ref.watch(authRepositoryProvider);
  yield auth.currentStatus;
  yield* auth.watchStatus();
});

/// The signed-in user, or null.
///
/// Until [authStatusProvider] has its first value (it streams, so a fresh
/// read is still loading), falls back to the stored session, which is known
/// synchronously and offline.
final Provider<SignedIn?> signedInUserProvider =
    Provider.autoDispose<SignedIn?>((ref) {
      final status =
          ref.watch(authStatusProvider).value ??
          ref.watch(authRepositoryProvider).currentStatus;
      return status is SignedIn ? status : null;
    });
