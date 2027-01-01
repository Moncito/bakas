import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/router/auth_redirect.dart';
import 'package:bakas/core/router/stub_screen.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/auth/presentation/email_entry_screen.dart';
import 'package:bakas/features/auth/presentation/welcome_screen.dart';
import 'package:bakas/features/community/presentation/blocked_people_screen.dart';
import 'package:bakas/features/community/presentation/community_screen.dart';
import 'package:bakas/features/community/presentation/feed_screen.dart';
import 'package:bakas/features/community/presentation/find_friends_screen.dart';
import 'package:bakas/features/community/presentation/friend_profile_screen.dart';
import 'package:bakas/features/community/presentation/shared_photos_screen.dart';
import 'package:bakas/features/habits/presentation/check_in_done_screen.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/habits/presentation/habit_detail_screen.dart';
import 'package:bakas/features/habits/presentation/habit_form_screen.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/features/habits/presentation/place_intro_screen.dart';
import 'package:bakas/features/habits/presentation/streak_broken_screen.dart';
import 'package:bakas/features/habits/presentation/upload_failed_screen.dart';
import 'package:bakas/features/habits/presentation/voice_record_screen.dart';
import 'package:bakas/features/memories/presentation/day_screen.dart';
import 'package:bakas/features/memories/presentation/memories_screen.dart';
import 'package:bakas/features/memories/presentation/time_dial_screen.dart';
import 'package:bakas/features/nightly/presentation/night_screen.dart';
import 'package:bakas/features/onboarding/presentation/first_habit_screen.dart';
import 'package:bakas/features/onboarding/presentation/first_square_screen.dart';
import 'package:bakas/features/onboarding/presentation/permissions_screen.dart';
import 'package:bakas/features/onboarding/presentation/username_screen.dart';
import 'package:bakas/features/profile/presentation/community_guidelines_screen.dart';
import 'package:bakas/features/profile/presentation/delete_account_screen.dart';
import 'package:bakas/features/profile/presentation/edit_profile_screen.dart';
import 'package:bakas/features/profile/presentation/profile_screen.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/pump_app.dart';

/// Expected location for every route, with sample path parameters.
const Map<AppRoute, String> _locations = {
  AppRoute.splash: '/splash',
  AppRoute.welcome: '/welcome',
  AppRoute.emailEntry: '/auth/email',
  AppRoute.emailCode: '/auth/email/code',
  AppRoute.authCallback: '/auth/callback',
  AppRoute.username: '/onboarding/username',
  AppRoute.firstHabit: '/onboarding/first-habit',
  AppRoute.firstSquare: '/onboarding/first-square',
  AppRoute.permissions: '/onboarding/permissions',
  AppRoute.home: '/',
  AppRoute.checkIn: '/check-in',
  AppRoute.camera: '/check-in/camera',
  AppRoute.voiceRecord: '/check-in/voice',
  AppRoute.placeIntro: '/check-in/place',
  AppRoute.checkInDone: '/check-in/done',
  AppRoute.uploadFailed: '/upload-failed/p1',
  AppRoute.streakBroken: '/habits/h1/streak-broken',
  AppRoute.night: '/night',
  AppRoute.createHabit: '/habits/new',
  AppRoute.habitDetail: '/habits/h1',
  AppRoute.editHabit: '/habits/h1/edit',
  AppRoute.memories: '/memories',
  AppRoute.timeDial: '/memories/time-dial',
  AppRoute.day: '/memories/2026-12-05',
  AppRoute.profile: '/profile',
  AppRoute.editProfile: '/profile/edit',
  AppRoute.settings: '/profile/settings',
  AppRoute.deleteAccount: '/profile/settings/delete-account',
  AppRoute.communityGuidelines: '/profile/settings/community-guidelines',
  AppRoute.blockedPeople: '/profile/settings/blocked',
  AppRoute.sharedPhotos: '/profile/settings/shared-photos',
  AppRoute.feed: '/feed',
  AppRoute.findFriends: '/feed/find',
  AppRoute.friendProfile: '/feed/u/sainty',
  AppRoute.community: '/feed/communities/gym-rats-ph',
};

const Map<String, String> _params = {
  RouteParams.habitId: 'h1',
  RouteParams.date: '2026-12-05',
  RouteParams.username: 'sainty',
  RouteParams.sharedPhotoId: 'p1',
  RouteParams.slug: 'gym-rats-ph',
};

