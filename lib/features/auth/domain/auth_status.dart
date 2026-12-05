import 'package:freezed_annotation/freezed_annotation.dart';

part 'auth_status.freezed.dart';

/// Where the current user is in the sign-in flow.
///
/// Derived from the locally stored session, so it is known offline.
@freezed
sealed class AuthStatus with _$AuthStatus {
  /// No session: only the Get started screens are reachable.
  const factory AuthStatus.signedOut() = SignedOut;

  /// Signed in but has not picked a username yet.
  const factory AuthStatus.needsUsername({required String userId}) =
      NeedsUsername;

  /// Signed in and onboarded.
  const factory AuthStatus.signedIn({
    required String userId,
    required String username,
  }) = SignedIn;
}
