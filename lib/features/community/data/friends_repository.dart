import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/demo/demo_mode.dart';
import 'package:bakas/core/supabase/supabase_providers.dart';
import 'package:bakas/core/sync/sync_engine.dart' show squareLightFromRemote;
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/demo_friends_repository.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Most people a username search returns.
const int searchLimit = 20;

/// Turns what was typed into a username prefix: no `@`, lowercase, only the
/// characters usernames may hold. Empty when nothing searchable is left.
String usernameQuery(String typed) =>
    typed.trim().toLowerCase().replaceAll(RegExp('[^a-z0-9_]'), '');

/// Other people: finding them, following them and seeing their grids
/// (PROJECT_PLAN §5.1: one-way follows; followers see a shared grid).
///
/// Online only, unlike the user's own data: errors from a lost connection
/// surface as they are (`isOfflineError` tells them apart) so screens can
/// show their offline state.
abstract interface class FriendsRepository {
  /// People whose username starts with [query] (see [usernameQuery]),
  /// [viewerId] left out, at most [searchLimit], by username.
  Future<List<PublicProfile>> search(String query, {required String viewerId});

  /// What [viewerId] may see of `@username`, or null if nobody has it. The
  /// grid holds check-ins from [from] on.
  Future<FriendView?> view(
    String username, {
    required String viewerId,
    required LocalDate from,
  });

  /// [viewerId] follows [userId]. Following twice is fine.
  Future<void> follow(String userId, {required String viewerId});

  /// [viewerId] stops following [userId].
  Future<void> unfollow(String userId, {required String viewerId});
}

/// [FriendsRepository] over Supabase. RLS decides what comes back: a grid
/// only reaches followers while it's shared (migration `…_create_follows`).
class SupabaseFriendsRepository implements FriendsRepository {
  SupabaseFriendsRepository(this._client);

  final SupabaseClient _client;

  static const String _profileColumns =
      'id, username, display_name, square_light, grid_public';

  @override
  Future<List<PublicProfile>> search(
    String query, {
    required String viewerId,
  }) async {
    final prefix = usernameQuery(query);
    if (prefix.isEmpty) return const [];
    final rows = await _client
        .from('users')
        .select(_profileColumns)
        // `_` is a LIKE wildcard: match it literally.
        .like('username', '${prefix.replaceAll('_', r'\_')}%')
        .neq('id', viewerId)
        .order('username')
        .limit(searchLimit);
    return [for (final row in rows) profileFromRemote(row)];
  }

  @override
  Future<FriendView?> view(
    String username, {
    required String viewerId,
    required LocalDate from,
  }) async {
    final row = await _client
        .from('users')
        .select(_profileColumns)
        .eq('username', usernameQuery(username))
        .maybeSingle();
    if (row == null) return null;
    final profile = profileFromRemote(row);
    final follow = await _client
        .from('follows')
        .select('followee_id')
        .eq('follower_id', viewerId)
        .eq('followee_id', profile.userId)
        .maybeSingle();
    final following = follow != null;
    if (!following || !profile.gridPublic) {
      return FriendView(profile: profile, following: following);
    }
    final habits = await _client
        .from('habits')
        .select('id, name, color, frequency, custom_days')
        .eq('user_id', profile.userId)
        .eq('is_active', true)
        .isFilter('deleted_at', null)
        .order('created_at');
    final checkIns = await _client
        .from('check_ins')
        .select('habit_id, checked_date, frozen')
        .eq('user_id', profile.userId)
        .isFilter('deleted_at', null)
        .gte('checked_date', from.iso);
    return FriendView(
      profile: profile,
      following: true,
      grid: sharedGridFromRemote(habits, checkIns),
    );
  }

  @override
  Future<void> follow(String userId, {required String viewerId}) async {
    try {
      await _client.from('follows').insert({'followee_id': userId});
    } on PostgrestException catch (e) {
      // Already following.
      if (e.code != '23505') rethrow;
    }
  }

  @override
  Future<void> unfollow(String userId, {required String viewerId}) => _client
      .from('follows')
      .delete()
      .eq('follower_id', viewerId)
      .eq('followee_id', userId);
}

/// A `users` row as a [PublicProfile].
PublicProfile profileFromRemote(Map<String, dynamic> row) => PublicProfile(
  userId: row['id'] as String,
  username: row['username'] as String,
  displayName: row['display_name'] as String?,
  squareLight: squareLightFromRemote(row['square_light']),
  gridPublic: row['grid_public'] as bool? ?? true,
);

/// Shared `habits` and `check_ins` rows as a [SharedGrid]; check-ins of
/// habits not in [habits] (archived or deleted) are left out.
SharedGrid sharedGridFromRemote(
  List<Map<String, dynamic>> habits,
  List<Map<String, dynamic>> checkIns,
) {
  final shared = [
    for (final h in habits)
      SharedHabit(
        id: h['id'] as String,
        name: h['name'] as String,
        color: h['color'] as String,
        frequency:
            HabitFrequency.values.asNameMap()[h['frequency']] ??
            HabitFrequency.daily,
        customDays: (h['custom_days'] as List<dynamic>?)
            ?.map((d) => d as int)
            .toList(),
      ),
  ];
  final ids = {for (final h in shared) h.id};
  return SharedGrid(
    habits: shared,
    checkIns: [
      for (final c in checkIns)
        if (ids.contains(c['habit_id']))
          (
            habitId: c['habit_id'] as String,
            date: LocalDate.parse(c['checked_date'] as String),
            frozen: c['frozen'] as bool? ?? false,
          ),
    ],
  );
}

/// The friends repository: sample people in demo mode, else Supabase.
/// Tests override it.
final Provider<FriendsRepository> friendsRepositoryProvider =
    Provider<FriendsRepository>(
      (ref) => kDemoMode
          ? DemoFriendsRepository()
          : SupabaseFriendsRepository(ref.watch(supabaseClientProvider)),
    );
