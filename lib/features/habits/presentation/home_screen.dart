import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/hex_color.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/habits/grid/habit_grid.dart';
import 'package:bakas/features/habits/presentation/home_providers.dart';
import 'package:bakas/features/habits/presentation/home_skeleton.dart';
import 'package:bakas/features/habits/presentation/offline_banner.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_card.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Home ("Today") from the v1 prototype: Home and, before the first
/// check-in, EmptyHome.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(homeDataProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: switch (data) {
          AsyncData(:final value) => _HomeBody(data: value),
          // The page's shapes while the first read finishes (prototype
          // Skeleton) — usually only a frame or two.
          _ => const HomeSkeleton(),
        },
      ),
    );
  }
}

class _HomeBody extends StatelessWidget {
  const _HomeBody({required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: Spacing.md),
            children: [
              _Header(data: data),
              const SizedBox(height: Spacing.mlg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                child: _GridCard(data: data),
              ),
              const OfflineBanner(),
              if (!data.isFresh) ...[
                const SizedBox(height: Spacing.smd),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.md,
                  ),
                  child: _Stats(data: data),
                ),
              ],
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
                        data.isFresh
                            ? l10n.homeHabitsHeading
                            : l10n.homeTodayHeading,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    // Where the prototype has its "View habits" link.
                    BakasButton(
                      label: l10n.homeNewHabit,
                      variant: BakasButtonVariant.text,
                      onPressed: () =>
                          context.goNamed(AppRoute.createHabit.name),
                    ),
                  ],
                ),
              ),
              for (final habit in data.habits)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.md,
                    0,
                    Spacing.md,
                    Spacing.sm,
                  ),
                  child: _HabitRow(item: habit),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.sm,
            Spacing.md,
            Spacing.smd,
          ),
          child: BakasButton(
            label: data.isFresh
                ? l10n.homeFirstCheckInCta
                : l10n.homeCheckInCta,
            icon: data.isFresh ? null : Icons.add,
            variant: BakasButtonVariant.accent,
            onPressed: () => context.goNamed(AppRoute.checkIn.name),
          ),
        ),
      ],
    );
  }
}

/// Date line, avatar and the greeting.
class _Header extends ConsumerWidget {
  const _Header({required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final now = ref.watch(clockProvider)();
    final name = displayName(data.username);

    final greeting = data.isFresh
        ? l10n.homeGreetingWelcome
        : greetingFor(l10n, now);
    final line = l10n.homeGreetingLine(greeting, name);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.sm,
        Spacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat(
                    'EEE · MMM d · h:mm a',
                    l10n.localeName,
                  ).format(now).toUpperCase(),
                  style: textTheme.labelMedium!.mono.copyWith(
                    color: p.inkSecondary,
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: l10n.homeProfile,
                excludeSemantics: true,
                child: Material(
                  color: p.surface,
                  shape: CircleBorder(side: BorderSide(color: p.border)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.goNamed(AppRoute.profile.name),
                    child: SizedBox.square(
                      dimension: ControlSizes.touch,
                      child: Center(
                        child: Text(
                          name.characters.first.toUpperCase(),
                          style: textTheme.titleSmall,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          EmphasizedText(
            line,
            emphasis: name,
            style: context.bakasText.screenTitle,
          ),
        ],
      ),
    );
  }
}

/// The grid card: "Your year in bakas" (Home) or "Your grid starts today."
/// (EmptyHome).
class _GridCard extends ConsumerWidget {
  const _GridCard({required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final caption = textTheme.labelSmall!.copyWith(color: p.inkSecondary);

    final grid = HabitGrid(
      weeks: data.weeks,
      semanticLabel: l10n.homeGridSemantics(data.daysLit),
      onDayTap: (day) => context.goNamed(
        AppRoute.day.name,
        pathParameters: {RouteParams.date: day.iso},
      ),
    );

    return BakasCard(
      padding: const EdgeInsets.fromLTRB(
        Spacing.md,
        Spacing.md,
        Spacing.md,
        Spacing.smd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!data.isFresh)
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.homeGridTitle,
                    style: textTheme.labelLarge!.copyWith(
                      fontWeight: FontWeight.w600,
                      fontVariations: const [FontVariation.weight(600)],
                    ),
                  ),
                ),
                Text(
                  _range(data.weeks, l10n.localeName),
                  style: caption.mono,
                ),
              ],
            ),
          grid,
          if (data.isFresh) ...[
            Text(
              l10n.homeEmptyTitle,
              style: textTheme.titleLarge!.serif,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              l10n.homeEmptyBody,
              style: textTheme.bodySmall!.copyWith(color: p.inkBody),
            ),
          ] else
            Row(
              children: [
                Expanded(child: Text(l10n.homeGridHint, style: caption)),
                Text(l10n.homeLegendDim, style: caption),
                const SizedBox(width: Spacing.xs),
                for (var level = 0; level <= 4; level++)
                  Padding(
                    padding: const EdgeInsets.only(left: 3),
                    child: SizedBox.square(
                      dimension: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.gridLevel(level),
                          borderRadius: BorderRadius.circular(Radii.sm / 2),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: Spacing.xs),
                Text(l10n.homeLegendBright, style: caption),
              ],
            ),
        ],
      ),
    );
  }

