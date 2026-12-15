import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/auth_redirect.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const signedOut = AuthStatus.signedOut();
  const needsUsername = AuthStatus.needsUsername(userId: 'u1');
  const signedIn = AuthStatus.signedIn(userId: 'u1', username: 'sainty');

  final appRoutes = AppRoute.values.where(
    (r) =>
        !signedOutRoutes.contains(r) &&
        r != AppRoute.username &&
        r != AppRoute.splash,
  );

  group('authRedirect', () {
    test('lets Splash play whatever the status', () {
      for (final status in [signedOut, needsUsername, signedIn]) {
        expect(authRedirect(status: status, route: AppRoute.splash), isNull);
      }
    });

    test('leaves unknown routes to the router fallback', () {
      for (final status in [signedOut, needsUsername, signedIn]) {
        expect(authRedirect(status: status, route: null), isNull);
      }
    });

    group('signed out', () {
      test('allows the Get started screens', () {
        for (final route in signedOutRoutes) {
          expect(
            authRedirect(status: signedOut, route: route),
            isNull,
            reason: route.name,
          );
        }
      });

      test('sends everything else to Welcome', () {
        for (final route in [...appRoutes, AppRoute.username]) {
          expect(
            authRedirect(status: signedOut, route: route),
            AppRoute.welcome,
            reason: route.name,
          );
        }
      });
    });

    group('needs username', () {
      test('allows only the Username screen', () {
        expect(
          authRedirect(status: needsUsername, route: AppRoute.username),
          isNull,
        );
      });

      test('sends every other screen to Username', () {
        for (final route in [...appRoutes, ...signedOutRoutes]) {
          expect(
            authRedirect(status: needsUsername, route: route),
            AppRoute.username,
            reason: route.name,
          );
        }
      });
    });

    group('signed in', () {
      test('allows the app screens', () {
        for (final route in appRoutes) {
          expect(
            authRedirect(status: signedIn, route: route),
            isNull,
            reason: route.name,
          );
        }
      });

      test('sends Get started screens Home', () {
        for (final route in signedOutRoutes) {
          expect(
            authRedirect(status: signedIn, route: route),
            AppRoute.home,
            reason: route.name,
          );
        }
      });

      test('moves on from Username to FirstHabit once claimed', () {
        expect(
          authRedirect(status: signedIn, route: AppRoute.username),
          AppRoute.firstHabit,
        );
      });
    });
  });
}
