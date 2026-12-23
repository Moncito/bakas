import 'dart:async';
import 'dart:ui';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/notifications/local_notifications.dart';
import 'package:bakas/core/notifications/push_devices.dart';
import 'package:bakas/core/notifications/push_messaging.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/router/stays_open.dart';
import 'package:bakas/core/settings/app_language.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/community/domain/push_target.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Values of [SettingsKeys.friendsActivityPrompt].
const String _promptDue = 'due';
const String _promptDone = 'done';

StreamProvider<String?> _setting(String key) => StreamProvider<String?>(
  (ref) => ref.watch(appDatabaseProvider).settingsDao.watchValue(key),
);

final StreamProvider<String?> _enabledSetting = _setting(
  SettingsKeys.friendsActivity,
);
final StreamProvider<String?> _promptSetting = _setting(
  SettingsKeys.friendsActivityPrompt,
);

/// Settings › "Friends' activity": whether grooves and new followers notify
/// this phone (off until turned on). Null while loading.
final Provider<bool?> friendsActivityEnabledProvider = Provider<bool?>((ref) {
  final setting = ref.watch(_enabledSetting);
  return setting.hasValue ? setting.value == 'true' : null;
});

/// Turns "Friends' activity" on and off.
final Provider<FriendsActivity> friendsActivityProvider =
    Provider<FriendsActivity>(FriendsActivity.new);

/// See [friendsActivityProvider].
class FriendsActivity {
  FriendsActivity(this._ref);

  final Ref _ref;

  SettingsDao get _settings => _ref.read(appDatabaseProvider).settingsDao;

  /// Turns it on, asking the phone first. Returns false (and leaves it off)
  /// if notifications aren't allowed.
  Future<bool> turnOn() async {
    final allowed = await _ref
        .read(localNotificationsProvider)
        .requestPermission();
    if (allowed) {
      await _settings.setValue(SettingsKeys.friendsActivity, 'true');
      unawaited(
        _ref
            .read(analyticsProvider)
            .capture(AnalyticsEvent.friendsActivityTurnedOn),
      );
    }
    return allowed;
  }

  /// Turns it off.
  Future<void> turnOff() =>
      _settings.setValue(SettingsKeys.friendsActivity, 'false');

  /// A photo was just shared with friends. The first time, the phone's
  /// permission prompt follows once Today is back (see
  /// [friendsActivityPromptProvider]).
  Future<void> photoShared() =>
      _settings.setIfUnset(SettingsKeys.friendsActivityPrompt, _promptDue);
}

/// Offers "Friends' activity" once, after the first shared photo, as soon as
/// Today is on screen: not over CheckInDone or the photo import offer.
/// Watched by the app root.
final Provider<void> friendsActivityPromptProvider = Provider<void>((ref) {
  if (ref.watch(pushAvailableProvider).value != true ||
      ref.watch(signedInUserProvider) == null ||
      ref.watch(_promptSetting).value != _promptDue) {
    return;
  }
  // Turned on or off in Settings already: they know about it.
  final enabled = ref.watch(_enabledSetting);
  if (!enabled.hasValue) return;

  final router = ref.watch(appRouterProvider);
  final settings = ref.watch(appDatabaseProvider).settingsDao;
  var asked = false;
  void check() {
    if (asked || router.openRoute != AppRoute.home) return;
    asked = true;
    final activity = ref.read(friendsActivityProvider);
    unawaited(() async {
      await settings.setValue(SettingsKeys.friendsActivityPrompt, _promptDone);
      if (enabled.value == null) await activity.turnOn();
    }());
  }

  router.routerDelegate.addListener(check);
  ref.onDispose(() => router.routerDelegate.removeListener(check));
  check();
});

/// What the server should know about this phone; null for "nothing".
typedef _Registration = ({String userId, String language, Duration utcOffset});

/// Keeps the server's list of phones in step with "Friends' activity", who
/// is signed in, the app language and the time zone. Runs one change at a
/// time; what fails (no network) is tried again when the app comes back to
/// the front.
class _Registrar {
  _Registrar(this._ref);

  final Ref _ref;
  Future<void> _last = Future.value();
  (_Registration, String fid)? _registered;