  /// "DEC 2025 — DEC" style range of the grid, in the user's locale.
  static String _range(List<GridWeek> weeks, String locale) {
    final first = weeks.first.days.first.date.toDateTime();
    final last = weeks.last.days.first.date.toDateTime();
    return '${DateFormat('MMM y', locale).format(first)} — '
            '${DateFormat('MMM', locale).format(last)}'
        .toUpperCase();
  }
}

/// Day streak · days lit · done today.
class _Stats extends StatelessWidget {
  const _Stats({required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tiles = [
      ('${data.streak}', l10n.homeStatStreak),
      ('${data.daysLit}', l10n.homeStatDaysLit),
      ('${data.doneToday}/${data.habits.length}', l10n.homeStatDoneToday),
    ];
    return Row(
      children: [
        for (final (i, (number, label)) in tiles.indexed) ...[
          if (i > 0) const SizedBox(width: Spacing.sm),
          Expanded(
            child: BakasCard(
              variant: BakasCardVariant.filled,
              padding: const EdgeInsets.all(Spacing.smd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(number, style: context.bakasText.statNumber),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall!.copyWith(
                      color: context.palette.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// One habit: color bar, name, streak, and a check button that checks in
/// for today (or undoes it).
class _HabitRow extends ConsumerWidget {
  const _HabitRow({required this.item});

  final HomeHabit item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final habit = item.habit;

    return BakasCard(
      radius: Radii.lg,
      padding: const EdgeInsets.fromLTRB(
        Spacing.smd,
        6,
        Spacing.sm,
        6,
      ),
      onTap: () => context.goNamed(
        AppRoute.habitDetail.name,
        pathParameters: {RouteParams.habitId: habit.id},
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 36,
            decoration: BoxDecoration(
              color: colorFromHex(habit.color, fallback: p.accent),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(width: Spacing.smd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  habit.name,
                  style: textTheme.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w500,
                    fontVariations: const [FontVariation.weight(500)],
                  ),
                ),
                const SizedBox(height: Spacing.xs),
                Text(
                  item.streak > 0
                      ? l10n.habitStreakDays(item.streak)
                      : l10n.habitNotYet,
                  style: textTheme.labelSmall!.mono.copyWith(
                    color: p.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          _CheckButton(item: item),
        ],
      ),
    );
  }
}

class _CheckButton extends ConsumerWidget {
  const _CheckButton({required this.item});

  final HomeHabit item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final done = item.doneToday;

    Future<void> toggle() async {
      final dao = ref.read(appDatabaseProvider).checkInsDao;
      final today = ref.read(todayProvider);
      if (done) {
        await dao.undoCheckIn(habitId: item.habit.id, date: today);
      } else {
        unawaited(HapticFeedback.mediumImpact());
        await dao.checkIn(
          habitId: item.habit.id,
          userId: item.habit.userId,
          date: today,
        );
        ref.track(AnalyticsEvent.checkedIn, {
          'quick': true,
          'has_photo': false,
          'has_note': false,
          'has_mood': false,
        });
      }
    }

    return Semantics(
      container: true,
      button: true,
      checked: done,
      label: done
          ? l10n.habitDone(item.habit.name)
          : l10n.habitMarkDone(item.habit.name),
      excludeSemantics: true,
      child: Material(
        color: done ? p.ink : p.background,
        shape: CircleBorder(
          side: done
              ? BorderSide.none
              : BorderSide(color: p.border, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: toggle,
          child: SizedBox.square(
            dimension: ControlSizes.touch,
            child: Icon(
              Icons.check_rounded,
              size: 18,
              color: done ? p.background : p.inkTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

/// The greeting for the time of day (prototype: "Magandang gabi").
String greetingFor(AppLocalizations l10n, DateTime now) => switch (now.hour) {
  >= 5 && < 11 => l10n.homeGreetingMorning,
  >= 11 && < 13 => l10n.homeGreetingNoon,
  >= 13 && < 18 => l10n.homeGreetingAfternoon,
  _ => l10n.homeGreetingEvening,
};

/// The name to greet: the username with its first letter capitalized
/// ("sainty" → "Sainty") until profiles have a display name.
String displayName(String username) => username.isEmpty
    ? username
    : username.characters.first.toUpperCase() +
          username.characters.skip(1).toString();