void main() {
  late GoRouter router;

  Future<void> pumpApp(
    WidgetTester tester, {
    AuthStatus status = signedInStatus,
    FakeAuthRepository? auth,
  }) async {
    final container = await pumpBakasApp(tester, status: status, auth: auth);
    router = container.read(appRouterProvider);
  }

  /// The status that is allowed to open [route] (Splash: any).
  AuthStatus statusFor(AppRoute route) => signedOutRoutes.contains(route)
      ? const AuthStatus.signedOut()
      : route == AppRoute.username
      ? needsUsernameStatus
      : signedInStatus;

  Finder stubFor(AppRoute route) => find.byWidgetPredicate(
    (widget) => widget is StubScreen && widget.route == route,
  );

  group('appRouter', () {
    testWidgets('starts on home', (tester) async {
      await pumpApp(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
    });

    test('every AppRoute has a location', () {
      expect(_locations.keys, unorderedEquals(AppRoute.values));
    });

    testWidgets('named locations match the expected paths', (tester) async {
      await pumpApp(tester);

      for (final MapEntry(key: route, value: location) in _locations.entries) {
        final params = {
          for (final MapEntry(:key, :value) in _params.entries)
            if (location.contains(value)) key: value,
        };
        expect(
          router.namedLocation(route.name, pathParameters: params),
          location,
          reason: route.name,
        );
      }
    });

    testWidgets('every location opens its screen', (tester) async {
      for (final MapEntry(key: route, value: location) in _locations.entries) {
        await pumpApp(tester, status: statusFor(route));
        router.go(location);
        await tester.pumpAndSettle();

        expect(
          switch (route) {
            AppRoute.home => find.byType(HomeScreen),
            // Under Reduce Motion (tests) Splash moves on at once.
            AppRoute.splash => find.byType(HomeScreen),
            // Without `?habit=` there's nothing to celebrate: Home.
            AppRoute.checkInDone => find.byType(HomeScreen),
            AppRoute.checkIn => find.byType(CheckInSheet),
            AppRoute.voiceRecord => find.byType(VoiceRecordScreen),
            AppRoute.placeIntro => find.byType(PlaceIntroScreen),
            AppRoute.createHabit ||
            AppRoute.editHabit => find.byType(HabitFormScreen),
            AppRoute.habitDetail => find.byType(HabitDetailScreen),
            AppRoute.welcome => find.byType(WelcomeScreen),
            // Without an address (`extra`) the code screen starts over.
            AppRoute.emailEntry ||
            AppRoute.emailCode => find.byType(EmailEntryScreen),
            AppRoute.username => find.byType(UsernameScreen),
            AppRoute.firstHabit => find.byType(FirstHabitScreen),
            AppRoute.firstSquare => find.byType(FirstSquareScreen),
            AppRoute.day => find.byType(DayScreen),
            AppRoute.memories => find.byType(MemoriesScreen),
            AppRoute.timeDial => find.byType(TimeDialScreen),
            AppRoute.settings => find.byType(SettingsScreen),
            AppRoute.profile => find.byType(ProfileScreen),
            AppRoute.night => find.byType(NightScreen),
            AppRoute.deleteAccount => find.byType(DeleteAccountScreen),
            AppRoute.communityGuidelines => find.byType(
              CommunityGuidelinesScreen,
            ),
            AppRoute.editProfile => find.byType(EditProfileScreen),
            AppRoute.streakBroken => find.byType(StreakBrokenScreen),
            AppRoute.uploadFailed => find.byType(UploadFailedScreen),
            AppRoute.permissions => find.byType(PermissionsScreen),
            AppRoute.feed => find.byType(FeedScreen),
            AppRoute.findFriends => find.byType(FindFriendsScreen),
            AppRoute.blockedPeople => find.byType(BlockedPeopleScreen),
            AppRoute.sharedPhotos => find.byType(SharedPhotosScreen),
            AppRoute.friendProfile => find.byType(FriendProfileScreen),
            AppRoute.community => find.byType(CommunityScreen),
            _ => stubFor(route),
          },
          findsOneWidget,
          reason: location,
        );
      }
    });

    testWidgets('passes path parameters through', (tester) async {
      await pumpApp(tester);

      router.go('/habits/h1/edit');
      await tester.pumpAndSettle();

      final state = router.routerDelegate.currentConfiguration;
      expect(state.pathParameters[RouteParams.habitId], 'h1');
      expect(find.byType(HabitFormScreen), findsOneWidget);
    });

    testWidgets('the voice recorder opens over the check-in sheet', (
      tester,
    ) async {
      await pumpApp(tester);

      router.go('/check-in/voice');
      await tester.pumpAndSettle();
      expect(find.byType(VoiceRecordScreen), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(CheckInSheet), findsOneWidget);
    });

    testWidgets('time-dial is not read as a date', (tester) async {
      await pumpApp(tester);

      router.go('/memories/time-dial');
      await tester.pumpAndSettle();
      expect(find.byType(TimeDialScreen), findsOneWidget);

      router.go('/memories/2026-12-05');
      await tester.pumpAndSettle();
      expect(find.byType(DayScreen), findsOneWidget);
    });

    testWidgets('back goes to the parent screen', (tester) async {
      await pumpApp(tester);

      router.go('/check-in/camera');
      await tester.pumpAndSettle();
      expect(stubFor(AppRoute.camera), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(CheckInSheet), findsOneWidget);

      // The sheet closes with its own Close button.
      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);

      router.go('/profile/settings/delete-account');
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
    });

    testWidgets('CheckInDone reads what was added from the query', (
      tester,
    ) async {
      await pumpApp(tester);

      router.go('/check-in/done?habit=h1&photo=true');
      await tester.pumpAndSettle();
      final done = tester.widget<CheckInDoneScreen>(
        find.byType(CheckInDoneScreen),
      );
      expect(done.habitId, 'h1');
      expect(done.photo, isTrue);
      expect(done.note, isFalse);
      expect(done.mood, isNull);
    });

    testWidgets('unknown locations go home', (tester) async {
      await pumpApp(tester);

      router.go('/does-not-exist');
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('signed-out users land on Welcome', (tester) async {
      await pumpApp(tester, status: const AuthStatus.signedOut());

      expect(find.byType(WelcomeScreen), findsOneWidget);

      router.go('/habits/h1');
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsOneWidget);
    });

    testWidgets('follows sign-in, username claim and sign-out live', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      await pumpApp(tester, auth: auth);
      expect(find.byType(WelcomeScreen), findsOneWidget);

      auth.emit(needsUsernameStatus);
      await tester.pumpAndSettle();
      expect(find.byType(UsernameScreen), findsOneWidget);

      // Claiming the username continues onboarding.
      auth.emit(signedInStatus);
      await tester.pumpAndSettle();
      expect(find.byType(FirstHabitScreen), findsOneWidget);

      auth.emit(const AuthStatus.signedOut());
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsOneWidget);
    });
  });
}
