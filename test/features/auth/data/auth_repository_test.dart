import 'dart:async';
import 'dart:io';

import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _MockFunctionsClient extends Mock implements FunctionsClient {}

class _MockStorageClient extends Mock implements SupabaseStorageClient {}

class _MockBucket extends Mock implements StorageFileApi {}

FileObject _file(String name) => FileObject(
  name: name,
  bucketId: 'shared-photos',
  owner: 'u1',
  id: name,
  updatedAt: null,
  createdAt: null,
  lastAccessedAt: null,
  metadata: null,
  buckets: null,
);

/// Stands in for the awaitable builder returned by `SupabaseClient.rpc`.
class _FakeRpc<T> extends Fake implements PostgrestFilterBuilder<T> {
  _FakeRpc(this._result);

  final Future<T> _result;

  @override
  Future<R> then<R>(
    FutureOr<R> Function(T value) onValue, {
    Function? onError,
  }) => _result.then(onValue, onError: onError);
}

Session _session({Map<String, dynamic>? metadata}) => Session(
  accessToken: 'token',
  tokenType: 'bearer',
  user: User(
    id: 'u1',
    appMetadata: const {},
    userMetadata: metadata,
    aud: 'authenticated',
    createdAt: '2026-12-06T00:00:00Z',
  ),
);

