import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/friend.dart';

/// In-memory [FriendsRepository] for widget tests: [people] to find, who
/// [following] holds, and each person's [grids]. [failWith] makes every
/// call throw it (e.g. a `SocketException` for the offline state).
class FakeFriendsRepository implements FriendsRepository {
  FakeFriendsRepository({
    List<PublicProfile> people = const [],
    Set<String> following = const {},
    Map<String, SharedGrid> grids = const {},
  }) : people = [...people],
       following = {...following},
       grids = {...grids};

  final List<PublicProfile> people;

  /// User ids the viewer follows.
  final Set<String> following;

  /// Grids by user id.
  final Map<String, SharedGrid> grids;

  Exception? failWith;

  /// Every follow (true) and unfollow (false), in order, by user id.
  final List<(String, bool)> changes = [];

  void _check() {
    if (failWith case final error?) throw error;
  }

  @override
  Future<List<PublicProfile>> search(
    String query, {
    required String viewerId,
  }) async {
    _check();
    final prefix = usernameQuery(query);
    if (prefix.isEmpty) return const [];
    return [
      for (final p in people)
        if (p.username.startsWith(prefix) && p.userId != viewerId) p,
    ]..sort((a, b) => a.username.compareTo(b.username));
  }

  @override
  Future<FriendView?> view(
    String username, {
    required String viewerId,
    required LocalDate from,
  }) async {
    _check();
    final name = usernameQuery(username);
    final matches = people.where((p) => p.username == name);
    if (matches.isEmpty) return null;
    final profile = matches.first;
    final isFollowing = following.contains(profile.userId);
    return FriendView(
      profile: profile,
      following: isFollowing,
      grid: isFollowing && profile.gridPublic
          ? grids[profile.userId] ?? const SharedGrid()
          : const SharedGrid(),
    );
  }

  @override
  Future<void> follow(String userId, {required String viewerId}) async {
    _check();
    following.add(userId);
    changes.add((userId, true));
  }

  @override
  Future<void> unfollow(String userId, {required String viewerId}) async {
    _check();
    following.remove(userId);
    changes.add((userId, false));
  }
}
