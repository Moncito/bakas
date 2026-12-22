import 'dart:convert';
import 'dart:ui';

import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/home_widget/domain/home_widget_days.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Sunday: the first square of its column.
final _today = LocalDate.parse('2026-12-06');

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  Map<String, dynamic> widget({
    List<LocalDate> checkIns = const [],
    List<LocalDate> frozen = const [],
    int habits = 3,
    int doneToday = 0,
  }) =>
      jsonDecode(
            homeWidgetJson(
              l10n: l10n,
              today: _today,
              checkIns: checkIns,
              frozen: frozen,
              habits: habits,
              doneToday: doneToday,
            ),
          )
          as Map<String, dynamic>;

  Map<String, dynamic> day(Map<String, dynamic> widget, int ahead) =>
      (widget['days'] as List)[ahead] as Map<String, dynamic>;

  test('today: squares up to today, the streak and what is done', () {
    final shown = widget(
      checkIns: [_today, _today, _today.addDays(-1), _today.addDays(-3)],
      frozen: [_today.addDays(-2)],
      doneToday: 2,
    );
    final today = day(shown, 0);

    expect(shown['message'], isNull);
    expect(today['date'], '2026-12-06');
    expect(today['grid'], hasLength((homeWidgetWeeks - 1) * 7 + 1));
    expect(today['grid'], endsWith('01f12'));
    expect(today['streak'], '4');
    expect(today['streakLabel'], 'day streak');
    expect(today['done'], '2 of 3 done today');
  });

  test('the coming days are worked out as if nothing more is left', () {
    final shown = widget(checkIns: [_today], doneToday: 1);

    // Tomorrow: a new empty square, the streak still alive.
    expect(day(shown, 1)['date'], '2026-12-07');
    expect(day(shown, 1)['grid'], endsWith('10'));
    expect(day(shown, 1)['streak'], '1');
    expect(day(shown, 1)['done'], '0 of 3 done today');
    // The day after, it's over.
    expect(day(shown, 2)['streak'], '0');
    // Next Sunday starts a new column, and the oldest one leaves.
    expect(day(shown, 6)['grid'], hasLength(homeWidgetWeeks * 7));
    expect(day(shown, 7)['grid'], hasLength((homeWidgetWeeks - 1) * 7 + 1));
    expect(shown['days'], hasLength(homeWidgetDays));
  });

  test('before the first check-in, it invites one', () {
    expect(widget()['message'], 'Leave your first bakas');
    expect(day(widget(habits: 0), 0)['done'], isNull);
  });

  test('signed out, nothing of anyone is left on it', () {
    expect(jsonDecode(signedOutHomeWidgetJson(l10n)), {
      'message': 'Leave your first bakas',
      'days': <Object>[],
    });
  });

  test('it moves on at each coming midnight', () {
    final midnights = homeWidgetMidnights(_today);
    expect(midnights.first, DateTime(2026, 12, 7));
    expect(midnights, hasLength(homeWidgetDays - 1));
  });
}
