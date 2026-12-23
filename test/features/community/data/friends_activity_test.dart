import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/community/data/friends_activity.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_analytics.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_notifications.dart';
import '../../../helpers/fake_push.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late FakePush push;
  late FakeNotifications notifications;
  late FakeAnalytics analytics;
  late FakeAuthRepository auth;

  setUp(() {
    db = openTestDatabase();
    push = FakePush();
    notifications = FakeNotifications();
    analytics = FakeAnalytics();
    auth = FakeAuthRepository(signedInStatus);
  });

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    String location = '/',
    bool splash = false,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      auth: auth,
      push: push,
      notifications: notifications,
      analytics: analytics,
      splash: splash,
      settle: !splash,
    );
    if (location != '/') {
      container.read(appRouterProvider).go(location);
      await tester.pumpAndSettle();
    }
    return container;
  }

  /// Lets database writes and what follows from them finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }
  }

  Future<void> resume(WidgetTester tester) async {
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
  }

  String path(ProviderContainer container) =>
      container.read(appRouterProvider).state.uri.path;

  final toggle = find.descendant(
    of: find.byType(FriendsActivityRow),
    matching: find.byType(Switch),
  );

  group('Settings', () {
    testWidgets('no switch where push does not work', (tester) async {
      push = FakePush(works: false);
      await pump(tester, location: '/profile/settings');
      expect(find.text('Daily reminder'), findsOneWidget);
      expect(find.byType(FriendsActivityRow), findsNothing);
    });

    testWidgets('off at first, and nothing is registered', (tester) async {
      await pump(tester, location: '/profile/settings');
      expect(find.text('Friends’ activity'), findsOneWidget);
      expect(tester.widget<Switch>(toggle).value, isFalse);
      expect(notifications.permissionRequests, 0);
      expect(push.server.registrations, 0);
      expect(push.unregistrations, 0);
    });

    testWidgets('on: asks the phone, then registers it', (tester) async {
      await pump(tester, location: '/profile/settings');
      await tester.tap(toggle);
      await settle(tester);

      expect(tester.widget<Switch>(toggle).value, isTrue);
      expect(notifications.permissionRequests, 1);
      expect(notifications.friendsChannels, [
        'Friends’ activity',
        'Friends’ activity at night',
      ]);
      expect(push.server.phones['fid-1'], (
        language: 'en',
        utcOffset: DateTime(2026, 12, 6, 12).timeZoneOffset,
      ));
      expect(analytics.names, contains(AnalyticsEvent.friendsActivityTurnedOn));

      // Nothing new to say: the server isn't bothered.
      await resume(tester);
      expect(push.server.registrations, 1);
    });

    testWidgets('stays off when the phone says no', (tester) async {
      notifications.allow = false;
      await pump(tester, location: '/profile/settings');
      await tester.tap(toggle);
      await settle(tester);

      expect(tester.widget<Switch>(toggle).value, isFalse);
      expect(
        find.text(
          'Notifications are off for Bakas. Turn them on in Settings.',
        ),
        findsOneWidget,
      );
      expect(push.server.phones, isEmpty);
    });

    testWidgets('off again: takes the phone off the list', (tester) async {
      await pump(tester, location: '/profile/settings');
      await tester.tap(toggle);
      await settle(tester);
      await tester.tap(toggle);
      await settle(tester);

      expect(tester.widget<Switch>(toggle).value, isFalse);
      expect(push.server.phones, isEmpty);
      expect(push.unregistrations, 1);
    });
  });

  group('registration', () {
    setUp(() => db.settingsDao.setValue(SettingsKeys.friendsActivity, 'true'));

    testWidgets('in the language of the app', (tester) async {
      await db.settingsDao.setValue(SettingsKeys.language, 'fil');
      await pump(tester);
      await settle(tester);
      expect(push.server.phones['fid-1']!.language, 'fil');
    });

    testWidgets('signing out stops notifications here', (tester) async {
      await pump(tester);
      await settle(tester);
      expect(push.server.phones, hasLength(1));

      await auth.signOut();
      await settle(tester);
      expect(push.unregistrations, 1);
    });

    testWidgets('tries again when Bakas comes back', (tester) async {
      push.server.offline = true;
      await pump(tester);
      await settle(tester);
      expect(push.server.phones, isEmpty);

      push.server.offline = false;
      await resume(tester);
      expect(push.server.phones, hasLength(1));
    });

    testWidgets('follows a new installation ID', (tester) async {
      await pump(tester);
      await settle(tester);
      push.changeId('fid-2');
      await settle(tester);
      expect(push.server.phones.keys, contains('fid-2'));
    });
  });

  group('the one-time offer', () {
    Future<void> share(WidgetTester tester, ProviderContainer c) async {
      await tester.runAsync(
        () => c.read(friendsActivityProvider).photoShared(),
      );
      await settle(tester);
    }

    testWidgets('waits for Today, then asks once', (tester) async {
      final container = await pump(tester, location: '/memories');
      await share(tester, container);
      expect(notifications.permissionRequests, 0);

      container.read(appRouterProvider).go('/');
      await settle(tester);
      expect(notifications.permissionRequests, 1);
      expect(push.server.phones, hasLength(1));

      await share(tester, container);
      expect(notifications.permissionRequests, 1);
    });

    testWidgets('a no is final', (tester) async {
      notifications.allow = false;
      final container = await pump(tester);
      await share(tester, container);
      await share(tester, container);
      await resume(tester);
      expect(notifications.permissionRequests, 1);
      expect(push.server.phones, isEmpty);
    });

    testWidgets('not for someone who already chose in Settings', (
      tester,
    ) async {
      await db.settingsDao.setValue(SettingsKeys.friendsActivity, 'false');
      final container = await pump(tester);
      await share(tester, container);
      expect(notifications.permissionRequests, 0);
    });

    testWidgets('never without push', (tester) async {
      push = FakePush(works: false);
      final container = await pump(tester);
      await share(tester, container);
      expect(notifications.permissionRequests, 0);
    });
  });

  group('a tap', () {
    const groove = {'kind': 'groove', 'date': '2026-12-05'};

    testWidgets('on a groove opens the day', (tester) async {
      final container = await pump(tester);
      push.tap(groove);
      await tester.pumpAndSettle();
      expect(path(container), '/memories/2026-12-05');
    });

    testWidgets('on a follow opens the profile', (tester) async {
      final container = await pump(tester);
      push.tap({'kind': 'follow', 'username': 'bea'});
      await tester.pumpAndSettle();
      expect(path(container), '/feed/u/bea');
    });

    testWidgets('never closes a check-in', (tester) async {
      final container = await pump(tester, location: '/check-in');
      push.tap(groove);
      await tester.pumpAndSettle();
      expect(path(container), '/check-in');
    });

    testWidgets('that starts the app waits for Splash', (tester) async {
      push = FakePush(openedWith: groove);
      final container = await pump(tester, splash: true);
      await tester.pumpAndSettle();
      expect(path(container), '/memories/2026-12-05');
    });

    testWidgets('leads to Welcome when signed out', (tester) async {
      auth = FakeAuthRepository();
      final container = await pump(tester);
      push.tap(groove);
      await tester.pumpAndSettle();
      expect(path(container), '/welcome');
    });
  });
}
