import 'dart:async';

import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:mocktail/mocktail.dart';

/// In-memory [AuthRepository] for widget and router tests.
class FakeAuthRepository extends Fake implements AuthRepository {
  FakeAuthRepository([this._status = const AuthStatus.signedOut()]);

  AuthStatus _status;
  final _controller = StreamController<AuthStatus>.broadcast();

  @override
  AuthStatus get currentStatus => _status;

  @override
  Stream<AuthStatus> watchStatus() => _controller.stream;

  /// Simulates a sign-in, sign-out or username claim.
  void emit(AuthStatus status) {
    _status = status;
    _controller.add(status);
  }
}

const signedInStatus = AuthStatus.signedIn(userId: 'u1', username: 'sainty');
const needsUsernameStatus = AuthStatus.needsUsername(userId: 'u1');
