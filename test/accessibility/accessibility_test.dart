import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/demo/demo_seed.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/auth/presentation/splash_screen.dart';
import 'package:bakas/features/community/data/communities_providers.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../core/db/test_database.dart';
import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_friends_repository.dart';
import '../helpers/fake_place.dart';
import '../helpers/fake_push.dart';
import '../helpers/fake_voice.dart';
import '../helpers/pump_app.dart';

/// The accessibility pass (PROJECT_PLAN M4): every built screen, by day and
/// at night, at normal and large text, against Flutter's accessibility
/// guidelines — tap targets big enough and labeled, readable contrast — and
/// with nothing overflowing.

/// A built screen: where it is and who can open it.
typedef _Screen = ({String name, String location, AuthStatus status});

const _signedOut = AuthStatus.signedOut();

final List<_Screen> _screens = [
  // Checked at its last frame, before it moves on (see [_splashAtRest]).
  (name: 'Splash', location: '/splash', status: _signedOut),
  (name: 'Welcome', location: '/welcome', status: _signedOut),
  (name: 'EmailEntry', location: '/auth/email', status: _signedOut),
  (
    name: 'Username',
    location: '/onboarding/username',
    status: needsUsernameStatus,
  ),
  (
    name: 'FirstHabit',
    location: '/onboarding/first-habit',
    status: signedInStatus,
  ),
  (
    name: 'FirstSquare',
    location: '/onboarding/first-square',
    status: signedInStatus,
  ),
  (
    name: 'Permissions',
    location: '/onboarding/permissions',
    status: signedInStatus,
  ),
  (name: 'Home', location: '/', status: signedInStatus),
  (name: 'CheckIn', location: '/check-in', status: signedInStatus),
  // The microphone explained, then the recorder (see [_recorderScreen]).
  (name: 'VoiceIntro', location: '/check-in/voice', status: signedInStatus),
  (name: 'VoiceRecord', location: '/check-in/voice', status: signedInStatus),
  (name: 'PlaceIntro', location: '/check-in/place', status: signedInStatus),
  (
    name: 'CheckInDone',
    location:
        '/check-in/done?habit={habit}&photo=true&voice=true&note=true&mood=good',
    status: signedInStatus,
  ),
  // A shared photo that didn't upload (see setUp), over Home.
  (
    name: 'UploadFailed',
    location: '/upload-failed/shared1',
    status: signedInStatus,
  ),
  (name: 'CreateHabit', location: '/habits/new', status: signedInStatus),
  (name: 'HabitDetail', location: '/habits/{habit}', status: signedInStatus),
  (name: 'EditHabit', location: '/habits/{habit}/edit', status: signedInStatus),
  (
    name: 'StreakBroken',
    location: '/habits/{habit}/streak-broken',
    status: signedInStatus,
  ),
  (name: 'Memories', location: '/memories', status: signedInStatus),
  (name: 'Day', location: '/memories/2026-12-05', status: signedInStatus),
  (name: 'TimeDial', location: '/memories/time-dial', status: signedInStatus),
  (name: 'Feed', location: '/feed', status: signedInStatus),
  // The feed with posts (see [_friends]); 'Feed' is EmptyFeed.
  (name: 'FeedPosts', location: '/feed', status: signedInStatus),
  (name: 'FindFriends', location: '/feed/find', status: signedInStatus),
  // Friends › Communities (see [_communitiesScreen]).
  (name: 'Communities', location: '/feed', status: signedInStatus),
  (
    name: 'Community',
    location: '/feed/communities/gym-rats-ph',
    status: signedInStatus,
  ),
  // Not joined: EmptyCommunity.
  (
    name: 'EmptyCommunity',
    location: '/feed/communities/daily-readers',
    status: signedInStatus,
  ),
  (name: 'Profile', location: '/profile', status: signedInStatus),
  (name: 'Settings', location: '/profile/settings', status: signedInStatus),
  (
    name: 'DeleteAccount',
    location: '/profile/settings/delete-account',
    status: signedInStatus,
  ),
  (
    name: 'CommunityGuidelines',
    location: '/profile/settings/community-guidelines',
    status: signedInStatus,
  ),
  (
    name: 'BlockedPeople',
    location: '/profile/settings/blocked',
    status: signedInStatus,
  ),
  (
    name: 'SharedPhotos',
    location: '/profile/settings/shared-photos',
    status: signedInStatus,
  ),
  (name: 'EditProfile', location: '/profile/edit', status: signedInStatus),
  (name: 'Night', location: '/night', status: signedInStatus),
  (
    name: 'FriendProfile',
    location: '/feed/u/beasantos',
    status: signedInStatus,
  ),
];

