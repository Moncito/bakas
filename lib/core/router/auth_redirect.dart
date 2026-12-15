import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';

/// Screens reachable without a session.
const Set<AppRoute> signedOutRoutes = {
  AppRoute.welcome,
  AppRoute.emailEntry,
  AppRoute.emailCode,
  AppRoute.authCallback,
};

/// Decides where a user with [status] may go when opening [route].
///
/// Returns the route to send them to instead, or `null` to allow it.
/// Unknown routes (`null`) are left to the router's fallback.
///
/// Claiming a username (signed in, still on Username) moves on to
/// onboarding step 2, FirstHabit.
///
/// Splash plays for everyone and moves on by itself (to Home, which this
/// then redirects as needed).
AppRoute? authRedirect({required AuthStatus status, required AppRoute? route}) {
  if (route == null || route == AppRoute.splash) return null;
  return switch (status) {
    SignedOut() => signedOutRoutes.contains(route) ? null : AppRoute.welcome,
    NeedsUsername() => route == AppRoute.username ? null : AppRoute.username,
    SignedIn() when route == AppRoute.username => AppRoute.firstHabit,
    SignedIn() => signedOutRoutes.contains(route) ? AppRoute.home : null,
  };
}