  SettingsDao get _settings => _ref.read(appDatabaseProvider).settingsDao;

  void sync(_Registration? wanted) {
    _last = _last.then((_) async {
      try {
        await (wanted == null ? _remove() : _register(wanted));
      } on Object catch (error) {
        debugPrint('Push registration failed: $error');
      }
    });
  }

  Future<void> _register(_Registration wanted) async {
    final devices = _ref.read(pushDevicesProvider);
    if (devices == null) return;
    final l10n = lookupAppLocalizations(Locale(wanted.language));
    // Before the first notification can arrive.
    await _ref
        .read(localNotificationsProvider)
        .createFriendsChannels(
          name: l10n.friendsActivityChannel,
          quietName: l10n.friendsActivityQuietChannel,
        );
    final fid = await _ref.read(pushMessagingProvider).register();
    if (_registered == (wanted, fid)) return;
    // Remembered first, so signing out unregisters the phone even if the
    // answer gets lost.
    await _settings.setValue(SettingsKeys.pushFid, fid);
    await devices.register(
      fid: fid,
      language: wanted.language,
      utcOffset: wanted.utcOffset,
    );
    _registered = (wanted, fid);
  }

  Future<void> _remove() async {
    _registered = null;
    final fid = await _settings.watchValue(SettingsKeys.pushFid).first;
    if (fid == null || fid.isEmpty) return;
    // Signed out, the server can't be told; it forgets the phone when
    // Firebase says it's gone.
    if (_ref.read(signedInUserProvider) != null) {
      await _ref.read(pushDevicesProvider)?.remove(fid);
    }
    await _ref.read(pushMessagingProvider).unregister();
    await _settings.setValue(SettingsKeys.pushFid, '');
  }
}

final Provider<_Registrar> _registrarProvider = Provider<_Registrar>(
  _Registrar.new,
);

/// Registers this phone for push, or takes it off. Watched by the app root.
final Provider<void> pushRegistrationProvider = Provider<void>((ref) {
  if (ref.watch(pushAvailableProvider).value != true) return;
  final resume = AppLifecycleListener(onResume: ref.invalidateSelf);
  final newIds = ref
      .watch(pushMessagingProvider)
      .newIds
      .listen((_) => ref.invalidateSelf());
  ref.onDispose(() {
    resume.dispose();
    unawaited(newIds.cancel());
  });

  final enabled = ref.watch(friendsActivityEnabledProvider);
  if (enabled == null) return; // still loading
  final user = ref.watch(signedInUserProvider);
  final language =
      ref.watch(appLanguageProvider).value ??
      AppLanguage.fromLocale(PlatformDispatcher.instance.locale);
  ref
      .watch(_registrarProvider)
      .sync(
        enabled && user != null
            ? (
                userId: user.userId,
                language: language.locale.languageCode,
                utcOffset: ref.watch(clockProvider)().timeZoneOffset,
              )
            : null,
      );
});

/// Opens what a tapped notification is about. Watched by the app root.
final Provider<void> pushTapsProvider = Provider<void>((ref) {
  VoidCallback? stopWaiting;

  void open(PushTarget target) {
    stopWaiting?.call();
    stopWaiting = null;
    final router = ref.read(appRouterProvider);
    void go() => router.goNamed(
      target.route.name,
      pathParameters: target.pathParameters,
    );
    // The tap started the app: after Splash.
    if (router.openRoute case null || AppRoute.splash) {
      final delegate = router.routerDelegate;
      void listener() {
        if (router.openRoute case null || AppRoute.splash) return;
        stopWaiting?.call();
        stopWaiting = null;
        // Not while the router is still telling its listeners.
        scheduleMicrotask(() {
          if (!router.staysOpen) go();
        });
      }

      delegate.addListener(listener);
      stopWaiting = () => delegate.removeListener(listener);
    } else if (!router.staysOpen) {
      go();
    }
  }

  final taps = ref.watch(pushMessagingProvider).taps.listen((data) {
    final target = pushTarget(data);
    if (target != null) open(target);
  });
  ref.onDispose(() {
    unawaited(taps.cancel());
    stopWaiting?.call();
  });
});
