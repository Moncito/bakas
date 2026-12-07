/// A calendar day with no time or timezone, stored as `yyyy-MM-dd`.
///
/// Check-ins belong to the day the user lived, not to a UTC instant, so a
/// check-in at 11 PM in Manila stays on that day wherever it is synced.
extension type const LocalDate._(String iso) {
  /// The day [dateTime] falls on, in its own (usually local) timezone.
  factory LocalDate.fromDateTime(DateTime dateTime) => LocalDate._(
    '${dateTime.year.toString().padLeft(4, '0')}-'
    '${dateTime.month.toString().padLeft(2, '0')}-'
    '${dateTime.day.toString().padLeft(2, '0')}',
  );

  /// Parses `yyyy-MM-dd`. Throws [FormatException] for anything else.
  factory LocalDate.parse(String iso) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
    if (match == null) throw FormatException('Expected yyyy-MM-dd', iso);
    final date = DateTime(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
    final result = LocalDate.fromDateTime(date);
    if (result.iso != iso) throw FormatException('Not a real date', iso);
    return result;
  }

  /// Today on this device.
  factory LocalDate.today() => LocalDate.fromDateTime(DateTime.now());

  /// The calendar day from its parts. Out-of-range parts roll over like
  /// [DateTime] (month 13 → January next year).
  factory LocalDate.ymd(int year, int month, int day) =>
      LocalDate._fromUtc(DateTime.utc(year, month, day));

  // Arithmetic runs on UTC midnights: no time zone or daylight-saving shift
  // can make a "day" 23 or 25 hours long.
  factory LocalDate._fromUtc(DateTime utc) => LocalDate.fromDateTime(utc);

  DateTime get _utc => DateTime.utc(year, month, day);

  int get year => int.parse(iso.substring(0, 4));

  int get month => int.parse(iso.substring(5, 7));

  int get day => int.parse(iso.substring(8, 10));

  /// 0 = Sunday … 6 = Saturday, matching `habits.custom_days` and the
  /// prototype's S M T W T F S weeks.
  int get weekday => _utc.weekday % 7;

  /// The day [days] after this one (negative goes back).
  LocalDate addDays(int days) =>
      LocalDate._fromUtc(DateTime.utc(year, month, day + days));

  /// Whole days from this day to [other] (negative if [other] is earlier).
  int daysUntil(LocalDate other) => other._utc.difference(_utc).inDays;

  /// The Sunday that starts this day's week.
  LocalDate get startOfWeek => addDays(-weekday);

  bool isBefore(LocalDate other) => iso.compareTo(other.iso) < 0;

  bool isAfter(LocalDate other) => iso.compareTo(other.iso) > 0;

  /// A [DateTime] at local midnight, for formatting with `intl`.
  DateTime toDateTime() => DateTime(year, month, day);
}

/// How a day relates to today — the UI turns it into "Today", "Yesterday"
/// or a formatted date from the ARB strings (port of Groove `friendlyDate`).
enum RelativeDay { today, yesterday, other }

/// Where [date] sits relative to [today].
RelativeDay relativeDay(LocalDate date, {required LocalDate today}) =>
    switch (date.daysUntil(today)) {
      0 => RelativeDay.today,
      1 => RelativeDay.yesterday,
      _ => RelativeDay.other,
    };
