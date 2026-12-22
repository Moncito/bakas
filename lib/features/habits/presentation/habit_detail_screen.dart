import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/hex_color.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/habits/data/freeze_providers.dart';
import 'package:bakas/features/habits/grid/habit_grid.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/habits/presentation/habit_providers.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_card.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/local_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Weeks shown on the habit's own grid (prototype HabitDetail: Jul → Dec).
const int habitDetailWeeks = 26;

/// How many recent check-ins are listed under "Recent bakas".
const int recentBakasCount = 5;

/// One habit: its streaks, its own grid and its latest check-ins (v1
/// prototype HabitDetail).
class HabitDetailScreen extends ConsumerWidget {
  const HabitDetailScreen({required this.habitId, super.key});

  final String habitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habit = ref.watch(habitProvider(habitId));
    final checkIns = ref.watch(habitCheckInsProvider(habitId));

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: switch ((habit, checkIns)) {
          (AsyncData(value: final h?), AsyncData(value: final c)) =>
            _DetailBody(habit: h, checkIns: c),
          (AsyncData(value: null), _) => const _TopBar(showEdit: false),
          _ => const SizedBox.expand(),
        },
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.habit, required this.checkIns});

  final HabitRow habit;
  final List<CheckInRow> checkIns;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final today = ref.watch(todayProvider);
    final color = colorFromHex(habit.color, fallback: p.accent);
    final days = [for (final c in checkIns) LocalDate.parse(c.checkedDate)];
    final frozen = ref.watch(frozenDaysProvider).value?[habit.id] ?? const [];
    final stats = streakStats(
      days,
      today: today,
      frozen: frozen,
      isDue: dueFor(habit),
    );
    final rate = thisMonthRate(
      days,
      today: today,
      customDays: habit.frequency == HabitFrequency.custom
          ? habit.customDays
          : null,
    );
    final recent = checkIns.reversed.take(recentBakasCount).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.lg),
      children: [
        _TopBar(habitId: habit.id),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.md,
            Spacing.lg,
            0,
          ),
          child: _Title(habit: habit, color: color),
        ),
        const SizedBox(height: Spacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
          child: _Stats(
            current: stats.current,
            best: stats.best,
            total: stats.total,
            rate: rate,
          ),
        ),
        const SizedBox(height: Spacing.smd),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
          child: BakasCard(
            padding: const EdgeInsets.fromLTRB(
              Spacing.xs,
              Spacing.smd,
              Spacing.xs,
              Spacing.smd,
            ),
            // Centred when it fits, as in the prototype.
            child: Center(
              child: HabitGrid(
                weeks: buildGrid(
                  today: today,
                  counts: countByDay(days),
                  frozen: frozen.toSet(),
                  weeks: habitDetailWeeks,
                ),
                habitColor: color,
                cellSize: 9,
                semanticLabel: l10n.habitGridSemantics(stats.total),
                monthLabel: (month) => DateFormat(
                  'MMM',
                  l10n.localeName,
                ).format(DateTime(2000, month)).toUpperCase(),
                onDayTap: (day) => context.goNamed(
                  AppRoute.day.name,
                  pathParameters: {RouteParams.date: day.iso},
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.mlg,
            Spacing.lg,
            Spacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.habitRecentHeading,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              BakasButton(
                label: l10n.habitSeeAll,
                variant: BakasButtonVariant.text,
                onPressed: () => context.goNamed(AppRoute.memories.name),
              ),
            ],
          ),
        ),
        if (recent.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
            child: Text(
              l10n.habitNoCheckIns,
              style: Theme.of(context).textTheme.bodySmall!.copyWith(
                color: p.inkBody,
              ),
            ),
          ),
        for (final checkIn in recent)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              0,
              Spacing.md,
              Spacing.sm,
            ),
            child: _RecentRow(checkIn: checkIn, today: today),
          ),
      ],
    );
  }
}

/// Back · Edit.
class _TopBar extends StatelessWidget {
  const _TopBar({this.habitId, this.showEdit = true});

