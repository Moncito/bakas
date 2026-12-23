import 'package:bakas/core/router/app_route.dart';
import 'package:go_router/go_router.dart';

/// Screens a tap outside the app (the home-screen widget, a notification)
/// doesn't close: something unsaved may be on them, or they lead on by
/// themselves.
const Set<AppRoute> _staysOpen = {
  AppRoute.splash,
  AppRoute.username,
  AppRoute.firstHabit,
  AppRoute.firstSquare,
  AppRoute.permissions,
  AppRoute.checkIn,
  AppRoute.camera,
  AppRoute.voiceRecord,
  AppRoute.placeIntro,
  AppRoute.night,
  AppRoute.createHabit,
  AppRoute.editHabit,
  AppRoute.editProfile,
};

/// What's on screen, for taps from outside the app.
extension OpenRoute on GoRouter {
  /// The screen on top, or null before the first one.
  AppRoute? get openRoute => routerDelegate.currentConfiguration.isEmpty
      ? null
      : AppRoute.values.asNameMap()[state.topRoute?.name];

  /// Whether the open screen shouldn't be closed from outside the app.
  bool get staysOpen => _staysOpen.contains(openRoute);
}
