import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/demo/demo_mode.dart';
import 'package:bakas/core/supabase/supabase_providers.dart';
import 'package:bakas/core/sync/sync_engine.dart' show squareLightFromRemote;
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/demo_friends_repository.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/moderation.dart';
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
  /// [viewerId] and the people they blocked left out, at most
  /// [searchLimit], by username.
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

  /// The latest [feedLimit] posts [viewerId] may see from other people,
  /// newest first.
  Future<FeedPage> feed({required String viewerId});

  /// The viewer grooves the post [postId]. Grooving twice is fine.
  Future<void> groove(String postId);

  /// [viewerId] takes back their groove on the post [postId].
  Future<void> ungroove(String postId, {required String viewerId});

  /// The viewer hides the post [postId] from their own feed. Hiding twice
  /// is fine.
  Future<void> hidePost(String postId);

  /// The viewer reports the post [postId] for [reason], anonymously, and
  /// hides it from their feed. Reporting twice is fine.
  Future<void> reportPost(String postId, ReportReason reason);

  /// [viewerId] blocks [userId]: follows end both ways, neither sees the
  /// other, and [userId] can't find them. Blocking twice is fine.
  Future<void> block(String userId, {required String viewerId});

  /// [viewerId] unblocks [userId] (follows don't come back).
  Future<void> unblock(String userId, {required String viewerId});

  /// The people [viewerId] blocked, the latest block first.
  Future<List<PublicProfile>> blocked({required String viewerId});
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
    // The blocker can still read the profiles they blocked (Blocked
    // people); search leaves them out.
    final blocks = await _client
        .from('blocks')
        .select('blocked_id')
        .eq('blocker_id', viewerId);
    final rows = await _client
        .from('users')
        .select(_profileColumns)
        // `_` is a LIKE wildcard: match it literally.
        .like('username', '${prefix.replaceAll('_', r'\_')}%')
        .not('id', 'in', [viewerId, for (final b in blocks) b['blocked_id']])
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
    final block = await _client
        .from('blocks')
        .select('blocked_id')
        .eq('blocker_id', viewerId)
        .eq('blocked_id', profile.userId)
        .maybeSingle();
    if (block != null) {
      return FriendView(profile: profile, following: false, blocked: true);
    }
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

  @override
  Future<FeedPage> feed({required String viewerId}) async {
    // RLS returns only posts the viewer may see (migration
    // `…_create_posts_and_grooves`); their own are left out here.
    final posts = await _client
        .from('posts')
        .select('id, user_id, habit_id, checked_date, photo_path, created_at')
        .neq('user_id', viewerId)
        .order('created_at', ascending: false)
        .limit(feedLimit);
    if (posts.isEmpty) {
      final follows = await _client
          .from('follows')
          .select('followee_id')
          .eq('follower_id', viewerId)
          .limit(1);
      return FeedPage(followsAnyone: follows.isNotEmpty);
    }
    final userIds = {for (final p in posts) p['user_id'] as String}.toList();
    final habitIds = {for (final p in posts) p['habit_id'] as String}.toList();
    final postIds = [for (final p in posts) p['id'] as String];
    final paths = {for (final p in posts) p['photo_path'] as String}.toList();
    final oldest = posts
        .map((p) => LocalDate.parse(p['checked_date'] as String))
        .reduce((a, b) => a.isBefore(b) ? a : b);

    final users = await _client
        .from('users')
        .select(_profileColumns)
        .inFilter('id', userIds);
    final habits = await _client
        .from('habits')
        .select('id, name, color, frequency, custom_days')
        .inFilter('id', habitIds);
    final checkIns = await _all(
      () => _client
          .from('check_ins')
          .select('habit_id, checked_date, frozen')
          .inFilter('habit_id', habitIds)
          .isFilter('deleted_at', null)
          .gte('checked_date', oldest.addDays(-feedHistoryDays).iso)
          .order('habit_id')
          .order('checked_date'),
    );
    final grooves = await _all(
      () => _client
          .from('grooves')
          .select('post_id, user_id')
          .inFilter('post_id', postIds)
          .order('post_id')
          .order('user_id'),
    );
    final signed = await _client.storage
        .from(sharedPhotosBucket)
        .createSignedUrlsResult(paths, photoUrlSeconds);
    return feedFromRemote(
      posts: posts,
      users: users,
      habits: habits,
      checkIns: checkIns,
      grooves: grooves,
      photoUrls: {
        for (final s in signed)
          if (s case SignedUrlSuccess(:final path, :final signedUrl))
            path: signedUrl,
      },
      viewerId: viewerId,
    );
  }

  /// Every row of [query], a page at a time (the server caps how many
  /// rows one request returns). [query] must be ordered.
  Future<List<Map<String, dynamic>>> _all(
    PostgrestTransformBuilder<PostgrestList> Function() query,
  ) async {
    const page = 1000;
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final batch = await query().range(rows.length, rows.length + page - 1);
      rows.addAll(batch);
      if (batch.length < page) return rows;
    }
  }

  @override
  Future<void> groove(String postId) async {
    try {
      await _client.from('grooves').insert({'post_id': postId});
    } on PostgrestException catch (e) {
      // Already grooved.
      if (e.code != '23505') rethrow;
    }
  }

  @override
  Future<void> ungroove(String postId, {required String viewerId}) => _client
      .from('grooves')
      .delete()
      .eq('post_id', postId)
      .eq('user_id', viewerId);

  /// Inserts [row] into [table] without asking for it back; a duplicate
  /// (23505) is what was wanted anyway.
  Future<void> _insertOnce(String table, Map<String, Object> row) async {
    try {
      await _client.from(table).insert(row);
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
    }
  }

  @override
  Future<void> hidePost(String postId) =>
      _insertOnce('post_hides', {'post_id': postId});

  @override
  Future<void> reportPost(String postId, ReportReason reason) async {
    // Insert only: reporters can't read reports back (no `returning`).
    await _insertOnce('reports', {'post_id': postId, 'reason': reason.name});
    await hidePost(postId);
  }

  @override
  Future<void> block(String userId, {required String viewerId}) =>
      // The server ends follows both ways (trigger `unfollow_on_block`).
      _insertOnce('blocks', {'blocked_id': userId});

  @override
  Future<void> unblock(String userId, {required String viewerId}) => _client
      .from('blocks')
      .delete()
      .eq('blocker_id', viewerId)
      .eq('blocked_id', userId);

  @override
  Future<List<PublicProfile>> blocked({required String viewerId}) async {
    final blocks = await _client
        .from('blocks')
        .select('blocked_id, created_at')
        .eq('blocker_id', viewerId)
        .order('created_at', ascending: false);
    if (blocks.isEmpty) return const [];
    final users = await _client.from('users').select(_profileColumns).inFilter(
      'id',
      [for (final b in blocks) b['blocked_id'] as String],
    );
    return blockedFromRemote(blocks: blocks, users: users);
  }
}