  final String? habitId;
  final bool showEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.md,
        Spacing.sm,
        Spacing.md,
        0,
      ),
      child: Row(
        children: [
          BakasIconButton(
            icon: Icons.chevron_left_rounded,
            semanticLabel: l10n.habitBack,
            onPressed: () => context.canPop()
                ? context.pop()
                : context.goNamed(AppRoute.home.name),
          ),
          const Spacer(),
          if (showEdit && habitId != null)
            Material(
              color: p.surface,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.goNamed(
                  AppRoute.editHabit.name,
                  pathParameters: {RouteParams.habitId: habitId!},
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: ControlSizes.touch,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.md,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        l10n.habitDetailEdit,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Color square · "DAILY · SINCE JUN 2025" · serif name, last word italic.
class _Title extends StatelessWidget {
  const _Title({required this.habit, required this.color});

  final HabitRow habit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final words = habit.name.trim().split(RegExp(r'\s+'));
    final since = DateFormat(
      'MMM y',
      l10n.localeName,
    ).format(habit.createdAt.toLocal()).toUpperCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: Spacing.smd,
              height: Spacing.smd,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(Radii.sm),
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: Text(
                '${scheduleLabel(l10n, habit)} · ${l10n.habitMetaSince(since)}',
                style: Theme.of(context).textTheme.labelMedium!.mono.copyWith(
                  color: p.inkSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        EmphasizedText(
          habit.name,
          emphasis: words.last,
          style: context.bakasText.screenTitle,
        ),
      ],
    );
  }
}

/// "DAILY", or the habit's weekdays ("MON WED FRI") in the user's locale.
String scheduleLabel(AppLocalizations l10n, HabitRow habit) {
  final days = habit.customDays;
  if (habit.frequency == HabitFrequency.daily || days == null) {
    return l10n.habitMetaDaily;
  }
  final names = DateFormat(
    '',
    l10n.localeName,
  ).dateSymbols.STANDALONESHORTWEEKDAYS;
  return [for (final d in days) names[d].toUpperCase()].join(' ');
}

/// current (on ink) · best · total · this month.
class _Stats extends StatelessWidget {
  const _Stats({
    required this.current,
    required this.best,
    required this.total,
    required this.rate,
  });

  final int current;
  final int best;
  final int total;
  final double rate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final tiles = [
      ('$current', l10n.habitStatCurrent),
      ('$best', l10n.habitStatBest),
      ('$total', l10n.habitStatTotal),
      (
        NumberFormat.percentPattern(l10n.localeName).format(rate),
        l10n.habitStatThisMonth,
      ),
    ];
    // Same height for all four tiles, inside a scrolling list.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (number, label)) in tiles.indexed) ...[
            if (i > 0) const SizedBox(width: Spacing.sm),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  // The current streak stands out on ink (prototype).
                  color: i == 0 ? p.ink : p.surface,
                  borderRadius: BorderRadius.circular(Radii.lg),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: Spacing.smd,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          number,
                          style: context.bakasText.statNumber.copyWith(
                            color: i == 0 ? p.background : p.ink,
                          ),
                        ),
                      ),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall!.copyWith(
                          color: i == 0 ? p.handle : p.inkBody,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Thumbnail · date · the note in serif (or "Voice note", or the mood).
class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.checkIn, required this.today});

  final CheckInRow checkIn;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final day = LocalDate.parse(checkIn.checkedDate);
    final time = DateFormat.jm(
      l10n.localeName,
    ).format(checkIn.createdAt.toLocal());
    final date = switch (relativeDay(day, today: today)) {
      RelativeDay.today => '${l10n.recentToday} · $time',
      RelativeDay.yesterday => '${l10n.recentYesterday} · $time',
      RelativeDay.other => DateFormat(
        'EEE · MMM d',
        l10n.localeName,
      ).format(day.toDateTime()),
    }.toUpperCase();
    final mood = checkIn.mood;
    final line =
        checkIn.note ??
        (checkIn.voicePath != null
            ? l10n.checkInVoiceNote
            : mood != null
            ? moodLabel(l10n, mood)
            : l10n.recentNoNote);

    return BakasCard(
      radius: Radii.lg,
      padding: const EdgeInsets.fromLTRB(
        Spacing.sm,
        Spacing.sm,
        Spacing.smd,
        Spacing.sm,
      ),
      onTap: () => context.goNamed(
        AppRoute.day.name,
        pathParameters: {RouteParams.date: day.iso},
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 52,
            child: switch (checkIn.photoPath) {
              final path? => LocalPhoto(
                path: path,
                radius: Radii.smd,
                // 52 pt at up to 3× — decode small for the list.
                cacheWidth: 156,
              ),
              null => DecoratedBox(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(Radii.smd),
                ),
                child: Icon(
                  Icons.image_outlined,
                  size: 18,
                  color: p.inkTertiary,
                ),
              ),
            },
          ),
          const SizedBox(width: Spacing.smd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  date,
                  style: Theme.of(context).textTheme.labelSmall!.mono.copyWith(
                    color: p.inkSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.bakasText.noteInput.copyWith(
                    color: checkIn.note == null ? p.inkBody : p.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
