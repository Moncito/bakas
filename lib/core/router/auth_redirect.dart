import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';

/// Screens reachable without a session.
const Set<AppRoute> signedOutRoutes = {
  AppRoute.splash,
  AppRoute.welcome,
  AppRoute.emailEntry,
  AppRoute.emailCode,
  AppRoute.authCallback,
};

/// Decides where a user with [status] may go when opening [route].
///
/// Returns the route to send them to instead, or `null` to allow it.
/// Unknown routes (`null`) are left to the router's fallback.
AppRoute? authRedirect({required AuthStatus status, required AppRoute? route}) {
  if (route == null) return null;
  return switch (status) {
    SignedOut() => signedOutRoutes.contains(route) ? null : AppRoute.welcome,
    NeedsUsername() => route == AppRoute.username ? null : AppRoute.username,
    SignedIn() =>
      signedOutRoutes.contains(route) || route == AppRoute.username
          ? AppRoute.home
          : null,
  };
}
