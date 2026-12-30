import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/router/stays_open.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens the screen a tapped notification is about: after Splash when the
/// tap started the app, and never over a screen that stays open.
class OutsideOpener {
  /// Stops waiting when [_ref] is disposed.
  OutsideOpener(this._ref) {
    _ref.onDispose(() => _stopWaiting?.call());
  }

  final Ref _ref;
  VoidCallback? _stopWaiting;

  void open(AppRoute route, {Map<String, String> pathParameters = const {}}) {
    _stopWaiting?.call();
    _stopWaiting = null;
    final router = _ref.read(appRouterProvider);
    void go() => router.goNamed(route.name, pathParameters: pathParameters);
    if (router.openRoute case null || AppRoute.splash) {
      final delegate = router.routerDelegate;
      void listener() {
        if (router.openRoute case null || AppRoute.splash) return;
        _stopWaiting?.call();
        _stopWaiting = null;
        // Not while the router is still telling its listeners.
        scheduleMicrotask(() {
          if (!router.staysOpen) go();
        });
      }

      delegate.addListener(listener);
      _stopWaiting = () => delegate.removeListener(listener);
    } else if (!router.staysOpen) {
      go();
    }
  }
}
