import 'dart:async';

import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/auth/domain/username.dart';

/// The demo user's id in the seeded database.
const String demoUserId = 'demo-user';

/// The demo user's username (greeted as "Sainty").
const String demoUsername = 'sainty';

/// An [AuthRepository] for demo mode that never talks to Supabase.
///
/// Signed in as the demo user, or — [DemoAuthRepository.fresh] — signed in
/// but still needing a username, so onboarding can be walked through. Every
/// username is available.
class DemoAuthRepository implements AuthRepository {
  DemoAuthRepository()
    : _status = const AuthStatus.signedIn(
        userId: demoUserId,
        username: demoUsername,
      );

  /// A brand-new demo user, at the Username step.
  DemoAuthRepository.fresh()
    : _status = const AuthStatus.needsUsername(userId: demoUserId);

  AuthStatus _status;
  final _changes = StreamController<AuthStatus>.broadcast();

  @override
  AuthStatus get currentStatus => _status;

  @override
  Stream<AuthStatus> watchStatus() => _changes.stream;

  void _emit(AuthStatus status) {
    _status = status;
    _changes.add(status);
  }

  @override
  Future<void> sendEmailCode(String email) async {}

  @override
  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) async {}

  @override
  Future<bool> isUsernameAvailable(String username) async => true;

  @override
  Future<void> claimUsername(String username, {String? displayName}) async =>
      _emit(
        AuthStatus.signedIn(
          userId: demoUserId,
          username: Username.normalize(username),
        ),
      );

  /// Nothing to delete on a server; the demo data is erased on the phone.
  @override
  Future<void> deleteAccount() async {}

  @override
  Future<void> signOut() async => _emit(const AuthStatus.signedOut());
}
