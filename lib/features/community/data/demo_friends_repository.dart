import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/friend.dart';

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
class DemoFriendsRepository implements FriendsRepository {
  DemoFriendsRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Set<String> _following = {'demo-bea', 'demo-migo'};

  @override
  Future<List<PublicProfile>> search(
    String query, {
    required String viewerId,
  }) async {
    final prefix = usernameQuery(query);
    if (prefix.isEmpty) return const [];
    return [
      for (final p in _people)
        if (p.profile.username.startsWith(prefix)) p.profile,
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
    final following = _following.contains(p.profile.userId);
    if (!following || !p.profile.gridPublic) {
      return FriendView(profile: p.profile, following: following);
    }
    final today = LocalDate.fromDateTime(_clock());
    return FriendView(
      profile: p.profile,
      following: true,
      grid: SharedGrid(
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
      ),
    );
  }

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
}
