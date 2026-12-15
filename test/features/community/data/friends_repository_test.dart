import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/demo_friends_repository.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('usernameQuery keeps only what a username may hold', () {
    expect(usernameQuery(' @Bea_Santos '), 'bea_santos');
    expect(usernameQuery('bea santos!'), 'beasantos');
    expect(usernameQuery('@ '), '');
  });

  test('profileFromRemote reads a users row', () {
    final profile = profileFromRemote({
      'id': 'u2',
      'username': 'beasantos',
      'display_name': 'Bea Santos',
      'square_light': 'green',
      'grid_public': false,
    });

    expect(
      profile,
      const PublicProfile(
        userId: 'u2',
        username: 'beasantos',
        displayName: 'Bea Santos',
        squareLight: SquareLight.green,
        gridPublic: false,
      ),
    );
  });

  test('sharedGridFromRemote keeps only active habits and their days', () {
    final grid = sharedGridFromRemote(
      [
        {
          'id': 'gym',
          'name': 'Gym',
          'color': '#1E8A3E',
          'frequency': 'custom',
          'custom_days': [1, 3, 5],
        },
      ],
      [
        {'habit_id': 'gym', 'checked_date': '2026-12-04', 'frozen': false},
        {'habit_id': 'gym', 'checked_date': '2026-12-05', 'frozen': true},
        // A habit that was archived or deleted.
        {'habit_id': 'old', 'checked_date': '2026-12-05', 'frozen': false},
      ],
    );

    final habit = grid.habits.single;
    expect(habit.frequency, HabitFrequency.custom);
    expect(habit.customDays, [1, 3, 5]);
    expect(grid.checkIns, hasLength(2));
    expect(grid.frozenDays, {LocalDate.parse('2026-12-05')});
  });

  group('DemoFriendsRepository', () {
    late DemoFriendsRepository demo;
    final today = LocalDate.parse('2026-12-15');
    final from = today.addDays(-180);

    setUp(
      () => demo = DemoFriendsRepository(clock: () => DateTime(2026, 12, 15)),
    );

    test('finds people by username prefix', () async {
      final found = await demo.search('@b', viewerId: 'me');
      expect(found.map((p) => p.username), ['beasantos']);
      expect(await demo.search('', viewerId: 'me'), isEmpty);
    });

    test("a followed friend's grid ends on their streaks", () async {
      final bea = (await demo.view('beasantos', viewerId: 'me', from: from))!;

      expect(bea.access, GridAccess.visible);
      final gym = bea.grid.habits.firstWhere((h) => h.name == 'Gym');
      expect(bea.grid.habitStreak(gym, today), 61);
    });

    test('following shows the grid; unfollowing hides it again', () async {
      final before = (await demo.view(
        'jun_delacruz',
        viewerId: 'me',
        from: from,
      ))!;
      expect(before.access, GridAccess.notFollowing);
      expect(before.grid.habits, isEmpty);

      await demo.follow(before.profile.userId, viewerId: 'me');
      final after = (await demo.view(
        'jun_delacruz',
        viewerId: 'me',
        from: from,
      ))!;
      expect(after.access, GridAccess.visible);

      await demo.unfollow(before.profile.userId, viewerId: 'me');
      final again = (await demo.view(
        'jun_delacruz',
        viewerId: 'me',
        from: from,
      ))!;
      expect(again.access, GridAccess.notFollowing);
    });

    test('a private grid stays hidden from followers', () async {
      final lia = (await demo.view('liacruz', viewerId: 'me', from: from))!;
      await demo.follow(lia.profile.userId, viewerId: 'me');

      final followed = (await demo.view(
        'liacruz',
        viewerId: 'me',
        from: from,
      ))!;
      expect(followed.access, GridAccess.private);
      expect(followed.grid.checkIns, isEmpty);
    });

    test('nobody has an unknown username', () async {
      expect(await demo.view('nobody', viewerId: 'me', from: from), isNull);
    });
  });
}
