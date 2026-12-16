import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('feedAge', () {
    final now = DateTime.utc(2026, 12, 6, 12);

    FeedAge ago(Duration d) => feedAge(now.subtract(d), now);

    test('is "just now" under a minute', () {
      expect(ago(Duration.zero), (unit: FeedAgeUnit.justNow, value: 0));
      expect(
        ago(const Duration(seconds: 59)),
        (unit: FeedAgeUnit.justNow, value: 0),
      );
      // A clock a little behind the server's.
      expect(
        ago(const Duration(seconds: -30)),
        (unit: FeedAgeUnit.justNow, value: 0),
      );
    });

    test('counts minutes, then hours, then days up to six', () {
      expect(
        ago(const Duration(minutes: 1)),
        (unit: FeedAgeUnit.minutes, value: 1),
      );
      expect(
        ago(const Duration(minutes: 59, seconds: 59)),
        (unit: FeedAgeUnit.minutes, value: 59),
      );
      expect(
        ago(const Duration(hours: 1)),
        (unit: FeedAgeUnit.hours, value: 1),
      );
      expect(
        ago(const Duration(hours: 23, minutes: 59)),
        (unit: FeedAgeUnit.hours, value: 23),
      );
      expect(ago(const Duration(days: 1)), (unit: FeedAgeUnit.days, value: 1));
      expect(
        ago(const Duration(days: 6, hours: 23)),
        (unit: FeedAgeUnit.days, value: 6),
      );
    });

    test('is the date from a week on', () {
      expect(ago(const Duration(days: 7)), (unit: FeedAgeUnit.date, value: 0));
      expect(ago(const Duration(days: 40)), (unit: FeedAgeUnit.date, value: 0));
    });
  });

  group('feedStrip', () {
    const gym = SharedHabit(id: 'gym', name: 'Gym', color: '#1E8A3E');
    final day = LocalDate.parse('2026-12-06');

    test('is the 14 days ending on the post day, oldest first', () {
      final grid = SharedGrid(
        habits: const [gym],
        checkIns: [
          (habitId: 'gym', date: day, frozen: false),
          (habitId: 'gym', date: day.addDays(-2), frozen: false),
          (habitId: 'gym', date: day.addDays(-13), frozen: false),
          // Outside the strip.
          (habitId: 'gym', date: day.addDays(-14), frozen: false),
          (habitId: 'gym', date: day.addDays(1), frozen: false),
          // Another habit.
          (habitId: 'jp', date: day.addDays(-1), frozen: false),
          // A freeze isn't lit.
          (habitId: 'gym', date: day.addDays(-3), frozen: true),
        ],
      );

      final strip = feedStrip(grid, gym, day);

      expect(strip, hasLength(feedStripDays));
      expect(strip.first, isTrue);
      expect(strip.last, isTrue);
      expect(strip[feedStripDays - 2], isFalse);
      expect(strip[feedStripDays - 3], isTrue);
      expect(strip[feedStripDays - 4], isFalse);
      expect(strip.where((lit) => lit), hasLength(3));
    });
  });

  group('FeedPost.withGroove', () {
    final post = FeedPost(
      id: 'p1',
      author: const PublicProfile(userId: 'bea', username: 'beasantos'),
      habit: const SharedHabit(id: 'gym', name: 'Gym', color: '#1E8A3E'),
      date: LocalDate.parse('2026-12-06'),
      createdAt: DateTime.utc(2026, 12, 6, 2),
      photoPath: 'bea/gym_2026-12-06.jpg',
      streakDay: 3,
      strip: List.filled(feedStripDays, false),
      grooveCount: 4,
    );

    test('adds and takes back the viewer', () {
      final on = post.withGroove(on: true);
      expect(on.grooved, isTrue);
      expect(on.grooveCount, 5);

      final off = on.withGroove(on: false);
      expect(off, post);
    });

    test('changes nothing when already so', () {
      expect(post.withGroove(on: false), same(post));
    });

    test('never counts below zero', () {
      final odd = FeedPost(
        id: 'p2',
        author: post.author,
        habit: post.habit,
        date: post.date,
        createdAt: post.createdAt,
        photoPath: post.photoPath,
        streakDay: 0,
        strip: post.strip,
        grooved: true,
      );
      expect(odd.withGroove(on: false).grooveCount, 0);
    });
  });
}
