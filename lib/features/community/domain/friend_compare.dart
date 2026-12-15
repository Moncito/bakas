import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/domain/friend.dart';

/// What to call someone in a sentence ("Bea's grid"): the first word of
/// their display name, else `@username`. Bakas stores no gender, so the
/// screen never says "her" or "his".
String firstNameOf(PublicProfile profile) {
  final display = profile.displayName?.trim() ?? '';
  if (display.isEmpty) return '@${profile.username}';
  return display.split(RegExp(r'\s+')).first;
}

/// One day of FriendProfile's "Side by side" grid.
enum CompareDay {
  /// Neither showed up.
  none,

  /// Only the friend.
  theirs,

  /// Only the signed-in user.
  mine,

  /// Both, on the same day: a "sabay" day.
  sabay,
}

/// How [day] compares between the friend's [theirs] and the user's [mine].
CompareDay compareDay(
  LocalDate day, {
  required Set<LocalDate> theirs,
  required Set<LocalDate> mine,
}) => switch ((theirs.contains(day), mine.contains(day))) {
  (true, true) => CompareDay.sabay,
  (true, false) => CompareDay.theirs,
  (false, true) => CompareDay.mine,
  (false, false) => CompareDay.none,
};

/// The days both showed up, up to and including [today].
int sabayDays({
  required Set<LocalDate> theirs,
  required Set<LocalDate> mine,
  required LocalDate today,
}) => theirs.where((d) => !d.isAfter(today) && mine.contains(d)).length;
