import 'dart:async';

import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/auth/domain/username.dart';
import 'package:mocktail/mocktail.dart';

/// In-memory [AuthRepository] for widget and router tests.
class FakeAuthRepository extends Fake implements AuthRepository {
  FakeAuthRepository([this._status = const AuthStatus.signedOut()]);

  AuthStatus _status;
  final _controller = StreamController<AuthStatus>.broadcast();

  /// Usernames someone else already has.
  Set<String> takenUsernames = {'taken'};

  /// When set, username calls fail with it (e.g. [NetworkFailure]).
  AuthFailure? failure;

  /// The last claim: username and display name.
  (String, String?)? claimed;

  bool signedOut = false;

  /// Whether [deleteAccount] reached the "server".
  bool accountDeleted = false;

  @override
  AuthStatus get currentStatus => _status;

  @override
  Stream<AuthStatus> watchStatus() => _controller.stream;

  /// Simulates a sign-in, sign-out or username claim.
  void emit(AuthStatus status) {
    _status = status;
    _controller.add(status);
  }

  /// The code [verifyEmailCode] accepts.
  static const String validCode = '123456';

  /// Every address a code was sent to, in order.
  final List<String> codesSentTo = [];

  @override
  Future<void> sendEmailCode(String email) async {
    if (failure case final failure?) throw failure;
    codesSentTo.add(email.trim());
  }

  /// Signs in as a new user (needing a username) when the code is right.
  @override
  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    if (failure case final failure?) throw failure;
    if (code.trim() != validCode) throw const InvalidCode();
    emit(needsUsernameStatus);
  }

  @override
  Future<bool> isUsernameAvailable(String username) async {
    if (failure case final failure?) throw failure;
    return !takenUsernames.contains(Username.normalize(username));
  }

  @override
  Future<void> claimUsername(String username, {String? displayName}) async {
    if (failure case final failure?) throw failure;
    final name = Username.normalize(username);
    if (takenUsernames.contains(name)) throw const UsernameTaken();
    claimed = (name, displayName);
    final userId = switch (_status) {
      NeedsUsername(:final userId) || SignedIn(:final userId) => userId,
      SignedOut() => 'u1',
    };
    emit(AuthStatus.signedIn(userId: userId, username: name));
  }

  @override
  Future<void> deleteAccount() async {
    if (failure case final failure?) throw failure;
    accountDeleted = true;
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
    emit(const AuthStatus.signedOut());
  }
}

const signedInStatus = AuthStatus.signedIn(userId: 'u1', username: 'sainty');
const needsUsernameStatus = AuthStatus.needsUsername(userId: 'u1');
