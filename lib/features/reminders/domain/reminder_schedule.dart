/// A time of day for the reminder, kept apart from Flutter's `TimeOfDay`
/// so the schedule logic is plain Dart.
typedef ReminderTime = ({int hour, int minute});

/// The prototype's default (Settings: "Daily reminder · 6:00 AM").
const ReminderTime defaultReminderTime = (hour: 6, minute: 0);

/// How many days of reminders are scheduled ahead. They're refreshed every
/// time the app opens or a check-in changes, so a week is plenty, and iOS
/// allows at most 64 pending notifications.
const int reminderDaysAhead = 7;

/// `06:00`, as stored in settings.
String encodeReminderTime(ReminderTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

/// The time stored as `HH:mm`, or null if it isn't one.
ReminderTime? decodeReminderTime(String? value) {
  final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(value ?? '');
  if (match == null) return null;
  final hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  if (hour > 23 || minute > 59) return null;
  return (hour: hour, minute: minute);
}

/// When to remind, in local time: at [time] on each of the next
/// [reminderDaysAhead] days, starting today.
///
/// Today is left out when it's already been checked in ([doneToday]) — a
/// gentle nudge, never a nag (PROJECT_PLAN §6.4) — or when [time] has
/// passed.
List<DateTime> reminderTimes({
  required DateTime now,
  required ReminderTime time,
  required bool doneToday,
}) =>
    [
      for (var day = 0; day < reminderDaysAhead; day++)
        DateTime(now.year, now.month, now.day + day, time.hour, time.minute),
    ].where((at) {
      final today = at.day == now.day && at.month == now.month;
      return !(today && (doneToday || !at.isAfter(now)));
    }).toList();