/// The recording screen once the microphone was explained.
const String _recorderScreen = 'VoiceRecord';

/// The screen shown on Friends › Communities rather than Following.
const String _communitiesScreen = 'Communities';

/// A followed friend with a shared grid, for FriendProfile, and with
/// [posts] two of their posts in the feed (one grooved). Two communities,
/// one joined with the friend's posts.
FakeFriendsRepository _friends({bool posts = false}) {
  const bea = PublicProfile(
    userId: 'bea',
    username: 'beasantos',
    displayName: 'Bea Santos',
    squareLight: SquareLight.green,
  );
  final today = LocalDate.parse('2026-12-06');
  const gym = SharedHabit(id: 'gym', name: 'Gym', color: '#1E8A3E');
  FeedPost post(String id, {required int hoursAgo, bool grooved = false}) =>
      FeedPost(
        id: id,
        author: bea,
        habit: gym,
        date: today,
        createdAt: DateTime(2026, 12, 6, 12 - hoursAgo).toUtc(),
        photoPath: 'bea/$id.jpg',
        streakDay: 40,
        strip: List.filled(feedStripDays, true),
        grooveCount: grooved ? 12 : 7,
        grooved: grooved,
      );
  final feedPosts = [
    post('p1', hoursAgo: 2),
    post('p2', hoursAgo: 5, grooved: true),
  ];
  return FakeFriendsRepository(
    communities: const [
      Community(
        id: 'c-gym',
        slug: 'gym-rats-ph',
        name: 'Gym rats PH',
        description: 'Show up, lift, leave a bakas. Any gym, any level.',
        topic: 'gym',
        color: '#3CCF6E',
        memberCount: 1204,
        joined: true,
      ),
      Community(
        id: 'c-read',
        slug: 'daily-readers',
        name: 'Daily readers',
        description: 'A few pages a day counts.',
        topic: 'read',
        color: '#FBC433',
        memberCount: 842,
      ),
    ],
    communityPosts: {'gym-rats-ph': feedPosts},
    people: const [
      bea,
      // Blocked, for BlockedPeople.
      PublicProfile(userId: 'jun', username: 'jun_delacruz'),
    ],
    blockedIds: ['jun'],
    shared: [
      SharedPost(
        id: 'mine',
        habitId: 'h1',
        habitName: 'Morning run',
        date: LocalDate.parse('2026-12-05'),
      ),
    ],
    following: {bea.userId},
    posts: [if (posts) ...feedPosts],
    grids: {
      bea.userId: SharedGrid(
        habits: const [
          gym,
          SharedHabit(id: 'jp', name: 'Study Japanese', color: '#FBC433'),
        ],
        checkIns: [
          for (var i = 0; i < 40; i++)
            (habitId: 'gym', date: today.addDays(-i), frozen: false),
          for (var i = 0; i < 9; i++)
            (habitId: 'jp', date: today.addDays(-i), frozen: false),
        ],
      ),
    },
  );
}

/// Splash moves on by itself at 1.2 s (at once with Reduce Motion), so it
/// is cold-started with motion and checked here: everything is in, the app
/// hasn't continued yet.
const Duration _splashAtRest = Duration(milliseconds: 1150);

