import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';

/// In-memory [FriendsRepository] for widget tests: [people] to find, who
/// [following] holds, each person's [grids] and the feed's [posts].
/// [failWith] makes every call throw it (e.g. a `SocketException` for the
/// offline state); [grooveFailWith] only grooving and ungrooving.
class FakeFriendsRepository implements FriendsRepository {
  FakeFriendsRepository({
    List<PublicProfile> people = const [],
    Set<String> following = const {},
    Map<String, SharedGrid> grids = const {},
    List<FeedPost> posts = const [],
  }) : people = [...people],
       following = {...following},
       grids = {...grids},
       posts = [...posts];

  final List<PublicProfile> people;

  /// User ids the viewer follows.
  final Set<String> following;

  /// Grids by user id.
  final Map<String, SharedGrid> grids;

  /// The feed, newest first (the viewer's own posts are left out).
  final List<FeedPost> posts;

  Exception? failWith;
  Exception? grooveFailWith;

  /// Every groove (true) and ungroove (false), in order, by post id.
  final List<(String, bool)> grooves = [];

  /// How many times the feed was loaded.
  int feedLoads = 0;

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

  @override
  Future<FeedPage> feed({required String viewerId}) async {
    _check();
    feedLoads++;
    final visible = [
      for (final p in posts)
        if (p.author.userId != viewerId) p,
    ];
    return FeedPage(
      posts: visible,
      followsAnyone: following.isNotEmpty || visible.isNotEmpty,
    );
  }

  @override
  Future<void> groove(String postId) => _setGroove(postId, on: true);

  @override
  Future<void> ungroove(String postId, {required String viewerId}) =>
      _setGroove(postId, on: false);

  Future<void> _setGroove(String postId, {required bool on}) async {
    _check();
    if (grooveFailWith case final error?) throw error;
    final i = posts.indexWhere((p) => p.id == postId);
    if (i >= 0) posts[i] = posts[i].withGroove(on: on);
    grooves.add((postId, on));
  }
}
