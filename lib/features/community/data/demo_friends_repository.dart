import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/moderation.dart';

/// A sample person for demo mode: their profile and habits, each with the
/// streak it ends on today.
typedef _DemoPerson = ({
  PublicProfile profile,
  List<({SharedHabit habit, int streak})> habits,
});

final List<_DemoPerson> _people = [
  (
    profile: const PublicProfile(
      userId: 'demo-bea',
      username: 'beasantos',
      displayName: 'Bea Santos',
      squareLight: SquareLight.green,
    ),
    habits: [
      (
        habit: const SharedHabit(id: 'bea-gym', name: 'Gym', color: '#1E8A3E'),
        streak: 61,
      ),
      (
        habit: const SharedHabit(
          id: 'bea-jp',
          name: 'Study Japanese',
          color: '#FBC433',
        ),
        streak: 19,
      ),
    ],
  ),
  (
    profile: const PublicProfile(
      userId: 'demo-migo',
      username: 'migoreyes',
      displayName: 'Migo Reyes',
      squareLight: SquareLight.blue,
    ),
    habits: [
      (
        habit: const SharedHabit(
          id: 'migo-read',
          name: 'Read 20 pages',
          color: '#2AA8E8',
        ),
        streak: 23,
      ),
    ],
  ),
  (
    profile: const PublicProfile(
      userId: 'demo-lia',
      username: 'liacruz',
      displayName: 'Lia Cruz',
      squareLight: SquareLight.coral,
      gridPublic: false,
    ),
    habits: const [],
  ),
  (
    profile: const PublicProfile(
      userId: 'demo-jun',
      username: 'jun_delacruz',
      displayName: 'Jun Dela Cruz',
      squareLight: SquareLight.violet,
    ),
    habits: [
      (
        habit: const SharedHabit(
          id: 'jun-walk',
          name: 'Walk 10k steps',
          color: '#8B5CF6',
        ),
        streak: 8,
      ),
    ],
  ),
  // Not followed: met in Gym rats PH.
  (
    profile: const PublicProfile(
      userId: 'demo-paolo',
      username: 'paolocruz',
      displayName: 'Paolo Cruz',
      squareLight: SquareLight.coral,
    ),
    habits: [
      (
        habit: const SharedHabit(
          id: 'paolo-gym',
          name: 'Gym',
          color: '#3CCF6E',
        ),
        streak: 9,
      ),
    ],
  ),
];

/// The seeded communities (migration `…_create_communities`), with sample
/// member counts.
const List<Community> _communities = [
  Community(
    id: 'demo-gym',
    slug: 'gym-rats-ph',
    name: 'Gym rats PH',
    description: 'Show up, lift, leave a bakas. Any gym, any level.',
    topic: 'GYM',
    color: '#3CCF6E',
    memberCount: 1203,
  ),
  Community(
    id: 'demo-read',
    slug: 'daily-readers',
    name: 'Daily readers',
    description:
        'A few pages a day counts. Share the book, the spot, the cup of '
        'coffee.',
    topic: 'READ',
    color: '#FBC433',
    memberCount: 842,
  ),
  Community(
    id: 'demo-run',
    slug: 'morning-runners',
    name: 'Morning runners',
    description: 'Before the heat and the traffic. Every kilometre counts.',
    topic: 'RUN',
    color: '#2AA8E8',
    memberCount: 1067,
  ),
  Community(
    id: 'demo-lakad',
    slug: 'lakad-lang',
    name: 'Lakad lang',
    description: 'Walks, steps, the long way home.',
    topic: 'WALK',
    color: '#14B8A6',
    memberCount: 355,
  ),
  Community(
    id: 'demo-ipon',
    slug: 'ipon-gang',
    name: 'Ipon gang',
    description: 'Saving a little every day, together.',
    topic: 'SAVE',
    color: '#8B5CF6',
    memberCount: 2310,
  ),
  Community(
    id: 'demo-lang',
    slug: 'language-learners',
    name: 'Language learners',
    description: 'A word, a lesson, a conversation a day.',
    topic: 'STUDY',
    color: '#E8472A',
    memberCount: 598,
  ),
];

/// [FriendsRepository] for demo mode: four sample people, two of them
/// followed, in memory. Deterministic, like the rest of the demo data.
/// Hiding, reporting and blocking last until the app closes.
class DemoFriendsRepository implements FriendsRepository {
  DemoFriendsRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Set<String> _following = {'demo-bea', 'demo-migo'};

  /// Blocked user ids, the latest block last.
  final List<String> _blocked = [];

  /// Posts hidden (or reported) by the viewer.
  final Set<String> _hidden = {};

  /// Communities the viewer joined (prototype Communities: two).
  final Set<String> _joined = {'demo-gym', 'demo-lakad'};

  @override
  Future<List<PublicProfile>> search(
    String query, {
    required String viewerId,
  }) async {
    final prefix = usernameQuery(query);
    if (prefix.isEmpty) return const [];
    return [
      for (final p in _people)
        if (p.profile.username.startsWith(prefix) &&
            !_blocked.contains(p.profile.userId))
          p.profile,
    ]..sort((a, b) => a.username.compareTo(b.username));
  }

  @override
  Future<FriendView?> view(
    String username, {
    required String viewerId,
    required LocalDate from,
  }) async {
    final name = usernameQuery(username);
    final person = _people.where((p) => p.profile.username == name);
    if (person.isEmpty) return null;
    final p = person.first;
    if (_blocked.contains(p.profile.userId)) {
      return FriendView(profile: p.profile, following: false, blocked: true);
    }
    final following = _following.contains(p.profile.userId);
    if (!following || !p.profile.gridPublic) {
      return FriendView(profile: p.profile, following: following);
    }
    return FriendView(
      profile: p.profile,
      following: true,
      grid: _grid(p, from: from, today: LocalDate.fromDateTime(_clock())),
    );
  }