void main() {
  late _MockSupabaseClient client;
  late _MockGoTrueClient auth;
  late AuthRepository repository;

  setUpAll(() => registerFallbackValue(OtpType.email));

  setUp(() {
    client = _MockSupabaseClient();
    auth = _MockGoTrueClient();
    when(() => client.auth).thenReturn(auth);
    repository = AuthRepository(client);
  });

  group('statusFromSession', () {
    test('no session is signed out', () {
      expect(statusFromSession(null), const AuthStatus.signedOut());
    });

    test('session without a username needs one', () {
      expect(
        statusFromSession(_session()),
        const AuthStatus.needsUsername(userId: 'u1'),
      );
      expect(
        statusFromSession(_session(metadata: {'username': ''})),
        const AuthStatus.needsUsername(userId: 'u1'),
      );
    });

    test('session with a username is signed in', () {
      expect(
        statusFromSession(_session(metadata: {'username': 'sainty'})),
        const AuthStatus.signedIn(userId: 'u1', username: 'sainty'),
      );
    });
  });

  group('AuthRepository', () {
    test('currentStatus reads the stored session', () {
      when(() => auth.currentSession).thenReturn(_session());

      expect(
        repository.currentStatus,
        const AuthStatus.needsUsername(userId: 'u1'),
      );
    });

    test('watchStatus maps auth events and skips repeats', () async {
      final events = StreamController<AuthState>();
      when(() => auth.onAuthStateChange).thenAnswer((_) => events.stream);

      final statuses = repository.watchStatus().take(3).toList();
      events
        ..add(const AuthState(AuthChangeEvent.initialSession, null))
        ..add(AuthState(AuthChangeEvent.signedIn, _session()))
        ..add(AuthState(AuthChangeEvent.tokenRefreshed, _session()))
        ..add(
          AuthState(
            AuthChangeEvent.userUpdated,
            _session(metadata: {'username': 'sainty'}),
          ),
        );

      expect(await statuses, const [
        AuthStatus.signedOut(),
        AuthStatus.needsUsername(userId: 'u1'),
        AuthStatus.signedIn(userId: 'u1', username: 'sainty'),
      ]);
      await events.close();
    });

    test('sendEmailCode sends a code to the trimmed email', () async {
      when(
        () => auth.signInWithOtp(email: any(named: 'email')),
      ).thenAnswer((_) async {});

      await repository.sendEmailCode('  sainty@example.com ');

      verify(() => auth.signInWithOtp(email: 'sainty@example.com')).called(1);
    });

    test('verifyEmailCode verifies an email OTP', () async {
      when(
        () => auth.verifyOTP(
          type: any(named: 'type'),
          email: any(named: 'email'),
          token: any(named: 'token'),
        ),
      ).thenAnswer((_) async => AuthResponse());

      await repository.verifyEmailCode(
        email: 'sainty@example.com',
        code: ' 123456 ',
      );

      verify(
        () => auth.verifyOTP(
          type: OtpType.email,
          email: 'sainty@example.com',
          token: '123456',
        ),
      ).called(1);
    });

    test(
      'claimUsername calls claim_username and refreshes the session',
      () async {
        when(
          () => client.rpc<void>(any(), params: any(named: 'params')),
        ).thenAnswer((_) => _FakeRpc<void>(Future.value()));
        when(
          () => auth.refreshSession(),
        ).thenAnswer((_) async => AuthResponse());

        await repository.claimUsername(' Sainty ');

        verifyInOrder([
          () => client.rpc<void>(
            'claim_username',
            params: {'new_username': 'sainty'},
          ),
          () => auth.refreshSession(),
        ]);
      },
    );

    test(
      'claimUsername rejects an invalid name without calling the server',
      () {
        expect(
          () => repository.claimUsername('a b'),
          throwsA(isA<UsernameInvalid>()),
        );
        verifyNever(
          () => client.rpc<void>(any(), params: any(named: 'params')),
        );
      },
    );

    test('claimUsername reports a taken name', () {
      when(
        () => client.rpc<void>(any(), params: any(named: 'params')),
      ).thenAnswer(
        (_) => _FakeRpc<void>(
          Future.error(const PostgrestException(message: 'dup', code: '23505')),
        ),
      );

      expect(
        () => repository.claimUsername('sainty'),
        throwsA(isA<UsernameTaken>()),
      );
    });

    test('network errors become NetworkFailure', () {
      when(
        () => auth.signInWithOtp(email: any(named: 'email')),
      ).thenThrow(const SocketException('offline'));

      expect(
        () => repository.sendEmailCode('sainty@example.com'),
        throwsA(isA<NetworkFailure>()),
      );
    });

    test('signOut signs out', () async {
      when(() => auth.signOut()).thenAnswer((_) async {});

      await repository.signOut();

      verify(() => auth.signOut()).called(1);
    });
  });

  group('store review sign-in', () {
    late _MockFunctionsClient functions;

    setUp(() {
      functions = _MockFunctionsClient();
      when(() => client.functions).thenReturn(functions);
      repository = AuthRepository(
        client,
        now: () => DateTime(2027, 1, 2, 23, 30),
      );
    });

    test('sends no email to the review account', () async {
      await repository.sendEmailCode(' Review@bakas.example ');

      verifyNever(() => auth.signInWithOtp(email: any(named: 'email')));
    });

    test('trades the fixed code for a session', () async {
      when(
        () => functions.invoke(any(), body: any(named: 'body')),
      ).thenAnswer(
        (_) async => const FunctionResponse(
          data: <String, dynamic>{'token_hash': 'hash'},
          status: 200,
        ),
      );
      when(
        () => auth.verifyOTP(
          type: any(named: 'type'),
          tokenHash: any(named: 'tokenHash'),
        ),
      ).thenAnswer((_) async => AuthResponse());

      await repository.verifyEmailCode(
        email: 'review@bakas.example',
        code: '123456',
      );

      verify(
        () => functions.invoke(
          'review-sign-in',
          body: {'code': '123456', 'today': '2027-01-02'},
        ),
      ).called(1);
      verify(
        () => auth.verifyOTP(type: OtpType.email, tokenHash: 'hash'),
      ).called(1);
    });

    for (final (status, failure) in [
      (401, isA<InvalidCode>()),
      (429, isA<RateLimited>()),
      (500, isA<UnknownAuthFailure>()),
    ]) {
      test('a $status from the function signs nobody in', () async {
        when(
          () => functions.invoke(any(), body: any(named: 'body')),
        ).thenThrow(FunctionException(status: status));

        await expectLater(
          repository.verifyEmailCode(
            email: 'review@bakas.example',
            code: '000000',
          ),
          throwsA(failure),
        );
        verifyNever(
          () => auth.verifyOTP(
            type: any(named: 'type'),
            tokenHash: any(named: 'tokenHash'),
          ),
        );
      });
    }
  });

  group('mapAuthException', () {
    test('maps known Supabase error codes', () {
      expect(
        mapAuthException(const AuthException('x', code: 'otp_expired')),
        isA<InvalidCode>(),
      );
      expect(
        mapAuthException(
          const AuthException('x', code: 'email_address_invalid'),
        ),
        isA<InvalidEmail>(),
      );
      expect(
        mapAuthException(
          const AuthException('x', code: 'over_email_send_rate_limit'),
        ),
        isA<RateLimited>(),
      );
      expect(
        mapAuthException(const AuthException('x', statusCode: '429')),
        isA<RateLimited>(),
      );
      expect(
        mapAuthException(AuthRetryableFetchException()),
        isA<NetworkFailure>(),
      );
      expect(
        mapAuthException(const AuthException('x', code: 'something_new')),
        isA<UnknownAuthFailure>(),
      );
    });
  });

  group('mapPostgrestException', () {
    test('maps unique and check violations', () {
      expect(
        mapPostgrestException(
          const PostgrestException(message: 'x', code: '23505'),
        ),
        isA<UsernameTaken>(),
      );
      expect(
        mapPostgrestException(
          const PostgrestException(message: 'x', code: '23514'),
        ),
        isA<UsernameInvalid>(),
      );
      expect(
        mapPostgrestException(
          const PostgrestException(message: 'x', code: '42501'),
        ),
        isA<UnknownAuthFailure>(),
      );
    });
  });

  group('deleteAccount', () {
    late _MockStorageClient storage;
    late _MockBucket bucket;
    late List<String> calls;

    setUpAll(() => registerFallbackValue(const SearchOptions()));

    setUp(() {
      calls = [];
      storage = _MockStorageClient();
      bucket = _MockBucket();
      when(() => client.storage).thenReturn(storage);
      when(() => storage.from('shared-photos')).thenReturn(bucket);
      when(() => auth.currentUser).thenReturn(_session().user);
      when(() => client.rpc<void>('delete_my_account')).thenAnswer((_) {
        calls.add('delete_my_account');
        return _FakeRpc<void>(Future.value());
      });
      when(() => bucket.remove(any())).thenAnswer((_) async {
        calls.add('remove');
        return [];
      });
    });

    void listing(List<String> names) =>
        when(
          () => bucket.list(
            path: 'u1',
            searchOptions: any(named: 'searchOptions'),
          ),
        ).thenAnswer((invocation) async {
          final options =
              invocation.namedArguments[#searchOptions] as SearchOptions;
          return names
              .skip(options.offset!)
              .take(options.limit!)
              .map(_file)
              .toList();
        });

    test(
      'removes every shared photo, page by page, then the account',
      () async {
        final names = [
          for (var i = 0; i < AuthRepository.storagePage + 3; i++) 'h_$i.jpg',
        ];
        listing(names);

        await repository.deleteAccount();

        final removed = verify(
          () => bucket.remove(captureAny()),
        ).captured.cast<List<String>>();
        expect(removed.expand((paths) => paths), [
          for (final name in names) 'u1/$name',
        ]);
        expect(calls, ['remove', 'remove', 'delete_my_account']);
      },
    );

    test('with nothing shared, only deletes the account', () async {
      listing([]);

      await repository.deleteAccount();

      expect(calls, ['delete_my_account']);
    });

    test('if the photos can’t be removed, the account stays', () async {
      listing(['h_1.jpg']);
      when(
        () => bucket.remove(any()),
      ).thenThrow(const StorageException('denied', statusCode: '403'));

      await expectLater(
        repository.deleteAccount(),
        throwsA(isA<UnknownAuthFailure>()),
      );
      expect(calls, isEmpty);
    });

    test('offline, nothing is deleted', () async {
      when(
        () => bucket.list(
          path: 'u1',
          searchOptions: any(named: 'searchOptions'),
        ),
      ).thenThrow(const SocketException('no route'));

      await expectLater(
        repository.deleteAccount(),
        throwsA(isA<NetworkFailure>()),
      );
      expect(calls, isEmpty);
    });
  });
}
