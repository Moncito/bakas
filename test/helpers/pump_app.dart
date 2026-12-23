import 'package:bakas/app.dart';
import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/media/voice_player.dart';
import 'package:bakas/core/media/voice_recorder.dart';
import 'package:bakas/core/media/voice_store.dart';
import 'package:bakas/core/network/network_status.dart';
import 'package:bakas/core/notifications/local_notifications.dart';
import 'package:bakas/core/notifications/push_devices.dart';
import 'package:bakas/core/notifications/push_messaging.dart';
import 'package:bakas/core/place/locator.dart';
import 'package:bakas/core/place/weather.dart';
import 'package:bakas/core/sync/sync_remote.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/auth/presentation/splash_screen.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/habits/data/freeze_providers.dart';
import 'package:bakas/features/home_widget/data/phone_home_widget.dart';
import 'package:bakas/features/memories/data/gallery_import.dart';
import 'package:bakas/features/memories/presentation/day_light_background.dart';
import 'package:bakas/features/nightly/data/nightly_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../core/db/test_database.dart';
import 'fake_analytics.dart';
import 'fake_auth_repository.dart';
import 'fake_friends_repository.dart';
import 'fake_home_widget.dart';
import 'fake_network_status.dart';
import 'fake_notifications.dart';
import 'fake_place.dart';
import 'fake_push.dart';
import 'fake_voice.dart';

/// Pumps [BakasApp] with a [FakeAuthRepository] instead of Supabase, an
/// in-memory database (empty unless [database] is given) and a fixed clock.
/// The nightly "How was today?" stays away unless [nightPrompt] is true,
/// StreakBroken unless [streakPrompt] is true, gallery import isn't offered
/// after a check-in unless [importPrompt] is true, and the app starts on Home
/// without the cold-start Splash unless [splash] is true. With [settle]
/// false the first frame is pumped but nothing more.
///
/// Returns the container so tests can read providers (e.g. the router).
Future<ProviderContainer> pumpBakasApp(
  WidgetTester tester, {
  AuthStatus status = signedInStatus,
  FakeAuthRepository? auth,
  Locale? locale,
  DateTime Function()? clock,
  AppDatabase? database,
  bool reduceMotion = true,
  FakeNotifications? notifications,
  FakeAnalytics? analytics,
  bool nightPrompt = false,
  bool streakPrompt = false,
  bool importPrompt = false,
  FakeFriendsRepository? friends,
  FakeNetworkStatus? network,
  FakeVoice? voice,
  FakeLocator? locator,
  FakeWeather? weather,
  FakeHomeWidget? homeWidget,
  FakePush? push,
  bool splash = false,
  bool settle = true,
  List<Override> overrides = const [],
}) async {
  // Reduce Motion by default: endless animations (today's pulse on a fresh
  // grid) would never let pumpAndSettle finish. Grid tests cover the pulse.
  if (reduceMotion) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final fakeVoice = voice ?? FakeVoice();
  final fakePush = push ?? FakePush(works: false);
  // A ProviderScope (not a container torn down later) is disposed with the
  // widget tree, so provider timers are cancelled before the test ends.
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          auth ?? FakeAuthRepository(status),
        ),
        appDatabaseProvider.overrideWithValue(database ?? openTestDatabase()),
        // No sync server in widget tests (sync has its own tests).
        syncRemoteProvider.overrideWithValue(null),
        // "How was today?" opens by itself at night; only tests about it
        // want that.
        if (!nightPrompt)
          askTonightProvider.overrideWith((ref) => Stream.value(false)),
        if (!streakPrompt)
          streakToRescueProvider.overrideWith((ref) => Stream.value(null)),
        if (!importPrompt)
          offerImportProvider.overrideWith((ref) => Stream.value(false)),
        // Splash only for the tests about it.
        if (!splash) showSplashProvider.overrideWithBuild((ref, _) => false),
        // Never the phone's real connectivity in tests (Wi-Fi by default).
        networkStatusProvider.overrideWithValue(
          network ?? FakeNetworkStatus(),
        ),
        // Never Supabase for other people in tests.
        friendsRepositoryProvider.overrideWithValue(
          friends ?? FakeFriendsRepository(),
        ),
        // Never the real microphone, speaker or voice files in tests.
        voiceRecorderProvider.overrideWithValue(fakeVoice.toRecorder),
        voicePlayerProvider.overrideWithValue(fakeVoice.toPlayer),
        voiceStoreProvider.overrideWith((ref) async => fakeVoice.store),
        // Never the phone's location or the weather service in tests.
        locatorProvider.overrideWithValue(locator ?? FakeLocator()),
        weatherLookupProvider.overrideWithValue(
          (weather ?? FakeWeather()).lookUp,
        ),
        // Loading a shader takes real time; DayLightBackground has its own
        // tests.
        dayLightProgramProvider.overrideWith((ref) => null),
        // Never PostHog in tests.
        analyticsProvider.overrideWithValue(analytics ?? FakeAnalytics()),
        // Never the phone's notifications in tests.
        localNotificationsProvider.overrideWithValue(
          notifications ?? FakeNotifications(),
        ),
        // Never Firebase in tests; without push unless given.
        pushMessagingProvider.overrideWithValue(fakePush),
        pushDevicesProvider.overrideWithValue(fakePush.server),
        // Never the phone's home screen in tests.
        phoneHomeWidgetProvider.overrideWithValue(
          homeWidget ?? FakeHomeWidget(),
        ),
        // Midday by default, so tests get the day theme unless they ask.
        clockProvider.overrideWithValue(
          clock ?? () => DateTime(2026, 12, 6, 12),
        ),
        ...overrides,
      ],
      child: BakasApp(locale: locale),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(BakasApp)));
}
