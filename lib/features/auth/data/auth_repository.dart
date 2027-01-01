import 'dart:async';
import 'dart:io';

import 'package:bakas/core/supabase/supabase_providers.dart';
import 'package:bakas/core/sync/sync_remote.dart' show sharedPhotosBucket;
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/auth/domain/username.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'auth_repository.g.dart';

/// Metadata key mirrored by the `claim_username` database function.
const String usernameMetadataKey = 'username';

/// Email one-time-code sign-in, sign-out, username claim and the current
/// [AuthStatus]. The only place in the app that talks to Supabase Auth.
class AuthRepository {
  AuthRepository(this._client, {DateTime Function() now = DateTime.now})
    : _now = now;

  final SupabaseClient _client;
  final DateTime Function() _now;

  /// The account app store reviewers use. They can't receive emailed codes,
  /// so the `review-sign-in` Edge Function checks a fixed one, which only
  /// the server knows. It opens this account and no other.
  static const String reviewEmail = 'review@bakas.example';

  static bool _isReview(String email) =>
      email.trim().toLowerCase() == reviewEmail;

  GoTrueClient get _auth => _client.auth;

  /// Status from the session stored on the device. Works offline.
  AuthStatus get currentStatus => statusFromSession(_auth.currentSession);

  /// Emits whenever the status changes (sign-in, sign-out, username claim).
  Stream<AuthStatus> watchStatus() => _auth.onAuthStateChange
      .map((state) => statusFromSession(state.session))
      .distinct();

  /// Sends a 6-digit sign-in code to [email]. Creates the account if needed.
  /// Nothing is sent to [reviewEmail]: its code is fixed.
  Future<void> sendEmailCode(String email) async {
    if (_isReview(email)) return;
    await _guard(() => _auth.signInWithOtp(email: email.trim()));
  }

  /// Signs in with the [code] sent to [email].
  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) => _guard(() async {
    if (_isReview(email)) return _verifyReviewCode(code.trim());
    await _auth.verifyOTP(
      type: OtpType.email,
      email: email.trim(),
      token: code.trim(),
    );
  });

  Future<void> _verifyReviewCode(String code) async {
    final response = await _client.functions.invoke(
      'review-sign-in',
      body: {'code': code, 'today': LocalDate.fromDateTime(_now()).iso},
    );
    final data = response.data as Map<String, dynamic>;
    await _auth.verifyOTP(
      type: OtpType.email,
      tokenHash: data['token_hash'] as String,
    );
  }

  /// Whether nobody has claimed [username] yet. Needs the network; throws
  /// [NetworkFailure] offline.
  Future<bool> isUsernameAvailable(String username) => _guard(() async {
    final rows = await _client
        .from('users')
        .select('id')
        .eq('username', Username.normalize(username))
        .limit(1);
    return rows.isEmpty;
  });

  /// Claims [username] for the signed-in user (and sets [displayName] when
  /// given), then refreshes the session so [currentStatus] becomes
  /// [SignedIn].
  Future<void> claimUsername(String username, {String? displayName}) async {
    if (Username.validate(username) != null) throw const UsernameInvalid();
    await _guard(() async {
      await _client.rpc<void>(
        'claim_username',
        params: {'new_username': Username.normalize(username)},
      );
      final name = displayName?.trim() ?? '';
      final userId = _auth.currentUser?.id;
      if (name.isNotEmpty && userId != null) {
        await _client
            .from('users')
            .update({'display_name': name})
            .eq('id', userId);
      }
      await _auth.refreshSession();
    });
  }

  /// Deletes the signed-in user's account and, by cascade, all their data
  /// on the server (`delete_my_account`). Needs the network; throws
  /// [NetworkFailure] offline.
  ///
  /// The photos they shared with friends go first: Storage objects don't
  /// cascade. If that fails, the account stays and this throws, so the
  /// user can try again.
  ///
  /// Doesn't sign out: the caller erases this phone's data first, then
  /// calls [signOut] (see `AccountDeletion`).
  Future<void> deleteAccount() => _guard(() async {
    final userId = _auth.currentUser?.id;
    if (userId != null) await _removeSharedPhotos(userId);
    await _client.rpc<void>('delete_my_account');
  });

  /// Objects listed or removed per Storage request (Storage's maximum).
  static const int storagePage = 1000;

  /// Removes everything in [userId]'s `shared-photos` folder.
  Future<void> _removeSharedPhotos(String userId) async {
    final bucket = _client.storage.from(sharedPhotosBucket);
    final paths = <String>[];
    for (var offset = 0; ; offset += storagePage) {
      final page = await bucket.list(
        path: userId,
        searchOptions: SearchOptions(limit: storagePage, offset: offset),
      );
      paths.addAll(page.map((file) => '$userId/${file.name}'));
      if (page.length < storagePage) break;
    }
    for (var i = 0; i < paths.length; i += storagePage) {
      await bucket.remove(paths.skip(i).take(storagePage).toList());
    }
  }

  /// Signs out on this device. Local data handling comes with Drift.
  Future<void> signOut() => _guard(_auth.signOut);

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw mapAuthException(e);
    } on PostgrestException catch (e) {
      throw mapPostgrestException(e);
    } on FunctionException catch (e) {
      throw switch (e.status) {
        401 => const InvalidCode(),
        429 => const RateLimited(),
        _ => UnknownAuthFailure(e),
      };
    } on StorageException catch (e) {
      throw UnknownAuthFailure(e);
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    }
  }
}

/// Derives [AuthStatus] from a Supabase [Session].
AuthStatus statusFromSession(Session? session) {
  if (session == null) return const SignedOut();
  final user = session.user;
  final username = user.userMetadata?[usernameMetadataKey];
  if (username is String && username.isNotEmpty) {
    return SignedIn(userId: user.id, username: username);
  }
  return NeedsUsername(userId: user.id);
}

/// Maps Supabase Auth errors to [AuthFailure]s.
AuthFailure mapAuthException(AuthException e) {
  if (e is AuthRetryableFetchException) return const NetworkFailure();
  return switch (e.code) {
    'otp_expired' || 'invalid_credentials' => const InvalidCode(),
    'email_address_invalid' || 'validation_failed' => const InvalidEmail(),
    'over_email_send_rate_limit' ||
    'over_request_rate_limit' => const RateLimited(),
    _ when e.statusCode == '429' => const RateLimited(),
    _ => UnknownAuthFailure(e),
  };
}

/// Maps `claim_username` database errors to [AuthFailure]s.
AuthFailure mapPostgrestException(PostgrestException e) {
  return switch (e.code) {
    '23505' => const UsernameTaken(),
    '23514' => const UsernameInvalid(),
    _ => UnknownAuthFailure(e),
  };
}

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) =>
    AuthRepository(ref.watch(supabaseClientProvider));
