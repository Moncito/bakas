import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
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
  /// 12, Migo's already grooved).
  final Map<String, ({String userId, String habitId, int ago, int others})>
  _posts = {
    'demo-post-bea': (
      userId: 'demo-bea',
      habitId: 'bea-gym',
      ago: 2,
      others: 7,
    ),
    'demo-post-migo': (
      userId: 'demo-migo',
      habitId: 'migo-read',
      ago: 5,
      others: 11,
    ),
  };
  final Set<String> _grooved = {'demo-post-migo'};

  @override
  Future<FeedPage> feed({required String viewerId}) async {
    final now = _clock();
    final today = LocalDate.fromDateTime(now);
    final posts = <FeedPost>[];
    for (final MapEntry(key: id, value: post) in _posts.entries) {
      final person = _people.firstWhere((p) => p.profile.userId == post.userId);
      if (!_following.contains(post.userId) || _hidden.contains(id)) continue;
      final habit = person.habits
          .firstWhere((h) => h.habit.id == post.habitId)
          .habit;
      final grid = _grid(
        person,
        from: today.addDays(-feedStripDays * 6),
        today: today,
      );
      final grooved = _grooved.contains(id);
      posts.add(
        FeedPost(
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
        ),
      );
    }
    return FeedPage(posts: posts, followsAnyone: _following.isNotEmpty);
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
}
