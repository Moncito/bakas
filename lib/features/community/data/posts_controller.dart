import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/moderation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What every list of shared posts does (the Friends feed, a community):
/// reload, groove, hide, report and block, each at once on screen and then
/// on the server, put back as it was when the server says no.
///
/// [T] is the loaded page; [postsOf] and [withPosts] read and replace its
/// posts.
mixin PostsController<T> on AsyncNotifier<T> {
  /// The posts on [page], in order.
  @protected
  List<FeedPost> postsOf(T page);

  /// [page] with [posts] in place of its posts.
  @protected
  T withPosts(T page, List<FeedPost> posts);

  /// Refreshes the other lists that show a blocked person's posts (their
  /// profile, search and the blocked list are done already).
  @protected
  void afterBlock() {}

  /// Loads the page again. Completes when it's in, also when it failed (the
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
    _setGroove(post.id, on: on);
    final repository = ref.read(friendsRepositoryProvider);
    try {
      if (on) {
        await repository.groove(post.id);
        _track(AnalyticsEvent.grooved);
      } else {
        await repository.ungroove(post.id, viewerId: user.userId);
      }
    } on Object catch (error) {
      debugPrint('Groove failed: $error');
      if (ref.mounted) _setGroove(post.id, on: !on);
      rethrow;
    }
  }

  /// Hides [post] from the viewer: at once on screen, then on the server.
  /// On failure the post comes back and the error is rethrown.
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

  /// Blocks [author]: their posts leave the list at once, then the block
  /// is saved and the list reloads. On failure their posts come back and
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
    afterBlock();
    await refresh();
  }

  void _track(String event, [Map<String, Object> properties = const {}]) =>
      unawaited(ref.read(analyticsProvider).capture(event, properties));

  /// Takes the posts [which] picks out of the list, then runs [save]. If
  /// [save] fails they go back where they were and its error is rethrown.
  Future<void> _takeOut(
    bool Function(FeedPost post) which,
    Future<void> Function() save,
  ) async {
    final before = state.value;
    if (before == null) return;
    final posts = postsOf(before);
    state = AsyncData(withPosts(before, [...posts.where((p) => !which(p))]));
    try {
      await save();
    } on Object catch (error) {
      debugPrint('Post change failed: $error');
      final now = state.value;
      if (ref.mounted && now != null) {
        // Put back what was taken out, in the list's order, keeping
        // whatever else changed meanwhile (e.g. a groove).
        final kept = {for (final p in postsOf(now)) p.id: p};
        state = AsyncData(
          withPosts(now, [
            for (final p in posts)
              if (which(p) || kept.containsKey(p.id)) kept[p.id] ?? p,
          ]),
        );
      }
      rethrow;
    }
  }

  void _setGroove(String postId, {required bool on}) {
    final page = state.value;
    if (page == null) return;
    state = AsyncData(
      withPosts(page, [
        for (final p in postsOf(page))
          p.id == postId ? p.withGroove(on: on) : p,
      ]),
    );
  }
}
