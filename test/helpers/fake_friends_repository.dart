import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/moderation.dart';

/// In-memory [FriendsRepository] for widget tests: [people] to find, who
/// [following] holds, each person's [grids] and the feed's [posts].
/// [failWith] makes every call throw it (e.g. a `SocketException` for the
/// offline state); [grooveFailWith] only grooving and ungrooving;
/// [moderationFailWith] hiding, reporting, blocking and unblocking.
class FakeFriendsRepository implements FriendsRepository {
  FakeFriendsRepository({
    List<PublicProfile> people = const [],
    Set<String> following = const {},
    Map<String, SharedGrid> grids = const {},
    List<FeedPost> posts = const [],
    List<String> blockedIds = const [],
    List<SharedPost> shared = const [],
    List<Community> communities = const [],
    Map<String, List<FeedPost>> communityPosts = const {},
  }) : communityList = [...communities],
       communityPosts = {...communityPosts},
       shared = [...shared],
       people = [...people],
       following = {...following},
       grids = {...grids},
       posts = [...posts],
       blockedIds = [...blockedIds];

  final List<PublicProfile> people;

  /// What the viewer shared, the latest first.
  final List<SharedPost> shared;

  /// Every community, in order; `joined` says whether the viewer joined.
  final List<Community> communityList;

  /// What members see in each community, by slug, newest first.
  final Map<String, List<FeedPost>> communityPosts;

  /// Every join (true) and leave (false), in order, by community id.
  final List<(String, bool)> memberships = [];

  /// Makes joining and leaving throw it.
  Exception? joinFailWith;

  /// How many times a community page was loaded.
  int communityLoads = 0;

  /// User ids the viewer follows.
  final Set<String> following;

  /// Grids by user id.
  final Map<String, SharedGrid> grids;

  /// The feed, newest first (the viewer's own posts are left out).
  final List<FeedPost> posts;

  Exception? failWith;
  Exception? grooveFailWith;
  Exception? moderationFailWith;

  /// User ids the viewer blocked, the latest block last.
  final List<String> blockedIds;

  /// Posts hidden (reported ones too), in order.
  final List<String> hidden = [];

  /// Every report, in order.
  final List<(String, ReportReason)> reports = [];

  /// Every block (true) and unblock (false), in order, by user id.
  final List<(String, bool)> blocks = [];

  /// How many times the blocked list was loaded.
  int blockedLoads = 0;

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
        if (p.username.startsWith(prefix) &&
            p.userId != viewerId &&
            !blockedIds.contains(p.userId))
          p,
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
    if (blockedIds.contains(profile.userId)) {
      return FriendView(profile: profile, following: false, blocked: true);
    }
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
        if (p.author.userId != viewerId &&
            !hidden.contains(p.id) &&
            !blockedIds.contains(p.author.userId))
          p,
    ];
    return FeedPage(
      posts: visible,
      followsAnyone: following.isNotEmpty || visible.isNotEmpty,
    );
  }

  @override
  Future<List<SharedPost>> mySharedPhotos({required String viewerId}) async {
    _check();
    return [...shared];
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

  void _checkModeration() {
    _check();
    if (moderationFailWith case final error?) throw error;
  }

  @override
  Future<void> hidePost(String postId) async {
    _checkModeration();
    hidden.add(postId);
  }

  @override
  Future<void> reportPost(String postId, ReportReason reason) async {
    _checkModeration();
    reports.add((postId, reason));
    hidden.add(postId);
  }

  @override
  Future<void> block(String userId, {required String viewerId}) async {
    _checkModeration();
    following.remove(userId);
    if (!blockedIds.contains(userId)) blockedIds.add(userId);
    blocks.add((userId, true));
  }

  @override
  Future<void> unblock(String userId, {required String viewerId}) async {
    _checkModeration();
    blockedIds.remove(userId);
    blocks.add((userId, false));
  }

  @override
  Future<List<PublicProfile>> blocked({required String viewerId}) async {
    _check();
    blockedLoads++;
    return [
      for (final id in blockedIds.reversed)
        ...people.where((p) => p.userId == id),
    ];
  }

  @override
  Future<List<Community>> communities({required String viewerId}) async {
    _check();
    return [...communityList];
  }

  @override
  Future<CommunityPage?> communityPage(
    String slug, {
    required String viewerId,
  }) async {
    _check();
    communityLoads++;
    final found = communityList.where((c) => c.slug == slug);
    if (found.isEmpty) return null;
    final community = found.first;
    if (!community.joined) return CommunityPage(community: community);
    return CommunityPage(
      community: community,
      posts: [
        for (final p in communityPosts[slug] ?? const <FeedPost>[])
          if (!hidden.contains(p.id) && !blockedIds.contains(p.author.userId))
            p,
      ],
    );
  }

  @override
  Future<void> joinCommunity(String communityId) async {
    _check();
    if (joinFailWith case final error?) throw error;
    memberships.add((communityId, true));
    _setJoined(communityId, on: true);
  }

  @override
  Future<void> leaveCommunity(
    String communityId, {
    required String viewerId,
  }) async {
    _check();
    if (joinFailWith case final error?) throw error;
    memberships.add((communityId, false));
    _setJoined(communityId, on: false);
  }

  void _setJoined(String communityId, {required bool on}) {
    for (final (i, c) in communityList.indexed) {
      if (c.id == communityId) communityList[i] = c.withJoined(on: on);
    }
  }
}
