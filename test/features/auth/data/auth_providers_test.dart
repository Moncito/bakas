import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_auth_repository.dart';

void main() {
  ProviderContainer containerFor(FakeAuthRepository auth) {
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);
    return container;
  }

  group('signedInUserProvider', () {
    // Regression: on screens where nothing watched the auth stream yet
    // (FirstHabit), the first read was still loading and returned null.
    test('knows the user on the very first read', () {
      final container = containerFor(FakeAuthRepository(signedInStatus));

      expect(container.read(signedInUserProvider), signedInStatus);
    });

    test('is null when signed out or still needing a username', () {
      expect(
        containerFor(FakeAuthRepository()).read(signedInUserProvider),
        isNull,
      );
      expect(
        containerFor(
          FakeAuthRepository(needsUsernameStatus),
        ).read(signedInUserProvider),
        isNull,
      );
    });

    test('follows status changes', () async {
      final auth = FakeAuthRepository(needsUsernameStatus);
      final container = containerFor(auth);
      final sub = container.listen(signedInUserProvider, (_, _) {});
      addTearDown(sub.close);
      await pumpEventQueue();

      auth.emit(const AuthStatus.signedIn(userId: 'u1', username: 'sainty'));
      await pumpEventQueue();

      expect(sub.read()?.username, 'sainty');
    });
  });
}
