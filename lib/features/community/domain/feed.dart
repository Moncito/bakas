import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:flutter/foundation.dart';

/// Most posts the feed loads at once.
const int feedLimit = 30;

/// Days in a post's little strip: the habit's last two weeks, ending on the
/// post's day (prototype Feed).
const int feedStripDays = 14;

/// A photo of the viewer's own that others can see, for Settings › Photos
/// you've shared.
@immutable
class SharedPost {
  const SharedPost({
    required this.id,
    required this.habitId,
    required this.habitName,
    required this.date,
    this.photoUrl,
  });

  final String id;
  final String habitId;
  final String habitName;

  /// The check-in's day.
  final LocalDate date;

  /// A signed URL for the photo; null when it couldn't be signed.
  final String? photoUrl;

  /// The photo's cache key, as signed URLs change.
  String get photoKey => photoCacheKey(id);
}

/// The cache key of the post [id]'s photo. By post, not by path: a day
/// shared again after it was taken back has the same path.
String photoCacheKey(String id) => 'post-$id';

/// A check-in photo a friend chose to share (PROJECT_PLAN §5.1), as the
/// Friends feed shows it.
@immutable
class FeedPost {
  const FeedPost({
    required this.id,
    required this.author,
    required this.habit,
    required this.date,
    required this.createdAt,
    required this.photoPath,
    required this.streakDay,
    required this.strip,
    this.photoUrl,
    this.grooveCount = 0,
    this.grooved = false,
  });

  final String id;
  final PublicProfile author;
  final SharedHabit habit;

  /// The check-in's day.
  final LocalDate date;

  /// When it was shared (UTC).
  final DateTime createdAt;

  /// Object name in the `shared-photos` bucket.
  final String photoPath;

  /// A signed URL for the photo; null when it couldn't be signed.
  final String? photoUrl;

  /// The habit's streak on [date] ("DAY 61").
  final int streakDay;

  /// Whether the habit was done on each of the [feedStripDays] days ending
  /// on [date], oldest first.
  final List<bool> strip;

  /// How many people grooved it.
  final int grooveCount;

  /// Whether the viewer grooved it.
  final bool grooved;

  /// This post grooved ([on] true) or ungrooved by the viewer.
  FeedPost withGroove({required bool on}) {
    if (on == grooved) return this;
    return FeedPost(
      id: id,
      author: author,
      habit: habit,
      date: date,
      createdAt: createdAt,
      photoPath: photoPath,
      photoUrl: photoUrl,
      streakDay: streakDay,
      strip: strip,
      grooveCount: on
          ? grooveCount + 1
          : grooveCount > 0
          ? grooveCount - 1
          : 0,
      grooved: on,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FeedPost &&
      other.id == id &&
      other.author == author &&
      other.habit.id == habit.id &&
      other.date == date &&
      other.createdAt == createdAt &&
      other.photoPath == photoPath &&
      other.photoUrl == photoUrl &&
      other.streakDay == streakDay &&
      listEquals(other.strip, strip) &&
      other.grooveCount == grooveCount &&
      other.grooved == grooved;

  @override
  int get hashCode => Object.hash(
    id,
    author,
    habit.id,
    date,
    createdAt,
    photoPath,
    photoUrl,
    streakDay,
    Object.hashAll(strip),
    grooveCount,
    grooved,
  );
}

/// What the Friends tab shows: the latest posts, newest first, and whether
/// the viewer follows anyone (for which empty state to show).
@immutable
class FeedPage {
  const FeedPage({this.posts = const [], this.followsAnyone = false});

  final List<FeedPost> posts;
  final bool followsAnyone;

  FeedPage copyWith({List<FeedPost>? posts}) =>
      FeedPage(posts: posts ?? this.posts, followsAnyone: followsAnyone);
}

/// Whether [habit] was done on each of the [feedStripDays] days ending on
/// [day], oldest first. Frozen days aren't lit.
List<bool> feedStrip(SharedGrid grid, SharedHabit habit, LocalDate day) {
  final done = {
    for (final c in grid.checkIns)
      if (c.habitId == habit.id && !c.frozen) c.date,
  };
  return [
    for (var i = feedStripDays - 1; i >= 0; i--) done.contains(day.addDays(-i)),
  ];
}

/// How long ago a post was shared, before it's put into words.
enum FeedAgeUnit {
  /// Under a minute.
  justNow,
  minutes,
  hours,

  /// One to six days.
  days,

  /// A week or more: shown as the date.
  date,
}

/// How long ago a post was shared: a [FeedAgeUnit] and its count (0 for
/// [FeedAgeUnit.justNow] and [FeedAgeUnit.date]).
typedef FeedAge = ({FeedAgeUnit unit, int value});

/// How long before [now] [createdAt] was: "JUST NOW", minutes, hours, days
/// up to six, then the date.

FeedAge feedAge(DateTime createdAt, DateTime now) {
  final ago = now.difference(createdAt);
  if (ago.inMinutes < 1) return (unit: FeedAgeUnit.justNow, value: 0);
  if (ago.inHours < 1) return (unit: FeedAgeUnit.minutes, value: ago.inMinutes);
  if (ago.inDays < 1) return (unit: FeedAgeUnit.hours, value: ago.inHours);
  if (ago.inDays < 7) return (unit: FeedAgeUnit.days, value: ago.inDays);
  return (unit: FeedAgeUnit.date, value: 0);
}
