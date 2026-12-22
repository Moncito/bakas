import 'dart:async';

import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/habits/data/freeze_providers.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/habits/presentation/habit_providers.dart';
import 'package:bakas/features/memories/data/gallery_import.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

// Prototype CheckInDone geometry.
const int _weeks = 4;
const double _gridWidth = 292;
const double _cellHeight = 34;
const double _cellRadius = 9;
const double _cellGap = 8;
const double _litScale = 1.2;
const double _sidePadding = 28;
const double _sectionGap = 40;
const double _bottomPadding = 36;
const double _labelSpacing = 1;
const EdgeInsets _chipPadding = EdgeInsets.symmetric(
  horizontal: Spacing.smd,
  vertical: 7,
);

/// How long today's square takes to ignite (a short spring).
const Duration _igniteDuration = Duration(milliseconds: 450);

/// "Today is *lit.*" — the prototype's CheckInDone, shown after saving a
/// check-in from the check-in sheet.
///
/// The habit's last four weeks with today igniting, its streak, and what was
/// added ([photo], [voice], [note], [mood]). Always dark, like the
/// prototype. The prototype's "Share with friends" waits for Friends (v1.1).
class CheckInDoneScreen extends ConsumerStatefulWidget {
  const CheckInDoneScreen({
    required this.habitId,
    this.photo = false,
    this.voice = false,
    this.note = false,
    this.mood,
    super.key,
  });

  final String habitId;
  final bool photo;
  final bool voice;
  final bool note;
  final Mood? mood;

  @override
  ConsumerState<CheckInDoneScreen> createState() => _CheckInDoneScreenState();
}

class _CheckInDoneScreenState extends ConsumerState<CheckInDoneScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(HapticFeedback.mediumImpact());
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.night,
      child: Builder(
        builder: (context) {
          final p = context.palette;
          final checkIns = ref
              .watch(habitCheckInsProvider(widget.habitId))
              .value;
          return SystemBars(
            child: Scaffold(
              backgroundColor: p.background,
              body: SafeArea(
                child: checkIns == null
                    ? const SizedBox.expand()
                    : _content(context, [
                        for (final c in checkIns)
                          LocalDate.parse(c.checkedDate),
                      ]),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _content(BuildContext context, List<LocalDate> days) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final habit = ref.watch(habitProvider(widget.habitId)).value;
    final frozen =
        ref.watch(frozenDaysProvider).value?[widget.habitId] ?? const [];
    final streak = currentStreak(
      [...days, ...frozen],
      today: today,
      isDue: habit == null ? dueOn(null) : dueFor(habit),
    );
    // The first time, past photos are offered before Today (§6.1).
    final offerImport = ref.watch(offerImportProvider).value ?? false;
    final chips = [
      if (widget.photo) l10n.checkInDonePhoto,
      if (widget.voice) l10n.checkInDoneVoice,
      if (widget.note) l10n.checkInDoneNote,
      if (widget.mood case final mood?) l10n.dayMood(moodLabel(l10n, mood)),
    ];

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: _sidePadding),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: _sectionGap),
                    Semantics(
                      label: l10n.checkInDoneGridSemantics,
                      image: true,
                      child: _DoneGrid(
                        weeks: buildGrid(
                          today: today,
                          counts: countByDay(days),
                          weeks: _weeks,
                        ),
                      ),
                    ),
                    const SizedBox(height: _sectionGap),
                    Text(
                      (streak <= 1
                              ? l10n.checkInDoneNewStart
                              : l10n.checkInDoneStreak(streak))
                          .toUpperCase(),
                      textAlign: TextAlign.center,
                      style: textTheme.labelLarge!.mono.copyWith(
                        fontWeight: FontWeight.w400,
                        letterSpacing: _labelSpacing,
                        color: p.glow2,
                      ),
                    ),
                    const SizedBox(height: Spacing.smd),
                    EmphasizedText(
                      l10n.checkInDoneTitle,
                      emphasis: l10n.checkInDoneTitleEmphasis,
                      textAlign: TextAlign.center,
                      style: context.bakasText.doneTitle,
                    ),
                    const SizedBox(height: Spacing.smd),
                    Text(
                      l10n.checkInDoneBody,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium!.copyWith(color: p.inkBody),
                    ),
                    if (chips.isNotEmpty) ...[
                      const SizedBox(height: _sectionGap),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: Spacing.sm,
                        runSpacing: Spacing.sm,
                        children: [
                          for (final chip in chips) _Chip(chip.toUpperCase()),
                        ],
                      ),
                    ],
                    const SizedBox(height: _sectionGap),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.mlg,
            0,
            Spacing.mlg,
            _bottomPadding,
          ),
          child: BakasButton(
            label: l10n.checkInDoneBack,
            onPressed: () => context.goNamed(
              offerImport ? AppRoute.permissions.name : AppRoute.home.name,
            ),
          ),
        ),
      ],
    );
  }
}

/// What was added: "+1 PHOTO", "+1 NOTE", "MOOD · GOOD".
class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: p.surface,
        shape: StadiumBorder(side: BorderSide(color: p.border)),
      ),
      child: Padding(
        padding: _chipPadding,
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelSmall!.mono.copyWith(color: p.inkBody),
        ),
      ),
    );
  }
}

/// The habit's last [_weeks] weeks, Sunday first; today ignites (glows and
/// grows) on arrival, days after it are dark.
class _DoneGrid extends StatelessWidget {
  const _DoneGrid({required this.weeks});

  final List<GridWeek> weeks;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: _gridWidth,
      child: GridView.count(
        crossAxisCount: GridMetrics.daysPerWeek,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: _cellGap,
        crossAxisSpacing: _cellGap,
        mainAxisExtent: _cellHeight,
        clipBehavior: Clip.none,
        children: [
          for (final week in weeks)
            for (final day in week.days)
              if (day.isToday)
                const _TodayCell()
              else
                _Cell(
                  color: day.isFuture ? p.surface : p.gridLevel(day.level),
                ),
        ],
      ),
    );
  }
}

class _TodayCell extends StatelessWidget {
  const _TodayCell();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
      duration: reduceMotion ? Duration.zero : _igniteDuration,
      curve: Curves.easeOutBack,
      builder: (context, t, _) {
        final lit = t.clamp(0.0, 1.0);
        return Transform.scale(
          scale: 1 + (_litScale - 1) * t,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (lit < 1) _Cell(color: p.gridEmpty),
              Opacity(
                opacity: lit,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(_cellRadius),
                    gradient: RadialGradient(
                      center: const Alignment(-0.3, -0.44),
                      radius: 1,
                      colors: [p.glow1, p.glow2, p.glow3, p.glow4],
                      stops: const [0, 0.35, 0.7, 1],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: p.glow2.withValues(alpha: 0.25),
                        spreadRadius: 5,
                      ),
                      BoxShadow(
                        color: p.glow3.withValues(alpha: 0.7),
                        blurRadius: 30,
                        spreadRadius: 8,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(_cellRadius),
    ),
  );
}
