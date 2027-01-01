import 'dart:async';

import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_shell.dart';
import 'package:bakas/core/router/auth_redirect.dart';
import 'package:bakas/core/router/stub_screen.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/auth/presentation/email_code_screen.dart';
import 'package:bakas/features/auth/presentation/email_entry_screen.dart';
import 'package:bakas/features/auth/presentation/splash_screen.dart';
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
import 'package:bakas/shared/widgets/bakas_sheet_page.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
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

  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final router = GoRouter(
    navigatorKey: rootKey,
    // Read once: Splash plays only on the first start of a run.
    initialLocation: ref.read(showSplashProvider) ? '/splash' : '/',
    routes: buildAppRoutes(rootKey),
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

LocalDate? _dayOrNull(String? iso) {
  if (iso == null) return null;
  try {
    return LocalDate.parse(iso);
  } on FormatException {
    return null;
  }
}

GoRoute _stub(
  String path,
  AppRoute route, {
  GlobalKey<NavigatorState>? parent,
  List<RouteBase> routes = const [],
}) {
  return GoRoute(
    path: path,
    name: route.name,
    parentNavigatorKey: parent,
    builder: (context, state) => StubScreen(route: route),
    routes: routes,
  );
}

/// Route tree, following the v1 prototype:
///
/// * Today, Memories, Friends and You are tabs (a [StatefulShellRoute]); each
///   keeps its own back stack and only these four show the tab bar.
/// * Everything opened from a tab is nested under it, so back returns to that
///   tab, but is shown full screen over the tab bar ([rootKey]).
/// * Get started screens live outside the tabs.
@visibleForTesting
List<RouteBase> buildAppRoutes(GlobalKey<NavigatorState> rootKey) => [
  // How was today? (prototype Night): over everything, no tab bar.
  GoRoute(
    path: '/night',
    name: AppRoute.night.name,
    builder: (context, state) => const NightScreen(),
  ),
  // Get started
  GoRoute(
    path: '/splash',
    name: AppRoute.splash.name,
    builder: (context, state) => const SplashScreen(),
  ),
  GoRoute(
    path: '/welcome',
    name: AppRoute.welcome.name,
    builder: (context, state) => const WelcomeScreen(),
  ),
  GoRoute(
    path: '/auth/email',
    name: AppRoute.emailEntry.name,
    builder: (context, state) => const EmailEntryScreen(),
    routes: [
      GoRoute(
        path: 'code',
        name: AppRoute.emailCode.name,
        // The address travels as `extra`, never in the URL. Without it
        // (a restored or typed link) start again from EmailEntry.
        redirect: (context, state) =>
            state.extra is String ? null : '/auth/email',
        builder: (context, state) =>
            EmailCodeScreen(email: state.extra! as String),
      ),
    ],
  ),
  _stub('/auth/callback', AppRoute.authCallback),
  GoRoute(
    path: '/onboarding/username',
    name: AppRoute.username.name,
    builder: (context, state) => const UsernameScreen(),
  ),
  GoRoute(
    path: '/onboarding/first-habit',
    name: AppRoute.firstHabit.name,
    builder: (context, state) => const FirstHabitScreen(),
  ),
  GoRoute(
    path: '/onboarding/first-square',
    name: AppRoute.firstSquare.name,
    builder: (context, state) => const FirstSquareScreen(),
  ),
  // Gallery import: offered after the first check-in (CheckInDone), and
  // pushed from Settings and an empty Memories.
  GoRoute(
    path: '/onboarding/permissions',
    name: AppRoute.permissions.name,
    builder: (context, state) => const PermissionsScreen(),
  ),

  StatefulShellRoute.indexedStack(
    builder: (context, state, shell) => AppShell(navigationShell: shell),
    branches: [
      // Today
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/',
            name: AppRoute.home.name,
            builder: (context, state) => const HomeScreen(),
            routes: [
              // "Today is lit." after saving a check-in: a sibling of the
              // sheet (not its child) so back never reopens the sheet.
              // Needs `?habit=`; `photo`, `voice`, `note` (true) and `mood`
              // (a Mood name) say what was added.
              GoRoute(
                path: 'check-in/done',
                name: AppRoute.checkInDone.name,
                parentNavigatorKey: rootKey,
                redirect: (context, state) =>
                    state.uri.queryParameters['habit'] == null
                    ? state.namedLocation(AppRoute.home.name)
                    : null,
                builder: (context, state) {
                  final query = state.uri.queryParameters;
                  return CheckInDoneScreen(
                    habitId: query['habit']!,
                    photo: query['photo'] == 'true',
                    voice: query['voice'] == 'true',
                    note: query['note'] == 'true',
                    mood: Mood.values.asNameMap()[query['mood']],
                  );
                },
              ),
              // "Upload failed": a shared photo's upload really failed
              // (pushed by SharedPhotoUploads). `?done=true` when it opened
              // over CheckInDone, so "Wait for Wi-Fi" goes on from there.
              GoRoute(
                path: 'upload-failed/:${RouteParams.sharedPhotoId}',
                name: AppRoute.uploadFailed.name,
                parentNavigatorKey: rootKey,
                pageBuilder: (context, state) => BakasSheetPage<void>(
                  key: state.pageKey,
                  name: AppRoute.uploadFailed.name,
                  child: UploadFailedScreen(
                    sharedPhotoId:
                        state.pathParameters[RouteParams.sharedPhotoId]!,
                    afterCheckInDone:
                        state.uri.queryParameters['done'] == 'true',
                  ),
                ),
              ),
              // Check-in is a sheet over the current screen and picks its
              // habit itself (CheckIn: "Which habit?"); `?habit=` preselects.
              GoRoute(
                path: 'check-in',
                name: AppRoute.checkIn.name,
                parentNavigatorKey: rootKey,
                pageBuilder: (context, state) => BakasSheetPage<void>(
                  key: state.pageKey,
                  name: AppRoute.checkIn.name,
                  child: CheckInSheet(
                    initialHabitId: state.uri.queryParameters['habit'],
                  ),
                ),
                routes: [
                  _stub('camera', AppRoute.camera, parent: rootKey),
                  // Hands the recording to the sheet under it (VoiceDraft).
                  GoRoute(
                    path: 'voice',
                    name: AppRoute.voiceRecord.name,
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => const VoiceRecordScreen(),
                  ),
                  // Before the first place; pops true when answered.
                  GoRoute(
                    path: 'place',
                    name: AppRoute.placeIntro.name,
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => const PlaceIntroScreen(),
                  ),
                ],
              ),
              GoRoute(
                path: 'habits/new',
                name: AppRoute.createHabit.name,
                parentNavigatorKey: rootKey,
                builder: (context, state) => const HabitFormScreen(),
              ),
              GoRoute(
                path: 'habits/:${RouteParams.habitId}',
                name: AppRoute.habitDetail.name,
                parentNavigatorKey: rootKey,
                builder: (context, state) => HabitDetailScreen(
                  habitId: state.pathParameters[RouteParams.habitId]!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    name: AppRoute.editHabit.name,
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => HabitFormScreen(
                      habitId: state.pathParameters[RouteParams.habitId],
                    ),
                  ),
                  GoRoute(
                    path: 'streak-broken',
                    name: AppRoute.streakBroken.name,
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => StreakBrokenScreen(
                      habitId: state.pathParameters[RouteParams.habitId]!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      // Memories
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/memories',
            name: AppRoute.memories.name,
            builder: (context, state) => const MemoriesScreen(),
            routes: [
              // Static segment before the :date parameter so it matches first.
              GoRoute(
                path: 'time-dial',
                name: AppRoute.timeDial.name,
                parentNavigatorKey: rootKey,
                builder: (context, state) => const TimeDialScreen(),
              ),
              GoRoute(
                path: ':${RouteParams.date}',
                name: AppRoute.day.name,
                parentNavigatorKey: rootKey,
                // Only real days up to today; anything else opens Memories.
                redirect: (context, state) {
                  final day = _dayOrNull(
                    state.pathParameters[RouteParams.date],
                  );
                  final today = ProviderScope.containerOf(
                    context,
                  ).read(todayProvider);
                  return day == null || day.iso.compareTo(today.iso) > 0
                      ? state.namedLocation(AppRoute.memories.name)
                      : null;
                },
                builder: (context, state) => DayScreen(
                  date: LocalDate.parse(
                    state.pathParameters[RouteParams.date]!,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      // Friends
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/feed',
            name: AppRoute.feed.name,
            builder: (context, state) => const FeedScreen(),
            routes: [
              // Find by username (EmptyFeed); no artboard of its own.
              GoRoute(
                path: 'find',
                name: AppRoute.findFriends.name,
                parentNavigatorKey: rootKey,
                builder: (context, state) => const FindFriendsScreen(),
              ),
              GoRoute(
                path: 'u/:${RouteParams.username}',
                name: AppRoute.friendProfile.name,
                parentNavigatorKey: rootKey,
                builder: (context, state) => FriendProfileScreen(
                  username: state.pathParameters[RouteParams.username]!,
                ),
              ),
              GoRoute(
                path: 'communities/:${RouteParams.slug}',
                name: AppRoute.community.name,
                parentNavigatorKey: rootKey,
                builder: (context, state) => CommunityScreen(
                  slug: state.pathParameters[RouteParams.slug]!,
                ),
              ),
            ],
          ),
        ],
      ),
      // You
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/profile',
            name: AppRoute.profile.name,
            builder: (context, state) => const ProfileScreen(),
            routes: [
              GoRoute(
                path: 'edit',
                name: AppRoute.editProfile.name,
                parentNavigatorKey: rootKey,
                builder: (context, state) => const EditProfileScreen(),
              ),
              GoRoute(
                path: 'settings',
                name: AppRoute.settings.name,
                parentNavigatorKey: rootKey,
                builder: (context, state) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: 'delete-account',
                    name: AppRoute.deleteAccount.name,
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => const DeleteAccountScreen(),
                  ),
                  GoRoute(
                    path: 'community-guidelines',
                    name: AppRoute.communityGuidelines.name,
                    parentNavigatorKey: rootKey,
                    builder: (context, state) =>
                        const CommunityGuidelinesScreen(),
                  ),
                  GoRoute(
                    path: 'blocked',
                    name: AppRoute.blockedPeople.name,
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => const BlockedPeopleScreen(),
                  ),
                  GoRoute(
                    path: 'shared-photos',
                    name: AppRoute.sharedPhotos.name,
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => const SharedPhotosScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  ),
];
