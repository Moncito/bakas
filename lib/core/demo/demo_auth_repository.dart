import 'dart:async';

import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';

/// The demo user's id in the seeded database.
const String demoUserId = 'demo-user';

/// The demo user's username (greeted as "Sainty").
const String demoUsername = 'sainty';

/// An [AuthRepository] that is always signed in as the demo user and never
/// talks to Supabase. Demo mode only.
class DemoAuthRepository implements AuthRepository {
  @override
  AuthStatus get currentStatus =>
      const AuthStatus.signedIn(userId: demoUserId, username: demoUsername);

  @override
  Stream<AuthStatus> watchStatus() => const Stream.empty();

  @override
  Future<void> sendEmailCode(String email) async {}

  @override
  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) async {}

  @override
  Future<void> claimUsername(String username) async {}

  @override
  Future<void> signOut() async {}
}
