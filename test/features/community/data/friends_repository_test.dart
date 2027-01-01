import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/demo_friends_repository.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/moderation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('usernameQuery keeps only what a username may hold', () {
    expect(usernameQuery(' @Bea_Santos '), 'bea_santos');
    expect(usernameQuery('bea santos!'), 'beasantos');
    expect(usernameQuery('@ '), '');
  });

  test('profileFromRemote reads a users row', () {
    final profile = profileFromRemote({
      'id': 'u2',
      'username': 'beasantos',
      'display_name': 'Bea Santos',
      'square_light': 'green',
      'grid_public': false,
    });

    expect(
      profile,
      const PublicProfile(
        userId: 'u2',
        username: 'beasantos',
        displayName: 'Bea Santos',
        squareLight: SquareLight.green,
        gridPublic: false,
      ),
    );
  });

  test('sharedGridFromRemote keeps only active habits and their days', () {
    final grid = sharedGridFromRemote(
      [
        {
          'id': 'gym',
          'name': 'Gym',
          'color': '#1E8A3E',
          'frequency': 'custom',
          'custom_days': [1, 3, 5],
        },
      ],
      [
        {'habit_id': 'gym', 'checked_date': '2026-12-04', 'frozen': false},
        {'habit_id': 'gym', 'checked_date': '2026-12-05', 'frozen': true},
        // A habit that was archived or deleted.
        {'habit_id': 'old', 'checked_date': '2026-12-05', 'frozen': false},
      ],
    );

    final habit = grid.habits.single;
    expect(habit.frequency, HabitFrequency.custom);
    expect(habit.customDays, [1, 3, 5]);
    expect(grid.checkIns, hasLength(2));
    expect(grid.frozenDays, {LocalDate.parse('2026-12-05')});
  });

  test('blockedFromRemote keeps the blocks’ order, known people only', () {
    Map<String, dynamic> user(String id) => {
      'id': id,
      'username': id,
      'display_name': null,
      'square_light': 'amber',
      'grid_public': true,
    };
    final people = blockedFromRemote(
      blocks: [
        {'blocked_id': 'jun', 'created_at': '2026-12-10T00:00:00Z'},
        {'blocked_id': 'gone', 'created_at': '2026-12-09T00:00:00Z'},
        {'blocked_id': 'bea', 'created_at': '2026-12-08T00:00:00Z'},
      ],
      users: [user('bea'), user('jun')],
    );

    expect(people.map((p) => p.userId), ['jun', 'bea']);
  });

  test('report reasons are the server’s values', () {
    expect(ReportReason.values.map((r) => r.name), [
      'spam',
      'sexual',
      'harassment',
      'violence',
      'other',
    ]);
  });

  test('sharedPostsFromRemote shows every post, even a nameless one', () {
    final shared = sharedPostsFromRemote(
      posts: [
        {
          'id': 'p1',
          'habit_id': 'h1',
          'checked_date': '2026-12-05',
          'photo_path': 'u1/h1_2026-12-05.jpg',
        },
        {
          'id': 'p2',
          'habit_id': 'gone',
          'checked_date': '2026-12-04',
          'photo_path': 'u1/gone_2026-12-04.jpg',
        },
      ],
      habits: [
        {'id': 'h1', 'name': 'Run'},
      ],
      photoUrls: {'u1/h1_2026-12-05.jpg': 'https://x/1'},
    );

    expect([for (final s in shared) s.habitName], ['Run', '']);
    expect([for (final s in shared) s.photoUrl], ['https://x/1', null]);
    expect(shared.first.date, LocalDate.parse('2026-12-05'));
    // By post: a day shared again never shows the old picture.
    expect(shared.first.photoKey, isNot(shared.last.photoKey));
  });

  group('feedFromRemote', () {
    Map<String, dynamic> post(
      String id, {
      String user = 'bea',
      String habit = 'gym',
      String day = '2026-12-06',
      String at = '2026-12-06T02:00:00+00:00',
    }) => {
      'id': id,
      'user_id': user,
      'habit_id': habit,
      'checked_date': day,
      'photo_path': '$user/${habit}_$day.jpg',
      'created_at': at,
    };

    final users = [
      {
        'id': 'bea',
        'username': 'beasantos',
        'display_name': 'Bea Santos',
        'square_light': 'green',
        'grid_public': true,
      },
      {
        'id': 'migo',
        'username': 'migoreyes',
        'display_name': null,
        'square_light': 'blue',
        'grid_public': true,
      },
    ];
    final habits = [
      {
        'id': 'gym',
        'name': 'Gym',
        'color': '#1E8A3E',
        'frequency': 'daily',
        'custom_days': null,
      },
      {
        'id': 'read',
        'name': 'Read',
        'color': '#2AA8E8',
        'frequency': 'daily',
        'custom_days': null,
      },
    ];
    // Gym: 1–6 Dec, then 7 Dec (after the post); a freeze on 30 Nov.
    final checkIns = [
      for (var d = 1; d <= 7; d++)
        {
          'habit_id': 'gym',
          'checked_date': '2026-12-0$d',
          'frozen': false,
        },
      {'habit_id': 'gym', 'checked_date': '2026-11-30', 'frozen': true},
      {'habit_id': 'read', 'checked_date': '2026-12-05', 'frozen': false},
    ];

    FeedPage map(
      List<Map<String, dynamic>> posts, {
      List<Map<String, dynamic>> grooves = const [],
      Map<String, String> photoUrls = const {},
    }) => feedFromRemote(
      posts: posts,
      users: users,
      habits: habits,
      checkIns: checkIns,
      grooves: grooves,
      photoUrls: photoUrls,
      viewerId: 'me',
    );

    test('reads a post with its author, habit and photo', () {
      final page = map(
        [post('p1')],
        photoUrls: {'bea/gym_2026-12-06.jpg': 'https://signed/1'},
      );

      expect(page.followsAnyone, isTrue);
      final p = page.posts.single;
      expect(p.id, 'p1');
      expect(p.author.name, 'Bea Santos');
      expect(p.habit.name, 'Gym');
      expect(p.date, LocalDate.parse('2026-12-06'));
      expect(p.createdAt, DateTime.utc(2026, 12, 6, 2));
      expect(p.photoPath, 'bea/gym_2026-12-06.jpg');
      expect(p.photoUrl, 'https://signed/1');
    });

    test('DAY n is the streak on the post day, freezes kept', () {
      final page = map([
        post('p1'),
        post('p2', day: '2026-12-03', at: '2026-12-03T02:00:00+00:00'),
      ]);

      // 30 Nov (frozen) + 1–6 Dec; the 7th is after the post.
      expect(page.posts[0].streakDay, 7);
      expect(page.posts[1].streakDay, 4);
    });

    test('the strip ends on the post day', () {
      final strip = map([post('p1')]).posts.single.strip;

      expect(strip, hasLength(feedStripDays));
      expect(strip.sublist(feedStripDays - 6), everyElement(isTrue));
      // 30 Nov was a freeze: not lit.
      expect(strip[feedStripDays - 7], isFalse);
    });

    test('counts grooves and whether the viewer grooved', () {
      final page = map(
        [post('p1'), post('p2', user: 'migo', habit: 'read')],
        grooves: [
          {'post_id': 'p1', 'user_id': 'migo'},
          {'post_id': 'p1', 'user_id': 'me'},
          {'post_id': 'p2', 'user_id': 'bea'},
        ],
      );

      final byId = {for (final p in page.posts) p.id: p};
      expect(byId['p1']!.grooveCount, 2);
      expect(byId['p1']!.grooved, isTrue);
      expect(byId['p2']!.grooveCount, 1);
      expect(byId['p2']!.grooved, isFalse);
    });

    test('newest first; no photo URL when it was not signed', () {
      final page = map([
        post('old', at: '2026-12-05T02:00:00+00:00'),
        post('new', user: 'migo', habit: 'read', day: '2026-12-05'),
      ]);

      expect(page.posts.map((p) => p.id), ['new', 'old']);
      expect(page.posts.first.photoUrl, isNull);
      expect(page.posts.first.author.name, '@migoreyes');
    });

    test('leaves out posts whose author or habit is missing', () {
      final page = map([
        post('p1'),
        post('ghost', user: 'nobody'),
        post('gone', habit: 'deleted'),
      ]);

      expect(page.posts.map((p) => p.id), ['p1']);
    });
  });

  group('DemoFriendsRepository', () {
    late DemoFriendsRepository demo;
    final today = LocalDate.parse('2026-12-15');
    final from = today.addDays(-180);

    setUp(
      () => demo = DemoFriendsRepository(clock: () => DateTime(2026, 12, 15)),
    );

    test('finds people by username prefix', () async {
      final found = await demo.search('@b', viewerId: 'me');
      expect(found.map((p) => p.username), ['beasantos']);
      expect(await demo.search('', viewerId: 'me'), isEmpty);
    });

    test("a followed friend's grid ends on their streaks", () async {
      final bea = (await demo.view('beasantos', viewerId: 'me', from: from))!;

      expect(bea.access, GridAccess.visible);
      final gym = bea.grid.habits.firstWhere((h) => h.name == 'Gym');
      expect(bea.grid.habitStreak(gym, today), 61);
    });

    test('following shows the grid; unfollowing hides it again', () async {
      final before = (await demo.view(
        'jun_delacruz',
        viewerId: 'me',
        from: from,
      ))!;
      expect(before.access, GridAccess.notFollowing);
      expect(before.grid.habits, isEmpty);

      await demo.follow(before.profile.userId, viewerId: 'me');
      final after = (await demo.view(
        'jun_delacruz',
        viewerId: 'me',
        from: from,
      ))!;
      expect(after.access, GridAccess.visible);

      await demo.unfollow(before.profile.userId, viewerId: 'me');
      final again = (await demo.view(
        'jun_delacruz',
        viewerId: 'me',
        from: from,
      ))!;
      expect(again.access, GridAccess.notFollowing);
    });

    test('a private grid stays hidden from followers', () async {
      final lia = (await demo.view('liacruz', viewerId: 'me', from: from))!;
      await demo.follow(lia.profile.userId, viewerId: 'me');

      final followed = (await demo.view(
        'liacruz',
        viewerId: 'me',
        from: from,
      ))!;
      expect(followed.access, GridAccess.private);
      expect(followed.grid.checkIns, isEmpty);
    });

    test("the feed holds Bea's and Migo's posts", () async {
      final page = await demo.feed(viewerId: 'me');

      expect(page.followsAnyone, isTrue);
      final bea = page.posts.firstWhere(
        (p) => p.author.username == 'beasantos',
      );
      final migo = page.posts.firstWhere(
        (p) => p.author.username == 'migoreyes',
      );
      expect(bea.habit.name, 'Gym');
      expect(bea.streakDay, 61);
      expect(bea.strip, everyElement(isTrue));
      expect(bea.photoUrl, isNull);
      expect((bea.grooveCount, bea.grooved), (7, false));
      expect((migo.grooveCount, migo.grooved), (12, true));
    });

    test('grooving and ungrooving change the count', () async {
      final bea = (await demo.feed(viewerId: 'me')).posts.first;
      await demo.groove(bea.id);
      var again = (await demo.feed(viewerId: 'me')).posts.first;
      expect((again.grooveCount, again.grooved), (8, true));

      await demo.ungroove(bea.id, viewerId: 'me');
      again = (await demo.feed(viewerId: 'me')).posts.first;
      expect((again.grooveCount, again.grooved), (7, false));
    });

    test('unfollowing someone takes their posts out of the feed', () async {
      await demo.unfollow('demo-bea', viewerId: 'me');
      final page = await demo.feed(viewerId: 'me');
      expect(page.posts.map((p) => p.author.username), ['migoreyes']);
    });

    test('nobody has an unknown username', () async {
      expect(await demo.view('nobody', viewerId: 'me', from: from), isNull);
    });

    test('hiding or reporting a post takes it out of the feed', () async {
      await demo.hidePost('demo-post-bea');
      await demo.reportPost('demo-post-migo', ReportReason.spam);
      expect((await demo.feed(viewerId: 'me')).posts, isEmpty);
    });

    test('blocking Bea unfollows her and hides her everywhere', () async {
      await demo.block('demo-bea', viewerId: 'me');

      final page = await demo.feed(viewerId: 'me');
      expect(page.posts.map((p) => p.author.username), ['migoreyes']);
      expect(await demo.search('bea', viewerId: 'me'), isEmpty);
      final bea = (await demo.view('beasantos', viewerId: 'me', from: from))!;
      expect(bea.blocked, isTrue);
      expect(bea.access, GridAccess.blocked);
      expect(bea.grid.habits, isEmpty);
    });

    test('the blocked list is newest first; unblocking empties it', () async {
      await demo.block('demo-bea', viewerId: 'me');
      await demo.block('demo-jun', viewerId: 'me');
      await demo.block('demo-bea', viewerId: 'me');
      expect((await demo.blocked(viewerId: 'me')).map((p) => p.username), [
        'jun_delacruz',
        'beasantos',
      ]);

      await demo.unblock('demo-bea', viewerId: 'me');
      await demo.unblock('demo-jun', viewerId: 'me');
      expect(await demo.blocked(viewerId: 'me'), isEmpty);
      final bea = (await demo.view('beasantos', viewerId: 'me', from: from))!;
      // Follows don't come back.
      expect(bea.access, GridAccess.notFollowing);
    });

    test('communities: the seeded list, two joined', () async {
      final list = await demo.communities(viewerId: 'me');
      expect(list.map((c) => c.slug), [
        'gym-rats-ph',
        'daily-readers',
        'morning-runners',
        'lakad-lang',
        'ipon-gang',
        'language-learners',
      ]);
      expect(
        [
          for (final c in list)
            if (c.joined) c.slug,
        ],
        [
          'gym-rats-ph',
          'lakad-lang',
        ],
      );
    });

    test('a joined community shows members’ posts, people not followed '
        'too, newest first', () async {
      final page = (await demo.communityPage('gym-rats-ph', viewerId: 'me'))!;
      expect(page.community.name, 'Gym rats PH');
      expect(page.posts.map((p) => p.author.username), [
        'paolocruz',
        'beasantos',
      ]);
      // Paolo isn't followed: he stays out of the friends feed.
      final feed = await demo.feed(viewerId: 'me');
      expect(
        feed.posts.map((p) => p.author.username),
        isNot(contains('paolocruz')),
      );
    });

    test('a community not joined shows no posts until joined', () async {
      var page = (await demo.communityPage('daily-readers', viewerId: 'me'))!;
      expect(page.community.joined, isFalse);
      expect(page.posts, isEmpty);

      await demo.joinCommunity(page.community.id);
      page = (await demo.communityPage('daily-readers', viewerId: 'me'))!;
      expect(page.community.joined, isTrue);
      expect(page.community.memberCount, 843);
      expect(page.posts.map((p) => p.author.username), ['migoreyes']);

      await demo.leaveCommunity(page.community.id, viewerId: 'me');
      page = (await demo.communityPage('daily-readers', viewerId: 'me'))!;
      expect(page.community.joined, isFalse);
    });

    test('hidden posts and blocked people leave a community', () async {
      await demo.hidePost('demo-post-paolo');
      await demo.block('demo-bea', viewerId: 'me');
      final page = (await demo.communityPage('gym-rats-ph', viewerId: 'me'))!;
      expect(page.posts, isEmpty);
    });

    test('no community at an unknown slug', () async {
      expect(await demo.communityPage('nope', viewerId: 'me'), isNull);
    });
  });

  test('communityFromRemote reads a communities row', () {
    final c = communityFromRemote(
      const {
        'id': 'c1',
        'slug': 'gym-rats-ph',
        'name': 'Gym rats PH',
        'description': 'Lift.',
        'topic': 'GYM',
        'color': '#3CCF6E',
        'member_count': 12,
      },
      joined: {'c1'},
    );
    expect(c.slug, 'gym-rats-ph');
    expect(c.topic, 'GYM');
    expect(c.memberCount, 12);
    expect(c.joined, isTrue);
    expect(c.initial, 'G');
    expect(c.withJoined(on: false).memberCount, 11);
  });
}
