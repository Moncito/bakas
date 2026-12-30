import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/memories/domain/month_memory.dart';

/// What looking back needs to know about a day with something left on it:
/// whether it has a photo, a note or a voice note (`keepsake`), and whether
/// it was marked Rough (`rough`).
typedef PastDay = ({bool keepsake, bool rough});

/// A notification about a memory: shown at `at` (local), about `day`, which
/// was `years` years ago — or one month ago when that's 0.
typedef MemoryNotice = ({DateTime at, LocalDate day, int years});

/// How many days of notifications are scheduled ahead. They're refreshed
/// every time the app opens; iOS allows at most 64 pending ones, the daily
/// reminder's included.
const int memoryNoticeDaysAhead = 30;

/// When they come, local time: late enough not to wake anyone.
const int memoryNoticeHour = 9;

/// At least this many days between two "a month ago" notifications.
const int monthNoticeGap = 7;

/// The "On this day" notifications for the coming days, at most one a day
/// (decided Dec 2026, PROJECT_PLAN §5.1): the same date in the most recent
/// past year with something on it; else the same date last month, if it has
/// a keepsake and none came in the last week ([lastMonthNotice]). Days
/// marked Rough are never brought up.
///
/// [past] holds every day with something left on it, by `yyyy-MM-dd`.
List<MemoryNotice> memoryNotices({
  required DateTime now,
  required Map<String, PastDay> past,
  LocalDate? lastMonthNotice,
}) {
  if (past.isEmpty) return const [];
  final firstYear = past.keys
      .map((iso) => LocalDate.parse(iso).year)
      .reduce((a, b) => a < b ? a : b);
  final today = LocalDate.fromDateTime(now);
  final notices = <MemoryNotice>[];
  var lastMonth = lastMonthNotice;

  for (var ahead = 0; ahead < memoryNoticeDaysAhead; ahead++) {
    final on = today.addDays(ahead);
    final at = DateTime(on.year, on.month, on.day, memoryNoticeHour);
    if (!at.isAfter(now)) continue;

    // [months] ago, unless that month has no such date (Feb 29, the 31st).
    LocalDate? sameDate(int months) {
      final day = monthsBefore(on, months);
      return day.day == on.day ? day : null;
    }

    MemoryNotice? notice;
    for (var years = 1; years <= on.year - firstYear; years++) {
      final day = sameDate(years * 12);
      if (past[day?.iso] case (rough: false, keepsake: _)) {
        notice = (at: at, day: day!, years: years);
        break;
      }
    }
    if (notice == null &&
        (lastMonth == null ||
            !on.addDays(-monthNoticeGap).isBefore(lastMonth))) {
      final day = sameDate(1);
      if (past[day?.iso] case (rough: false, keepsake: true)) {
        notice = (at: at, day: day!, years: 0);
        lastMonth = on;
      }
    }
    if (notice != null) notices.add(notice);
  }
  return notices;
}
