import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
