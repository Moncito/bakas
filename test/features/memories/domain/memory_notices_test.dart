import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/memories/domain/memory_notices.dart';
import 'package:flutter_test/flutter_test.dart';

const PastDay _plain = (keepsake: false, rough: false);
const PastDay _keepsake = (keepsake: true, rough: false);
const PastDay _rough = (keepsake: true, rough: true);

void main() {
  /// "shown on → memory (years)" from noon, 6 Dec 2026 unless [now].
  List<String> plan(
    Map<String, PastDay> past, {
    DateTime? now,
    String? lastMonth,
  }) => [
    for (final (:at, :day, :years) in memoryNotices(
      now: now ?? DateTime(2026, 12, 6, 12),
      past: past,
      lastMonthNotice: lastMonth == null ? null : LocalDate.parse(lastMonth),
    ))
      '${LocalDate.fromDateTime(at).iso} → ${day.iso} ($years)',
  ];

  test('nothing to look back on: none', () => expect(plan({}), isEmpty));

  test('any day of a past year, at 9 AM', () {
    final notices = memoryNotices(
      now: DateTime(2026, 12, 6, 12),
      past: {'2025-12-10': _plain},
    );
    expect(notices.single.at, DateTime(2026, 12, 10, 9));
    expect(notices.single.years, 1);
  });

  test('today only before 9 AM', () {
    const past = {'2025-12-06': _plain};
    expect(plan(past), isEmpty);
    expect(plan(past, now: DateTime(2026, 12, 6, 8, 59)), hasLength(1));
    expect(plan(past, now: DateTime(2026, 12, 6, 9)), isEmpty);
  });

  test('30 days ahead, into the next year', () {
    expect(plan({'2025-01-04': _plain, '2025-01-05': _plain}), [
      '2027-01-04 → 2025-01-04 (2)',
    ]);
  });

  test('the most recent year wins, and older ones count', () {
    expect(plan({'2025-12-10': _plain, '2020-12-10': _plain}), [
      '2026-12-10 → 2025-12-10 (1)',
    ]);
    expect(plan({'2020-12-10': _plain}), ['2026-12-10 → 2020-12-10 (6)']);
  });

  test('a Rough day is never brought up; an older one is', () {
    expect(plan({'2025-12-10': _rough}), isEmpty);
    expect(plan({'2026-11-10': _rough}), isEmpty);
    expect(plan({'2025-12-10': _rough, '2024-12-10': _plain}), [
      '2026-12-10 → 2024-12-10 (2)',
    ]);
  });

  group('a month ago', () {
    test('only with a photo or a note', () {
      expect(plan({'2026-11-10': _plain}), isEmpty);
      expect(plan({'2026-11-10': _keepsake}), ['2026-12-10 → 2026-11-10 (0)']);
    });

    test('at most once a week, but never in the way of a year', () {
      final past = {
        for (var d = 7; d <= 30; d++)
          '2026-11-${d.toString().padLeft(2, '0')}': _keepsake,
        '2025-12-09': _plain,
      };
      expect(plan(past), [
        '2026-12-07 → 2026-11-07 (0)',
        '2026-12-09 → 2025-12-09 (1)',
        '2026-12-14 → 2026-11-14 (0)',
        '2026-12-21 → 2026-11-21 (0)',
        '2026-12-28 → 2026-11-28 (0)',
      ]);
    });

    test('counts the last one that came', () {
      final past = {'2026-11-08': _keepsake, '2026-11-12': _keepsake};
      expect(plan(past, lastMonth: '2026-12-05'), [
        '2026-12-12 → 2026-11-12 (0)',
      ]);
    });
  });

  test('dates a month or year lacks are not made up', () {
    // Mar 29–31 have no Feb 29–31 in 2027.
    expect(
      plan({'2027-02-28': _keepsake}, now: DateTime(2027, 3, 20)),
      ['2027-03-28 → 2027-02-28 (0)'],
    );
    // Feb 29, 2028 isn't Feb 28, 2027.
    expect(plan({'2027-02-28': _plain}, now: DateTime(2028, 2, 20)), [
      '2028-02-28 → 2027-02-28 (1)',
    ]);
  });
}
