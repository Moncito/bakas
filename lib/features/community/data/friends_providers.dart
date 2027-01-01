import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/community/data/communities_providers.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/data/posts_controller.dart';
import 'package:bakas/features/community/data/stop_sharing.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/profile/data/profile_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

/// Weeks of a friend's grid on FriendProfile (prototype: 26).
const int friendGridWeeks = 26;

/// What the signed-in user may see of `@username` (keyed by the username,
/// without `@`), or null if nobody has it. Online: errors from a lost
/// connection come through as they are (see `isOfflineError`), and it
/// doesn't retry by itself.
final FutureProviderFamily<FriendView?, String> friendViewProvider =
    FutureProvider.autoDispose.family<FriendView?, String>(
      (ref, username) {
        final user = ref.watch(signedInUserProvider);
        if (user == null) return null;
        final today = ref.watch(todayProvider);
        return ref
            .watch(friendsRepositoryProvider)
            .view(
              username,
              viewerId: user.userId,
              from: today.startOfWeek.addDays(-7 * (friendGridWeeks - 1)),
            );
      },
      // No automatic retries: FriendProfile shows the error with Try again.
      retry: (_, _) => null,
    );

/// The signed-in user's own check-in days (not freezes) over a friend's
/// grid, for "Side by side" on FriendProfile. From this phone, offline.
final StreamProvider<Set<LocalDate>> myFriendGridDaysProvider =
    StreamProvider.autoDispose<Set<LocalDate>>((ref) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(const {});
      final today = ref.watch(todayProvider);
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchUserCheckIns(
            user.userId,
            from: today.startOfWeek.addDays(-7 * (friendGridWeeks - 1)),
            to: today,
          )
          .map(
            (checkIns) => {
              for (final c in checkIns) LocalDate.parse(c.checkedDate),
            },
          );
    });

/// People whose username starts with what was typed (see [usernameQuery]),
/// the signed-in user left out. Empty for an empty query.
final FutureProviderFamily<List<PublicProfile>, String> userSearchProvider =
    FutureProvider.autoDispose.family<List<PublicProfile>, String>((
      ref,
      query,
    ) async {
      final user = ref.watch(signedInUserProvider);
      if (user == null || usernameQuery(query).isEmpty) return const [];
      return ref
          .watch(friendsRepositoryProvider)
          .search(query, viewerId: user.userId);
    });

/// Follows or unfollows [profile], then refreshes their profile view.
Future<void> setFollowing(
  WidgetRef ref,
  PublicProfile profile, {
  required bool follow,
}) async {
  final user = ref.read(signedInUserProvider);
  if (user == null) return;
  final repository = ref.read(friendsRepositoryProvider);
  if (follow) {
    await repository.follow(profile.userId, viewerId: user.userId);
  } else {
    await repository.unfollow(profile.userId, viewerId: user.userId);
  }
  ref.invalidate(friendViewProvider(profile.username));
}

/// Blocks or unblocks [profile] (FriendProfile, Blocked people), then
/// refreshes what blocking changes: their profile, the feed, search and
/// the blocked list.
Future<void> setBlocked(
  WidgetRef ref,
  PublicProfile profile, {
  required bool block,
}) async {
  final user = ref.read(signedInUserProvider);
  if (user == null) return;
  final repository = ref.read(friendsRepositoryProvider);
  if (block) {
    await repository.block(profile.userId, viewerId: user.userId);
  } else {
    await repository.unblock(profile.userId, viewerId: user.userId);
  }
  ref
    ..track(block ? AnalyticsEvent.userBlocked : AnalyticsEvent.userUnblocked)
    ..invalidate(friendViewProvider(profile.username))
    ..invalidate(feedProvider)
    ..invalidate(communityProvider)
    ..invalidate(userSearchProvider);
  if (block) ref.invalidate(blockedPeopleProvider);
}

/// Settings › "Friends can see my grid": on by default; null until the
/// profile is on this phone (after the first sync or edit), when it can't
/// be changed yet.
final Provider<bool?> myGridPublicProvider = Provider.autoDispose<bool?>(
  (ref) => switch (ref.watch(myProfileProvider)) {
    AsyncData(value: final profile?) => profile.gridPublic,
    _ => null,
  },
);

/// Saves "Friends can see my grid" on this phone; sync pushes it.
Future<void> setGridPublic(WidgetRef ref, {required bool shared}) async {
  final user = ref.read(signedInUserProvider);
  if (user == null) return;
  await ref
      .read(appDatabaseProvider)
      .profilesDao
      .setGridPublic(userId: user.userId, gridPublic: shared);
}