/// `blocks` and `users` rows as the people blocked, in the order of
/// [blocks] (latest first); blocks of people not in [users] are left out.
List<PublicProfile> blockedFromRemote({
  required List<Map<String, dynamic>> blocks,
  required List<Map<String, dynamic>> users,
}) {
  final profiles = {
    for (final u in users) u['id'] as String: profileFromRemote(u),
  };
  return [for (final b in blocks) ?profiles[b['blocked_id']]];
}

/// The private Storage bucket of shared check-in photos.
const String sharedPhotosBucket = 'shared-photos';

/// How long a feed photo's signed URL works: an hour.
const int photoUrlSeconds = 3600;

/// How many days of check-ins before the oldest post the feed loads, for
/// "DAY n" (longer streaks show as at most this).
const int feedHistoryDays = 400;

/// Feed rows as a [FeedPage], newest post first. Posts whose author or
/// habit isn't in [users] / [habits] are left out; [photoUrls] holds signed
/// URLs by photo path.
FeedPage feedFromRemote({
  required List<Map<String, dynamic>> posts,
  required List<Map<String, dynamic>> users,
  required List<Map<String, dynamic>> habits,
  required List<Map<String, dynamic>> checkIns,
  required List<Map<String, dynamic>> grooves,
  required Map<String, String> photoUrls,
  required String viewerId,
}) {
  final profiles = {
    for (final u in users) u['id'] as String: profileFromRemote(u),
  };
  final grid = sharedGridFromRemote(habits, checkIns);
  final habitsById = {for (final h in grid.habits) h.id: h};
  final counts = <String, int>{};
  final mine = <String>{};
  for (final g in grooves) {
    final post = g['post_id'] as String;
    counts[post] = (counts[post] ?? 0) + 1;
    if (g['user_id'] == viewerId) mine.add(post);
  }
  final feed = <FeedPost>[];
  for (final p in posts) {
    final author = profiles[p['user_id']];
    final habit = habitsById[p['habit_id']];
    if (author == null || habit == null) continue;
    final id = p['id'] as String;
    final date = LocalDate.parse(p['checked_date'] as String);
    final path = p['photo_path'] as String;
    feed.add(
      FeedPost(
        id: id,
        author: author,
        habit: habit,
        date: date,
        createdAt: DateTime.parse(p['created_at'] as String).toUtc(),
        photoPath: path,
        photoUrl: photoUrls[path],
        streakDay: grid.habitStreak(habit, date),
        strip: feedStrip(grid, habit, date),
        grooveCount: counts[id] ?? 0,
        grooved: mine.contains(id),
      ),
    );
  }
  feed.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return FeedPage(posts: feed, followsAnyone: true);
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
