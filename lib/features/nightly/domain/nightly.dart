import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/utils/local_date.dart';

/// The day "How was today?" is about at [now]: today, or — after midnight,
/// before the night hours end — the day just lived.
LocalDate nightlyDayFor(DateTime now) {
  final today = LocalDate.fromDateTime(now);
  return now.hour < nightEndHour ? today.addDays(-1) : today;
}

/// Settings key remembering the last day the prompt was shown to a user
/// (ends in `.<userId>`, so deleting the account erases it).
String nightlyAskedKey(String userId) => 'night.asked.$userId';