/// Day and night, normal and large text (2×, well into the phones'
/// accessibility sizes).
const List<({String name, int hour, double scale})> _variants = [
  (name: 'day', hour: 12, scale: 1.0),
  (name: 'night', hour: 23, scale: 1.0),
  (name: 'day, large text', hour: 12, scale: 2.0),
];

void main() {
  late AppDatabase db;
  late String habit;

  setUp(() async {
    db = openTestDatabase();
    await seedDemoData(db, today: LocalDate.parse('2026-12-06'), userId: 'u1');
    habit = (await db.select(db.habits).get()).first.id;
    // A voice note, a shared photo, a place and its weather on Day.
    final placedAt = DateTime.utc(2026, 12, 5, 10);
    final placed = await db.checkInsDao.checkIn(
      habitId: habit,
      userId: 'u1',
      date: LocalDate.parse('2026-12-05'),
      voice: testVoiceNote('voice/a.m4a'),
      photoPath: 'photos/placed.jpg',
      place: testPlace,
      now: placedAt,
    );
    await db.sharedPhotosDao.share(
      userId: 'u1',
      habitId: habit,
      date: LocalDate.parse('2026-12-05'),
      photoPath: 'photos/placed.jpg',
      id: () => 'shared2',
    );
    await db.checkInsDao.setWeather(
      placed,
      at: placedAt,
      weather: (code: 61, celsius: 24.4),
    );
    await db.sharedPhotosDao.share(
      userId: 'u1',
      habitId: habit,
      date: LocalDate.parse('2026-12-06'),
      photoPath: 'photos/shared.jpg',
      id: () => 'shared1',
    );
  });

  for (final screen in _screens) {
    for (final variant in _variants) {
      testWidgets('${screen.name} · ${variant.name}', (tester) async {
        tester.view
          ..physicalSize = const Size(1170, 2532)
          ..devicePixelRatio = 3;
        tester.platformDispatcher.textScaleFactorTestValue = variant.scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        try {
          final splash = screen.name == 'Splash';
          final container = await pumpBakasApp(
            tester,
            status: screen.status,
            database: db,
            friends: _friends(posts: screen.name == 'FeedPosts'),
            clock: () => DateTime(2026, 12, 6, variant.hour),
            // With Settings › "Friends' activity".
            push: FakePush(),
            splash: splash,
            reduceMotion: !splash,
            settle: !splash,
          );
          if (splash) {
            await tester.pump(_splashAtRest);
          } else {
            if (screen.name == _communitiesScreen) {
              container
                  .read(friendsSectionProvider.notifier)
                  .select(FriendsSection.communities);
            }
            if (screen.name == _recorderScreen) {
              await db.settingsDao.setValue(
                SettingsKeys.voiceExplained,
                'true',
              );
            }
            container
                .read(appRouterProvider)
                .go(screen.location.replaceAll('{habit}', habit));
            await tester.pump(const Duration(milliseconds: 50));
            await tester.pumpAndSettle();

            // Measure the screen at rest: a focused empty field's blinking
            // cursor would be read as low-contrast text.
            FocusManager.instance.primaryFocus?.unfocus();
            await tester.pumpAndSettle();
          }
          if (splash) {
            expect(find.byType(SplashScreen), findsOneWidget);
          }

          // Nothing overflows (large text included).
          expect(tester.takeException(), isNull);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          // Colors don't change with text size, and at large text content
          // scrolls under the fixed buttons (read as its own contrast), so
          // contrast is checked at normal size, by day and at night.
          if (variant.scale == 1) {
            await expectLater(tester, meetsGuideline(textContrastGuideline));
          }
        } finally {
          // Unmount the app first: a failed check must not leave it holding
          // the database the next test needs closed.
          await tester.pumpWidget(const SizedBox());
          semantics.dispose();
        }
      });
    }
  }
}
