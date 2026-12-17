import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/moderation.dart';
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

/// Loads the feed, reloads it (pull to refresh, Try again) and grooves.
class FeedController extends AsyncNotifier<FeedPage> {
  @override
  Future<FeedPage> build() async {
    final user = ref.watch(signedInUserProvider);
    if (user == null) return const FeedPage();
    return ref.watch(friendsRepositoryProvider).feed(viewerId: user.userId);
  }

  /// Loads the feed again. Completes when it's in, also when it failed (the
  /// state holds the error).
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on Object catch (_) {
      // Shown by the screen.
    }
  }

  /// Grooves [post] or takes the groove back: at once on screen, then on
  /// the server. On failure the post goes back as it was and the error is
  /// rethrown.
  Future<void> toggleGroove(FeedPost post) async {
    final user = ref.read(signedInUserProvider);
    if (user == null || state.value == null) return;
    final on = !post.grooved;
    _update(post.id, on: on);
    final repository = ref.read(friendsRepositoryProvider);
    try {
      if (on) {
        await repository.groove(post.id);
        unawaited(
          ref.read(analyticsProvider).capture(AnalyticsEvent.grooved),
        );
      } else {
        await repository.ungroove(post.id, viewerId: user.userId);
      }
    } on Object catch (error) {
      debugPrint('Groove failed: $error');
      if (ref.mounted) _update(post.id, on: !on);
      rethrow;
    }
  }

  /// Hides [post] from the viewer's feed: at once on screen, then on the
  /// server. On failure the post comes back and the error is rethrown.
  Future<void> hide(FeedPost post) => _takeOut(
    (p) => p.id == post.id,
    () async {
      await ref.read(friendsRepositoryProvider).hidePost(post.id);
      _track(AnalyticsEvent.postHidden);
    },
  );

  /// Reports [post] for [reason], which also hides it: at once on screen,
  /// then on the server. On failure the post comes back and the error is
  /// rethrown.
  Future<void> report(FeedPost post, ReportReason reason) => _takeOut(
    (p) => p.id == post.id,
    () async {
      await ref.read(friendsRepositoryProvider).reportPost(post.id, reason);
      _track(AnalyticsEvent.postReported, {'reason': reason.name});
    },
  );

  /// Blocks [author]: their posts leave the feed at once, then the block
  /// is saved and the feed reloads. On failure their posts come back and
  /// the error is rethrown.
  Future<void> block(PublicProfile author) async {
    final user = ref.read(signedInUserProvider);
    if (user == null) return;
    await _takeOut((p) => p.author.userId == author.userId, () async {
      await ref
          .read(friendsRepositoryProvider)
          .block(author.userId, viewerId: user.userId);
      _track(AnalyticsEvent.userBlocked);
    });
    if (!ref.mounted) return;
    ref
      ..invalidate(friendViewProvider(author.username))
      ..invalidate(userSearchProvider)
      ..invalidate(blockedPeopleProvider);
    await refresh();
  }

  void _track(String event, [Map<String, Object> properties = const {}]) =>
      unawaited(ref.read(analyticsProvider).capture(event, properties));

  /// Takes the posts [which] picks out of the feed, then runs [save]. If
  /// [save] fails they go back where they were and its error is rethrown.
  Future<void> _takeOut(
    bool Function(FeedPost post) which,
    Future<void> Function() save,
  ) async {
    final before = state.value;
    if (before == null) return;
    state = AsyncData(
      before.copyWith(posts: [...before.posts.where((p) => !which(p))]),
    );
    try {
      await save();
    } on Object catch (error) {
      debugPrint('Feed change failed: $error');
      final now = state.value;
      if (ref.mounted && now != null) {
        // Put back what was taken out, in the feed's order, keeping
        // whatever else changed meanwhile (e.g. a groove).
        final kept = {for (final p in now.posts) p.id: p};
        state = AsyncData(
          now.copyWith(
            posts: [
              for (final p in before.posts)
                if (which(p) || kept.containsKey(p.id)) kept[p.id] ?? p,
            ],
          ),
        );
      }
      rethrow;
    }
  }

  void _update(String postId, {required bool on}) {
    final page = state.value;
    if (page == null) return;
    state = AsyncData(
      page.copyWith(
        posts: [
          for (final p in page.posts) p.id == postId ? p.withGroove(on: on) : p,
        ],
      ),
    );
  }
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
      ..invalidate(userSearchProvider);
  }
}