/// The Friends feed: friends' latest shared check-in photos. Online:
/// errors from a lost connection come through as they are (see
/// `isOfflineError`), and it doesn't retry by itself.
final AsyncNotifierProvider<FeedController, FeedPage> feedProvider =
    AsyncNotifierProvider.autoDispose<FeedController, FeedPage>(
      FeedController.new,
      // No automatic retries: the feed shows the error with Try again.
      retry: (_, _) => null,
    );

/// Loads the feed, reloads it (pull to refresh, Try again), grooves, hides,
/// reports and blocks (see [PostsController]).
class FeedController extends AsyncNotifier<FeedPage>
    with PostsController<FeedPage> {
  @override
  Future<FeedPage> build() async {
    final user = ref.watch(signedInUserProvider);
    if (user == null) return const FeedPage();
    return ref.watch(friendsRepositoryProvider).feed(viewerId: user.userId);
  }

  @override
  List<FeedPost> postsOf(FeedPage page) => page.posts;

  @override
  FeedPage withPosts(FeedPage page, List<FeedPost> posts) =>
      page.copyWith(posts: posts);

  @override
  void afterBlock() => ref.invalidate(communityProvider);
}

/// The people the signed-in user blocked, the latest first (Settings ›
/// Blocked people). Online: errors from a lost connection come through as
/// they are (see `isOfflineError`), and it doesn't retry by itself.
final AsyncNotifierProvider<BlockedPeopleController, List<PublicProfile>>
blockedPeopleProvider =
    AsyncNotifierProvider.autoDispose<
      BlockedPeopleController,
      List<PublicProfile>
    >(
      BlockedPeopleController.new,
      // No automatic retries: Blocked people shows the error with Try again.
      retry: (_, _) => null,
    );

/// Loads the blocked list and unblocks.
class BlockedPeopleController extends AsyncNotifier<List<PublicProfile>> {
  @override
  Future<List<PublicProfile>> build() async {
    final user = ref.watch(signedInUserProvider);
    if (user == null) return const [];
    return ref.watch(friendsRepositoryProvider).blocked(viewerId: user.userId);
  }

  /// Unblocks [profile]: off the list at once, then on the server. On
  /// failure they go back where they were and the error is rethrown.
  Future<void> unblock(PublicProfile profile) async {
    final user = ref.read(signedInUserProvider);
    final before = state.value;
    if (user == null || before == null) return;
    state = AsyncData([...before.where((p) => p.userId != profile.userId)]);
    try {
      await ref
          .read(friendsRepositoryProvider)
          .unblock(profile.userId, viewerId: user.userId);
    } on Object catch (error) {
      debugPrint('Unblock failed: $error');
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
    unawaited(
      ref.read(analyticsProvider).capture(AnalyticsEvent.userUnblocked),
    );
    if (!ref.mounted) return;
    ref
      ..invalidate(friendViewProvider(profile.username))
      ..invalidate(feedProvider)
      ..invalidate(communityProvider)
      ..invalidate(userSearchProvider);
  }
}

/// The photos the signed-in user shared that others can still see, the
/// latest first (Settings › Photos you've shared). Online: errors from a
/// lost connection come through as they are (see `isOfflineError`), and it
/// doesn't retry by itself.
final AsyncNotifierProvider<MySharedPhotosController, List<SharedPost>>
mySharedPhotosProvider =
    AsyncNotifierProvider.autoDispose<
      MySharedPhotosController,
      List<SharedPost>
    >(
      MySharedPhotosController.new,
      // No automatic retries: the screen shows the error with Try again.
      retry: (_, _) => null,
    );

/// Loads the photos shared and takes them back.
class MySharedPhotosController extends AsyncNotifier<List<SharedPost>> {
  @override
  Future<List<SharedPost>> build() async {
    final user = ref.watch(signedInUserProvider);
    if (user == null) return const [];
    final dao = ref.watch(appDatabaseProvider).sharedPhotosDao;
    final posts = await ref
        .watch(friendsRepositoryProvider)
        .mySharedPhotos(viewerId: user.userId);
    // Already taken back, waiting for a connection.
    final removals = {
      for (final r in await dao.removals(user.userId)) (r.habitId, r.date),
    };
    return [
      for (final post in posts)
        if (!removals.contains((post.habitId, post.date.iso)) &&
            !removals.contains((post.habitId, '')))
          post,
    ];
  }

  /// Stops sharing [post]: off the list at once, then on the server.
  Future<StopSharingResult> stop(SharedPost post) {
    // Kept alive meanwhile: the screen may be closed.
    final stopSharing = ref.read(stopSharingProvider);
    if (state.value case final posts?) {
      state = AsyncData([...posts.where((p) => p.id != post.id)]);
    }
    return stopSharing(
      habitId: post.habitId,
      date: post.date,
      onServer: true,
    );
  }
}
