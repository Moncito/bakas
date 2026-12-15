import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = LocalDate.parse('2026-12-06'); // A Sunday.

SharedCheckIn _c(String habit, String day, {bool frozen = false}) =>
    (habitId: habit, date: LocalDate.parse(day), frozen: frozen);

void main() {
  group('PublicProfile.name', () {
    test('the display name, else the @username', () {
      const named = PublicProfile(
        userId: 'u',
        username: 'beasantos',
        displayName: 'Bea Santos',
      );
      const unnamed = PublicProfile(
        userId: 'u',
        username: 'beasantos',
        displayName: '  ',
      );
      expect(named.name, 'Bea Santos');
      expect(unnamed.name, '@beasantos');
    });
  });

  group('FriendView.access', () {
    const shared = PublicProfile(userId: 'u', username: 'bea');
    const private = PublicProfile(
      userId: 'u',
      username: 'bea',
      gridPublic: false,
    );

    test('visible only to followers, while the grid is shared', () {
      expect(
        const FriendView(profile: shared, following: true).access,
        GridAccess.visible,
      );
      expect(
        const FriendView(profile: shared, following: false).access,
        GridAccess.notFollowing,
      );
      expect(
        const FriendView(profile: private, following: true).access,
        GridAccess.private,
      );
      expect(
        const FriendView(profile: private, following: false).access,
        GridAccess.notFollowing,
      );
    });
  });

  group('SharedGrid', () {
    const gym = SharedHabit(id: 'gym', name: 'Gym', color: '#1E8A3E');
    // Mon, Wed, Fri.
    const swim = SharedHabit(
      id: 'swim',
      name: 'Swim',
      color: '#2AA8E8',
      frequency: HabitFrequency.custom,
      customDays: [1, 3, 5],
    );

    test('streaks: any habit, freezes keep it going', () {
      final grid = SharedGrid(
        habits: const [gym],
        checkIns: [
          _c('gym', '2026-12-03'),
          _c('gym', '2026-12-04', frozen: true),
          _c('gym', '2026-12-05'),
          _c('gym', '2026-12-06'),
        ],
      );

      expect(grid.currentStreakOn(_today), 4);
      expect(grid.litDays, hasLength(3));
      expect(grid.frozenDays, {LocalDate.parse('2026-12-04')});
    });

    test("a habit's streak follows its own schedule", () {
      final grid = SharedGrid(
        habits: const [gym, swim],
        checkIns: [
          _c('swim', '2026-11-30'), // Mon
          _c('swim', '2026-12-02'), // Wed
          _c('swim', '2026-12-04'), // Fri
          _c('gym', '2026-12-06'),
        ],
      );

      expect(grid.habitStreak(swim, _today), 3);
      expect(grid.habitStreak(gym, _today), 1);
    });
  });
}
