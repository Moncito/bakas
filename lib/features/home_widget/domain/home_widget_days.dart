import 'dart:convert';

import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:bakas/l10n/l10n.dart';

/// Columns sent to the home-screen widget; it draws as many of the last
/// ones as fit.
const int homeWidgetWeeks = 26;

/// Days worked out ahead, so the widget moves to the new day at midnight
/// while Bakas stays closed.
const int homeWidgetDays = 31;

/// What the home-screen widget shows, as JSON for the native widgets
/// (`ios/BakasWidget`, `BakasWidgetProvider.kt`); they only draw it.
///
/// `days` holds one entry per day from [today] on, as if nothing more is
/// checked in: `date`, `grid` (one character per square, week by week from
/// Sunday, ending with that day: a level `0`–`4`, or `f` for a streak
/// freeze), `streak`, `streakLabel` and `done`. `message`, when there is
/// one, goes in place of the numbers.
///
/// Anyone who sees the screen sees the widget, so it never gets habit names,
/// notes, photos or moods.
String homeWidgetJson({
  required AppLocalizations l10n,
  required LocalDate today,
  List<LocalDate> checkIns = const [],
  List<LocalDate> frozen = const [],
  int habits = 0,
  int doneToday = 0,
}) {
  final counts = countByDay(checkIns);
  final frozenSet = frozen.toSet();
  final kept = {...counts.keys, ...frozenSet};
  return jsonEncode({
    if (checkIns.isEmpty) 'message': l10n.homeFirstCheckInCta,
    'days': [
      for (var ahead = 0; ahead < homeWidgetDays; ahead++)
        {
          'date': today.addDays(ahead).iso,
          'grid': _squares(today.addDays(ahead), counts, frozenSet),
          'streak': '${currentStreak(kept, today: today.addDays(ahead))}',
          'streakLabel': l10n.homeStatStreak,
          if (habits > 0)
            'done': l10n.homeWidgetDone(ahead == 0 ? doneToday : 0, habits),
        },
    ],
  });
}

/// The widget for nobody: signed out.
String signedOutHomeWidgetJson(AppLocalizations l10n) =>
    jsonEncode({'message': l10n.homeFirstCheckInCta, 'days': <Object>[]});

String _squares(
  LocalDate day,
  Map<LocalDate, int> counts,
  Set<LocalDate> frozen,
) => [
  for (final week in buildGrid(
    today: day,
    counts: counts,
    frozen: frozen,
    weeks: homeWidgetWeeks,
  ))
    for (final square in week.days)
      if (!square.isFuture)
        square.frozen && square.count == 0 ? 'f' : '${square.level}',
].join();

/// When the widget moves on by itself: each coming midnight it has a day for.
List<DateTime> homeWidgetMidnights(LocalDate today) => [
  for (var ahead = 1; ahead < homeWidgetDays; ahead++)
    today.addDays(ahead).toDateTime(),
];
