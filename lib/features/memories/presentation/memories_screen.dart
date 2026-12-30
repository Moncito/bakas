import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/memories/data/on_this_day_notices.dart';
import 'package:bakas/features/memories/domain/month_memory.dart';
import 'package:bakas/features/memories/presentation/memories_providers.dart';
import 'package:bakas/features/memories/presentation/on_this_day_offer.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_card.dart';
import 'package:bakas/shared/widgets/empty_state.dart';
import 'package:bakas/shared/widgets/local_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Height of a calendar day (prototype Memories).
const double memoriesCellHeight = 40;

/// Height of the "On this day" card (prototype Memories).
const double onThisDayHeight = 128;

const double _cellGap = 6;
const double _cellRadius = 10;

/// Outline of a day holding only imported photos.
const double _importedOutline = 1.5;
const double _thumbSize = 64;

/// The Memories tab: "On this day", a month calendar to step into any day,
/// and the month's counts (v1 prototype Memories); EmptyMemories before the
/// first check-in.
class MemoriesScreen extends ConsumerWidget {
  const MemoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = ref.watch(firstMemoryDateProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: switch (first) {
          AsyncData(value: final first?) => OnThisDayOffer(
            child: _Memories(first: first),
          ),
          AsyncData() => const _EmptyMemories(),
          _ => const SizedBox.expand(),
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({this.showTimeDial = true});

  final bool showTimeDial;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.lg, Spacing.md, Spacing.lg, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              l10n.memoriesTitle,
              style: context.bakasText.screenTitle,
            ),
          ),
          if (showTimeDial)
            Semantics(
              container: true,
              button: true,
              label: l10n.dayOpenTimeDial,
              excludeSemantics: true,
              child: Material(
                color: p.ink,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.goNamed(AppRoute.timeDial.name),
                  child: SizedBox.square(
                    dimension: ControlSizes.touch,
                    child: Icon(
                      Icons.history_rounded,
                      size: 20,
                      color: p.background,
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

class _Memories extends ConsumerStatefulWidget {
  const _Memories({required this.first});

  /// The first memory: the calendar goes back no further than its month.
  final LocalDate first;

  @override
  ConsumerState<_Memories> createState() => _MemoriesState();
}

class _MemoriesState extends ConsumerState<_Memories> {
  LocalDate? _month;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final today = ref.watch(todayProvider);
    final thisMonth = monthOf(today);
    final firstMonth = monthOf(widget.first);
    final month = _month ?? thisMonth;
    final memory = ref.watch(monthMemoryProvider(month.iso)).value;
    final onThisDay = ref.watch(onThisDayProvider).value;

    void showMonth(int delta) {
      unawaited(HapticFeedback.selectionClick());
      setState(() => _month = addMonths(month, delta));
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.lg),
      children: [
        const _Header(),
        if (onThisDay != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.md,
              Spacing.md,
              0,
            ),
            child: _OnThisDayCard(
              day: onThisDay,
              onOpened: ref.read(onThisDayNoticesProvider).memoryOpened,
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.md,
            Spacing.md,
            0,
          ),
          child: _Calendar(
            month: month,
            today: today,
            memory: memory,
            onPrevious: month.iso.compareTo(firstMonth.iso) > 0
                ? () => showMonth(-1)
                : null,
            onNext: month.iso.compareTo(thisMonth.iso) < 0
                ? () => showMonth(1)
                : null,
          ),
        ),
        if (memory != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              14,
              Spacing.lg,
              0,
            ),
            child: Wrap(
              spacing: Spacing.md,
              runSpacing: Spacing.xs,
              children: [
                _Count(
                  count: memory.daysLit,
                  label: l10n.memoriesDaysLit(memory.daysLit),
                ),
                _Count(
                  count: memory.photos,
                  label: l10n.memoriesPhotos(memory.photos),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Opens [day] with the Square → day haptic (Motion spec 04).
void _openDay(BuildContext context, LocalDate day) {
  unawaited(HapticFeedback.lightImpact());
  context.goNamed(
    AppRoute.day.name,
    pathParameters: {RouteParams.date: day.iso},
  );
}

class _OnThisDayCard extends StatelessWidget {
  const _OnThisDayCard({required this.day, required this.onOpened});

  final OnThisDay day;
  final VoidCallback onOpened;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final date = DateFormat.yMMMd(
      l10n.localeName,
    ).format(day.date.toDateTime());
    final label = switch (day.gap) {
      OnThisDayGap.year => l10n.memoriesYearsAgo(day.years),
      OnThisDayGap.month => l10n.memoriesMonthAgo,
      OnThisDayGap.week => l10n.memoriesWeekAgo,
    };
    // "Your first 5K" → "Your first 5K." before the date.
    var line = day.line.trim();
    if (line.endsWith('.')) line = line.substring(0, line.length - 1);
    if (line.isNotEmpty && !RegExp(r'[!?…]$').hasMatch(line)) line = '$line.';

    return Semantics(
      container: true,
      button: true,
      label: l10n.memoriesOpenDate(date),
      child: Material(
        color: p.memoryCard,
        borderRadius: BorderRadius.circular(Radii.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            _openDay(context, day.date);
            onOpened();
          },
          // At least the prototype's height; taller with large text.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: onThisDayHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: const EdgeInsets.all(Spacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            label.toUpperCase(),
                            style: textTheme.labelSmall!.mono.copyWith(
                              color: p.glow2,
                            ),
                          ),
                          const SizedBox(height: Spacing.xs),
                          Text(
                            line.isEmpty
                                ? '$date.'
                                : l10n.memoriesCardLine(line, date),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.bakasText.memoryNote.copyWith(
                              fontSize: 24,
                              height: 28 / 24,
                              color: p.onMemoryCard,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Spacing.smd),
                    Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox.square(
                        dimension: _thumbSize,
                        child: switch (day.photo) {
                          final path? => LocalPhoto(
                            path: path,
                            radius: 14,
                            cacheWidth: 192,
                          ),
                          null => DecoratedBox(
                            decoration: BoxDecoration(
                              color: p.onMemoryCard.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.image_outlined,
                              size: 22,
                              color: p.onMemoryCard,
                            ),
                          ),
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Calendar extends StatelessWidget {
  const _Calendar({
    required this.month,
    required this.today,
    required this.memory,
    required this.onPrevious,
    required this.onNext,
  });

  final LocalDate month;
  final LocalDate today;
  final MonthMemory? memory;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final locale = l10n.localeName;
    final days = daysInMonth(month.year, month.month);
    // Sunday-first, like the grid: blanks before the 1st.
    final lead = month.weekday;
    final cells = <LocalDate?>[
      for (var i = 0; i < lead; i++) null,
      for (var d = 1; d <= days; d++) LocalDate.ymd(month.year, month.month, d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    // 6 Dec 2026 is a Sunday.
    final weekdayLetters = [
      for (var i = 0; i < 7; i++)
        DateFormat('EEEEE', locale).format(DateTime(2026, 12, 6 + i)),
    ];

    return BakasCard(
      radius: Radii.card,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, Spacing.md),
      child: Column(
        children: [
          Row(
            children: [
              _MonthArrow(
                icon: Icons.chevron_left_rounded,
                label: l10n.memoriesPreviousMonth,
                onPressed: onPrevious,
              ),
              Expanded(
                child: Text(
                  DateFormat(
                    'MMMM y',
                    locale,
                  ).format(month.toDateTime()).toUpperCase(),
                  textAlign: TextAlign.center,
                  style: textTheme.labelLarge!.mono.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                  ),
                ),
              ),
              _MonthArrow(
                icon: Icons.chevron_right_rounded,
                label: l10n.memoriesNextMonth,
                onPressed: onNext,
              ),
            ],
          ),
          const SizedBox(height: Spacing.smd),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final (i, letter) in weekdayLetters.indexed) ...[
                  if (i > 0) const SizedBox(width: _cellGap),
                  Expanded(
                    child: Text(
                      letter,
                      textAlign: TextAlign.center,
                      style: textTheme.labelSmall!.mono.copyWith(
                        color: p.inkTertiary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          for (var row = 0; row < cells.length; row += 7) ...[
            const SizedBox(height: _cellGap),
            Row(
              children: [
                for (var i = row; i < row + 7; i++) ...[
                  if (i > row) const SizedBox(width: _cellGap),
                  Expanded(
                    child: switch (cells[i]) {
                      final day? => _DayCell(
                        day: day,
                        level: memory?.levelOf(day) ?? 0,
                        imported: memory?.hasImported(day) ?? false,
                        isFuture: day.iso.compareTo(today.iso) > 0,
                      ),
                      null => const SizedBox(height: memoriesCellHeight),
                    },
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MonthArrow extends StatelessWidget {
  const _MonthArrow({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onPressed,
        radius: 22,
        child: SizedBox(
          width: ControlSizes.touch,
          height: ControlSizes.touch,
          child: Icon(
            icon,
            size: 20,
            color: onPressed == null ? p.inkTertiary : p.ink,
          ),
        ),
      ),
    );
  }
}

/// One calendar day, lit like the grid; past days open their Day. A day
/// with only imported photos is a memory, not a day lit: amber outline,
/// no fill.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.level,
    required this.isFuture,
    this.imported = false,
  });

  final LocalDate day;
  final int level;
  final bool isFuture;

  /// Holds photos imported from the gallery.
  final bool imported;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final style = Theme.of(context).textTheme.labelSmall!.mono.copyWith(
      color: isFuture
          ? p.inkTertiary
          : level == 4
          ? p.surfaceRaised
          : p.ink,
    );
    final number = Padding(
      padding: const EdgeInsets.fromLTRB(6, 5, 6, 0),
      child: Text('${day.day}', style: style),
    );
    if (isFuture) {
      return SizedBox(
        height: memoriesCellHeight,
        child: Align(alignment: Alignment.topLeft, child: number),
      );
    }
    final date = DateFormat.yMMMd(l10n.localeName).format(day.toDateTime());
    final memoryOnly = imported && level == 0;
    return Semantics(
      container: true,
      button: true,
      label: memoryOnly
          ? l10n.memoriesOpenImportedDate(date)
          : l10n.memoriesOpenDate(date),
      excludeSemantics: true,
      child: Material(
        color: level == 0 ? p.surface : p.gridLevel(level),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_cellRadius),
          side: memoryOnly
              ? BorderSide(color: p.glow3, width: _importedOutline)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openDay(context, day),
          child: SizedBox(
            height: memoriesCellHeight,
            child: Align(alignment: Alignment.topLeft, child: number),
          ),
        ),
      ),
    );
  }
}

/// "24 days lit": the number in bold mono, then its label.
class _Count extends StatelessWidget {
  const _Count({required this.count, required this.label});

  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$count',
            style: textTheme.labelLarge!.mono.copyWith(
              color: p.ink,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
          ),
          TextSpan(text: ' $label'),
        ],
      ),
      style: textTheme.labelLarge!.copyWith(
        color: p.inkBody,
        letterSpacing: 0,
        fontWeight: FontWeight.w400,
        fontVariations: const [FontVariation.weight(400)],
      ),
    );
  }
}

/// Before the first memory (prototype EmptyMemories), with "Import past
/// photos instead" under the check-in button.
class _EmptyMemories extends StatelessWidget {
  const _EmptyMemories();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header(showTimeDial: false),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: Spacing.lg),
              child: EmptyState(
                illustration: const _Buddy(),
                title: l10n.memoriesEmptyTitle,
                titleEmphasis: l10n.memoriesEmptyTitleEmphasis,
                message: l10n.memoriesEmptyBody,
                actions: [
                  _Milestone(day: 1, text: l10n.memoriesMilestoneFirstDay),
                  _Milestone(day: 7, text: l10n.memoriesMilestoneFirstWeek),
                  _Milestone(day: 30, text: l10n.memoriesMilestoneFirstMonth),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            0,
            Spacing.md,
            Spacing.smd,
          ),
          child: Column(
            children: [
              BakasButton(
                label: l10n.homeCheckInCta,
                onPressed: () => context.goNamed(AppRoute.checkIn.name),
              ),
              const SizedBox(height: Spacing.xs),
              BakasButton(
                label: l10n.memoriesImportInstead,
                variant: BakasButtonVariant.text,
                onPressed: () => context.pushNamed(AppRoute.permissions.name),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Milestone extends StatelessWidget {
  const _Milestone({required this.day, required this.text});

  final int day;
  final String text;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return BakasCard(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 54,
            child: Text(
              context.l10n.memoriesMilestoneDay(day).toUpperCase(),
              style: textTheme.labelMedium!.mono.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: 0,
              ),
            ),
          ),
          const SizedBox(width: Spacing.smd),
          Expanded(
            child: Text(
              text,
              style: textTheme.bodySmall!.copyWith(
                color: context.palette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The bakas buddy: a glowing square with a sleepy face, waiting for the
/// first check-in (prototype EmptyMemories).
class _Buddy extends StatelessWidget {
  const _Buddy();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget feature(double width, double height, BorderRadius radius) =>
        SizedBox(
          width: width,
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(color: p.ink, borderRadius: radius),
          ),
        );
    const eyeRadius = BorderRadius.vertical(bottom: Radius.circular(7));
    return Semantics(
      image: true,
      label: context.l10n.memoriesBuddySemantics,
      child: Container(
        width: 112,
        height: 104,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.xl + 8),
          gradient: RadialGradient(
            center: const Alignment(-0.3, -0.5),
            radius: 1,
            colors: [p.glow1, p.glow2, p.glow3],
            stops: const [0, 0.4, 1],
          ),
          boxShadow: [
            BoxShadow(
              color: p.glow3.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(left: 30, top: 40, child: feature(13, 6, eyeRadius)),
            Positioned(right: 30, top: 40, child: feature(13, 6, eyeRadius)),
            Positioned(
              left: 49,
              top: 62,
              child: feature(14, 4, BorderRadius.circular(2)),
            ),
          ],
        ),
      ),
    );
  }
}
