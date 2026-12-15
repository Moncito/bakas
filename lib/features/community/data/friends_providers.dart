import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/profile/data/profile_providers.dart';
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
