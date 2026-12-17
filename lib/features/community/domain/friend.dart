import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:flutter/foundation.dart';

/// Someone else's public profile: what every signed-in user can see, so
/// people can be found by username (PROJECT_PLAN §5.1).
@immutable
class PublicProfile {
  const PublicProfile({
    required this.userId,
    required this.username,
    this.displayName,
    this.squareLight = SquareLight.amber,
    this.gridPublic = true,
  });

  final String userId;

  /// Without the `@`.
  final String username;
  final String? displayName;
  final SquareLight squareLight;

  /// Whether followers see their grid (Settings › "Friends can see my
  /// grid").
  final bool gridPublic;

  /// The name to show: the display name, else `@username`.
  String get name {
    final display = displayName?.trim();
    return display == null || display.isEmpty ? '@$username' : display;
  }

  @override
  bool operator ==(Object other) =>
      other is PublicProfile &&
      other.userId == userId &&
      other.username == username &&
      other.displayName == displayName &&
      other.squareLight == squareLight &&
      other.gridPublic == gridPublic;

  @override
  int get hashCode =>
      Object.hash(userId, username, displayName, squareLight, gridPublic);
}

/// A habit a friend shares: what's on the server, nothing private.
@immutable
class SharedHabit {
  const SharedHabit({
    required this.id,
    required this.name,
    required this.color,
    this.frequency = HabitFrequency.daily,
    this.customDays,
  });

  final String id;
  final String name;

  /// `#RRGGBB`.
  final String color;
  final HabitFrequency frequency;

  /// Weekdays (0 = Sunday) for a custom schedule; null for daily.
  final List<int>? customDays;

  /// When it's due, for its streak.
  IsDue get isDue =>
      dueOn(frequency == HabitFrequency.custom ? customDays : null);
}

/// That a friend's habit was done (or frozen) on a day.
typedef SharedCheckIn = ({String habitId, LocalDate date, bool frozen});

/// A friend's grid as their followers see it: their active habits and
/// check-in days. Empty when it isn't shared with the viewer.
@immutable
class SharedGrid {
  const SharedGrid({this.habits = const [], this.checkIns = const []});

  final List<SharedHabit> habits;
  final List<SharedCheckIn> checkIns;

  /// Days with a real check-in (not a freeze), one entry per check-in.
  List<LocalDate> get litDays => [
    for (final c in checkIns)
      if (!c.frozen) c.date,
  ];

  /// Days kept by a freeze.
  Set<LocalDate> get frozenDays => {
    for (final c in checkIns)
      if (c.frozen) c.date,
  };

  /// Current streak, any habit (freezes keep it going).
  int currentStreakOn(LocalDate today) =>
      currentStreak([...litDays, ...frozenDays], today: today);

  /// [habit]'s current streak, on its own schedule.
  int habitStreak(SharedHabit habit, LocalDate today) => currentStreak(
    [
      for (final c in checkIns)
        if (c.habitId == habit.id) c.date,
    ],
    today: today,
    isDue: habit.isDue,
  );
}

/// What the viewer may see of someone's profile.
enum GridAccess {
  /// They follow them and the grid is shared.
  visible,

  /// They don't follow them (yet).
  notFollowing,

  /// They follow them, but the grid is private.
  private,

  /// The viewer blocked them (Settings › Blocked people undoes it).
  blocked,
}

/// Everything FriendProfile shows about someone.
@immutable
class FriendView {
  const FriendView({
    required this.profile,
    required this.following,
    this.grid = const SharedGrid(),
    this.blocked = false,
  });

  final PublicProfile profile;

  /// Whether the viewer follows them.
  final bool following;

  /// Their grid, empty unless [access] is [GridAccess.visible].
  final SharedGrid grid;

  /// Whether the viewer blocked them.
  final bool blocked;

  GridAccess get access => blocked
      ? GridAccess.blocked
      : !following
      ? GridAccess.notFollowing
      : profile.gridPublic
      ? GridAccess.visible
      : GridAccess.private;
}
