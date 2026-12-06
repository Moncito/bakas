import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/auth_redirect.dart';
import 'package:bakas/core/router/stub_screen.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router.g.dart';

/// The app's single [GoRouter].
///
/// Redirects follow the locally stored [AuthStatus] (see [authRedirect]), so
/// routing never waits on the network.
@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final auth = ref.watch(authRepositoryProvider);
  final status = ValueNotifier<AuthStatus>(auth.currentStatus);
  final subscription = auth.watchStatus().listen((next) => status.value = next);

  final router = GoRouter(
    initialLocation: '/',
    routes: appRoutes,
    refreshListenable: status,
    redirect: (context, state) {
      final target = authRedirect(
        status: status.value,
        route: AppRoute.values.asNameMap()[state.topRoute?.name],
      );
      return target == null ? null : state.namedLocation(target.name);
    },
    // Unknown deep links go home instead of showing an undesigned error page.
    onException: (context, state, router) => router.go('/'),
  );
  ref.onDispose(() {
    unawaited(subscription.cancel());
    router.dispose();
    status.dispose();
  });
  return router;
}

GoRoute _stub(
  String path,
  AppRoute route, {
  List<RouteBase> routes = const [],
}) {
  return GoRoute(
    path: path,
    name: route.name,
    builder: (context, state) => StubScreen(route: route),
    routes: routes,
  );
}

/// Route tree. Nesting mirrors the back stack: a child opens on top of its
/// parent.
@visibleForTesting
final List<RouteBase> appRoutes = [
  // Get started
  _stub('/splash', AppRoute.splash),
  _stub('/welcome', AppRoute.welcome),
  _stub(
    '/auth/email',
    AppRoute.emailEntry,
    routes: [_stub('code', AppRoute.emailCode)],
  ),
  _stub('/auth/callback', AppRoute.authCallback),
  _stub('/onboarding/username', AppRoute.username),
  _stub('/onboarding/first-habit', AppRoute.firstHabit),
  _stub('/onboarding/first-square', AppRoute.firstSquare),
  _stub('/onboarding/permissions', AppRoute.permissions),

  // Home and everything opened from it
  GoRoute(
    path: '/',
    name: AppRoute.home.name,
    builder: (context, state) => const HomeScreen(),
    routes: [
      _stub('habits/new', AppRoute.createHabit),
      _stub(
        'habits/:${RouteParams.habitId}',
        AppRoute.habitDetail,
        routes: [
          _stub('edit', AppRoute.editHabit),
          _stub(
            'check-in',
            AppRoute.checkIn,
            routes: [
              _stub('camera', AppRoute.camera),
              _stub('voice', AppRoute.voiceRecord),
              _stub('done', AppRoute.checkInDone),
            ],
          ),
          _stub('streak-broken', AppRoute.streakBroken),
        ],
      ),
      _stub(
        'memories',
        AppRoute.memories,
        routes: [
          // Static segment before the :date parameter so it matches first.
          _stub('time-dial', AppRoute.timeDial),
          _stub(':${RouteParams.date}', AppRoute.day),
        ],
      ),
      _stub(
        'profile',
        AppRoute.profile,
        routes: [_stub('edit', AppRoute.editProfile)],
      ),
      _stub(
        'settings',
        AppRoute.settings,
        routes: [_stub('delete-account', AppRoute.deleteAccount)],
      ),
      _stub('feed', AppRoute.feed),
      _stub('u/:${RouteParams.username}', AppRoute.friendProfile),
    ],
  ),
];
