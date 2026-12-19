import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/data/posts_controller.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show AsyncNotifierProviderFamily;

/// Every community, with whether the signed-in user joined (Friends ›
/// Communities). Online: errors from a lost connection come through as
/// they are (see `isOfflineError`), and it doesn't retry by itself.
final AsyncNotifierProvider<CommunitiesController, List<Community>>
communitiesProvider =
    AsyncNotifierProvider.autoDispose<CommunitiesController, List<Community>>(
      CommunitiesController.new,
      // No automatic retries: Communities shows the error with Try again.
      retry: (_, _) => null,
    );

/// Loads the communities, reloads them and joins or leaves one.
class CommunitiesController extends AsyncNotifier<List<Community>> {
  @override
  Future<List<Community>> build() async {
    final user = ref.watch(signedInUserProvider);
    if (user == null) return const [];
    return ref
        .watch(friendsRepositoryProvider)
        .communities(viewerId: user.userId);
  }

  /// Loads the list again. Completes when it's in, also when it failed (the
  /// state holds the error).
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on Object catch (_) {
      // Shown by the screen.
    }
  }

  /// Joins [community] ([join] true) or leaves it: at once in the list,
  /// then on the server. On failure it goes back as it was and the error
  /// is rethrown.
  Future<void> setJoined(Community community, {required bool join}) async {
    final user = ref.read(signedInUserProvider);
    if (user == null) return;
    _update(community.id, on: join);
    try {
      await saveMembership(
        ref.read(friendsRepositoryProvider),
        ref.read(analyticsProvider),
        community,
        join: join,
        viewerId: user.userId,
      );
    } on Object catch (error) {
      debugPrint('Joining failed: $error');
      if (ref.mounted) _update(community.id, on: !join);
      rethrow;
    }
  }

  void _update(String id, {required bool on}) {
    final list = state.value;
    if (list == null) return;
    state = AsyncData([
      for (final c in list) c.id == id ? c.withJoined(on: on) : c,
    ]);
  }
}

/// Joins or leaves [community] on the server and records it.
Future<void> saveMembership(
  FriendsRepository repository,
  Analytics analytics,
  Community community, {
  required bool join,
  required String viewerId,
}) async {
  if (join) {
    await repository.joinCommunity(community.id);
  } else {
    await repository.leaveCommunity(community.id, viewerId: viewerId);
  }
  unawaited(
    analytics.capture(
      join ? AnalyticsEvent.communityJoined : AnalyticsEvent.communityLeft,
      {'community': community.slug},
    ),
  );
}

/// The communities the signed-in user joined, for "Also share to" on the
/// check-in sheet. Empty while they load and when they can't (offline):
/// the sheet never waits on the network.
final Provider<List<Community>> joinedCommunitiesProvider =
    Provider.autoDispose<List<Community>>(
      (ref) => [
        for (final c
            in ref.watch(communitiesProvider).value ?? const <Community>[])
          if (c.joined) c,
      ],
    );

/// Which part of the Friends tab shows: friends' posts or communities.
enum FriendsSection { following, communities }

/// The Friends tab's selected section (Following first); kept while the
/// app runs, so it's still there after visiting another tab.
final NotifierProvider<FriendsSectionController, FriendsSection>
friendsSectionProvider =
    NotifierProvider<FriendsSectionController, FriendsSection>(
      FriendsSectionController.new,
    );

/// Holds and changes the Friends tab's section.
class FriendsSectionController extends Notifier<FriendsSection> {
  @override
  FriendsSection build() => FriendsSection.following;

  /// Shows [section].
  void select(FriendsSection section) {
    if (section != state) state = section;
  }
}

/// A community by its slug, with its members' posts when the viewer
/// joined; null when no community has it. Online: errors from a lost
/// connection come through as they are (see `isOfflineError`), and it
/// doesn't retry by itself.
final AsyncNotifierProviderFamily<CommunityController, CommunityPage?, String>
communityProvider = AsyncNotifierProvider.autoDispose
    .family<CommunityController, CommunityPage?, String>(
      CommunityController.new,
      // No automatic retries: Community shows the error with Try again.
      retry: (_, _) => null,
    );

/// Loads a community's page, reloads it, joins or leaves it, and grooves,
/// hides, reports and blocks on its posts (see [PostsController]).
class CommunityController extends AsyncNotifier<CommunityPage?>
    with PostsController<CommunityPage?> {
  CommunityController(this.slug);

  /// The community's address.
  final String slug;

  @override
  Future<CommunityPage?> build() async {
    final user = ref.watch(signedInUserProvider);
    if (user == null) return null;
    return ref
        .watch(friendsRepositoryProvider)
        .communityPage(slug, viewerId: user.userId);
  }

  @override
  List<FeedPost> postsOf(CommunityPage? page) => page?.posts ?? const [];

  @override
  CommunityPage? withPosts(CommunityPage? page, List<FeedPost> posts) =>
      page?.copyWith(posts: posts);

  @override
  void afterBlock() => ref.invalidate(feedProvider);

  /// Joins the community ([join] true) or leaves it: at once on screen (a
  /// member who leaves no longer sees posts), then on the server, then the
  /// page reloads (a new member gets its posts) and so do the communities.
  /// On failure the page goes back as it was and the error is rethrown.
  Future<void> setJoined({required bool join}) async {
    final user = ref.read(signedInUserProvider);
    final before = state.value;
    if (user == null || before == null) return;
    state = AsyncData(
      CommunityPage(
        community: before.community.withJoined(on: join),
        posts: join ? before.posts : const [],
      ),
    );
    try {
      await saveMembership(
        ref.read(friendsRepositoryProvider),
        ref.read(analyticsProvider),
        before.community,
        join: join,
        viewerId: user.userId,
      );
    } on Object catch (error) {
      debugPrint('Joining failed: $error');
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
    ref.invalidate(communitiesProvider);
    if (join && ref.mounted) await refresh();
  }
}
