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
}