  SharedGrid _grid(
    _DemoPerson p, {
    required LocalDate from,
    required LocalDate today,
  }) => SharedGrid(
    habits: [for (final h in p.habits) h.habit],
    checkIns: [
      for (final (i, h) in p.habits.indexed)
        for (
          var day = from;
          day.iso.compareTo(today.iso) <= 0;
          day = day.addDays(1)
        )
          if (_checked(today, day, h.streak, i))
            (habitId: h.habit.id, date: day, frozen: false),
    ],
  );

  /// The last [streak] days in a row, and a steady pattern before them.
  bool _checked(LocalDate today, LocalDate day, int streak, int seed) {
    final ago = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
    if (ago < streak) return true;
    if (ago == streak) return false;
    return (ago * (3 + seed) + seed) % 5 > 1;
  }

  @override
  Future<void> follow(String userId, {required String viewerId}) async =>
      _following.add(userId);

  @override
  Future<void> unfollow(String userId, {required String viewerId}) async =>
      _following.remove(userId);

  /// Posts by id: Bea's Gym and Migo's reading today, `ago` hours ago,
  /// grooved by `others` people besides the viewer (prototype Feed: 7 and
  /// 12, Migo's already grooved), and posts by people the viewer doesn't
  /// follow, seen only in [communities] they were shared to.
  final Map<
    String,
    ({
      String userId,
      String habitId,
      int ago,
      int others,
      Set<String> communities,
    })
  >
  _posts = {
    'demo-post-bea': (
      userId: 'demo-bea',
      habitId: 'bea-gym',
      ago: 2,
      others: 7,
      communities: {'demo-gym'},
    ),
    'demo-post-migo': (
      userId: 'demo-migo',
      habitId: 'migo-read',
      ago: 5,
      others: 11,
      communities: {'demo-read'},
    ),
    'demo-post-paolo': (
      userId: 'demo-paolo',
      habitId: 'paolo-gym',
      ago: 1,
      others: 3,
      communities: {'demo-gym'},
    ),
    'demo-post-jun': (
      userId: 'demo-jun',
      habitId: 'jun-walk',
      ago: 3,
      others: 2,
      communities: {'demo-lakad'},
    ),
  };
  final Set<String> _grooved = {'demo-post-migo'};

  @override
  Future<FeedPage> feed({required String viewerId}) async {
    final now = _clock();
    final posts = <FeedPost>[];
    for (final MapEntry(key: id, value: post) in _posts.entries) {
      if (!_following.contains(post.userId) || _hidden.contains(id)) continue;
      posts.add(_feedPost(id, now));
    }
    return FeedPage(posts: posts, followsAnyone: _following.isNotEmpty);
  }

  FeedPost _feedPost(String id, DateTime now) {
    final today = LocalDate.fromDateTime(now);
    final post = _posts[id]!;
    final person = _people.firstWhere((p) => p.profile.userId == post.userId);
    final habit = person.habits
        .firstWhere((h) => h.habit.id == post.habitId)
        .habit;
    final grid = _grid(
      person,
      from: today.addDays(-feedStripDays * 6),
      today: today,
    );
    final grooved = _grooved.contains(id);
    return FeedPost(
      id: id,
      author: person.profile,
      habit: habit,
      date: today,
      createdAt: now.toUtc().subtract(Duration(hours: post.ago)),
      photoPath: '${post.userId}/${post.habitId}_${today.iso}.jpg',
      streakDay: grid.habitStreak(habit, today),
      strip: feedStrip(grid, habit, today),
      grooveCount: post.others + (grooved ? 1 : 0),
      grooved: grooved,
    );
  }

  @override
  Future<void> groove(String postId) async => _grooved.add(postId);

  @override
  Future<void> ungroove(String postId, {required String viewerId}) async =>
      _grooved.remove(postId);

  @override
  Future<void> hidePost(String postId) async => _hidden.add(postId);

  @override
  Future<void> reportPost(String postId, ReportReason reason) async =>
      _hidden.add(postId);

  @override
  Future<void> block(String userId, {required String viewerId}) async {
    _following.remove(userId);
    if (!_blocked.contains(userId)) _blocked.add(userId);
  }

  @override
  Future<void> unblock(String userId, {required String viewerId}) async =>
      _blocked.remove(userId);

  @override
  Future<List<PublicProfile>> blocked({required String viewerId}) async => [
    for (final id in _blocked.reversed)
      _people.firstWhere((p) => p.profile.userId == id).profile,
  ];

  @override
  Future<List<SharedPost>> mySharedPhotos({
    required String viewerId,
  }) async => const [];

  @override
  Future<List<Community>> communities({required String viewerId}) async => [
    for (final c in _communities) c.withJoined(on: _joined.contains(c.id)),
  ];

  @override
  Future<CommunityPage?> communityPage(
    String slug, {
    required String viewerId,
  }) async {
    final found = _communities.where((c) => c.slug == slug);
    if (found.isEmpty) return null;
    final community = found.first.withJoined(
      on: _joined.contains(found.first.id),
    );
    if (!community.joined) return CommunityPage(community: community);
    final now = _clock();
    final posts = [
      for (final MapEntry(key: id, value: post) in _posts.entries)
        if (post.communities.contains(community.id) &&
            !_hidden.contains(id) &&
            !_blocked.contains(post.userId))
          _feedPost(id, now),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return CommunityPage(community: community, posts: posts);
  }

  @override
  Future<void> joinCommunity(String communityId) async =>
      _joined.add(communityId);

  @override
  Future<void> leaveCommunity(
    String communityId, {
    required String viewerId,
  }) async => _joined.remove(communityId);
}
