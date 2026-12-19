import 'package:bakas/features/community/domain/feed.dart';
import 'package:flutter/foundation.dart';

/// A public group about one kind of habit (PROJECT_PLAN §5.1, decided Dec
/// 2026): we seed the list, people join and leave, and members see the
/// check-in photos shared to it.
@immutable
class Community {
  const Community({
    required this.id,
    required this.slug,
    required this.name,
    required this.description,
    required this.topic,
    required this.color,
    this.memberCount = 0,
    this.joined = false,
  });

  /// Server id (what shares are sent to).
  final String id;

  /// Its address in the app (`/friends/communities/:slug`).
  final String slug;

  final String name;
  final String description;

  /// The kind of habit, shown under the name ("GYM").
  final String topic;

  /// A habit color, `#RRGGBB`.
  final String color;

  /// How many people joined (the viewer included).
  final int memberCount;

  /// Whether the viewer joined.
  final bool joined;

  /// The first letter of [name], for its square.
  String get initial =>
      name.isEmpty ? '' : String.fromCharCode(name.runes.first);

  /// This community with the viewer joined ([on] true) or not; the member
  /// count follows.
  Community withJoined({required bool on}) {
    if (on == joined) return this;
    return Community(
      id: id,
      slug: slug,
      name: name,
      description: description,
      topic: topic,
      color: color,
      memberCount: on
          ? memberCount + 1
          : memberCount > 0
          ? memberCount - 1
          : 0,
      joined: on,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Community &&
      other.id == id &&
      other.slug == slug &&
      other.name == name &&
      other.description == description &&
      other.topic == topic &&
      other.color == color &&
      other.memberCount == memberCount &&
      other.joined == joined;

  @override
  int get hashCode => Object.hash(
    id,
    slug,
    name,
    description,
    topic,
    color,
    memberCount,
    joined,
  );
}

/// A community and the latest posts its members shared to it, newest
/// first. Only members get posts.
@immutable
class CommunityPage {
  const CommunityPage({required this.community, this.posts = const []});

  final Community community;
  final List<FeedPost> posts;

  CommunityPage copyWith({Community? community, List<FeedPost>? posts}) =>
      CommunityPage(
        community: community ?? this.community,
        posts: posts ?? this.posts,
      );

  @override
  bool operator ==(Object other) =>
      other is CommunityPage &&
      other.community == community &&
      listEquals(other.posts, posts);

  @override
  int get hashCode => Object.hash(community, Object.hashAll(posts));
}
