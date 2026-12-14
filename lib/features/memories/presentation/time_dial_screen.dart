import 'dart:async';
import 'dart:math' as math;

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/palette.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/memories/domain/month_memory.dart';
import 'package:bakas/features/memories/domain/time_dial.dart';
import 'package:bakas/features/memories/presentation/memories_providers.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_card.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Largest size of the dial (prototype TimeDial: 300).
const double timeDialSize = 300;

/// Weeks on the mini grid above the dial (prototype: Jul → Dec).
const int timeDialWeeks = 26;

/// Motion spec 03: snap to the nearest month with a spring.
const SpringDescription _snap = SpringDescription(
  mass: 1,
  stiffness: 300,
  damping: 30,
);

/// Travel back through the months by twisting a dial (v1 prototype
/// TimeDial). Clockwise goes back, one big tick per month; it stops at this
/// month and at the month of the first check-in.
class TimeDialScreen extends ConsumerStatefulWidget {
  const TimeDialScreen({super.key});

  @override
  ConsumerState<TimeDialScreen> createState() => _TimeDialScreenState();
}

class _TimeDialScreenState extends ConsumerState<TimeDialScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _angle = AnimationController.unbounded(
    vsync: this,
  );

  /// Months back shown, to play a click each time it changes.
  int _shown = 0;

  // Gesture tracking.
  Offset? _lastFinger;
  double _lastRotation = 0;
  int _lastPointers = 0;

  @override
  void initState() {
    super.initState();
    _angle.addListener(_onAngle);
    ref.track(AnalyticsEvent.timeDialUsed);
  }

  @override
  void dispose() {
    _angle.dispose();
    super.dispose();
  }

  int get _maxMonths => TimeDial.maxMonthsBack(
    today: ref.read(todayProvider),
    first: ref.read(firstCheckInDateProvider).value,
  );

  int get _monthsBack =>
      TimeDial.monthsBackFor(_angle.value, maxMonths: _maxMonths);

  void _onAngle() {
    final months = _monthsBack;
    if (months != _shown) {
      // Motion spec 03: a click each time a month boundary is crossed.
      unawaited(HapticFeedback.selectionClick());
      setState(() => _shown = months);
    }
  }

  void _turnBy(double delta) {
    _angle.value = TimeDial.clampAngle(
      _angle.value + delta,
      maxMonths: _maxMonths,
    );
  }

  void _onScaleStart(ScaleStartDetails details, Offset center) {
    _angle.stop();
    _lastFinger = details.localFocalPoint - center;
    _lastRotation = 0;
    _lastPointers = details.pointerCount;
  }

  void _onScaleUpdate(ScaleUpdateDetails details, Offset center) {
    if (details.pointerCount != _lastPointers) {
      // A finger joined or left: start measuring again from here.
      _lastPointers = details.pointerCount;
      _lastFinger = details.localFocalPoint - center;
      _lastRotation = details.rotation;
      return;
    }
    if (details.pointerCount >= 2) {
      // Two fingers: the twist between them.
      _turnBy(details.rotation - _lastRotation);
      _lastRotation = details.rotation;
    } else {
      // One finger: dragged around the dial's center.
      final finger = details.localFocalPoint - center;
      _turnBy(TimeDial.turn(_lastFinger ?? finger, finger));
      _lastFinger = finger;
    }
  }

  void _onScaleEnd() => _settleOn(_monthsBack);

  /// Snaps the dial onto [months] back (a spring, or straight there with
  /// Reduce Motion).
  void _settleOn(int months) {
    final target = months * TimeDial.monthAngle;
    if (MediaQuery.disableAnimationsOf(context)) {
      _angle.value = target;
      return;
    }
    unawaited(
      _angle.animateWith(SpringSimulation(_snap, _angle.value, target, 0)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    // Rebuild when the first check-in arrives (it sets how far back).
    ref.watch(firstCheckInDateProvider);
    final maxMonths = _maxMonths;
    final monthsBack = _shown.clamp(0, maxMonths);
    final day = TimeDial.dayFor(today, monthsBack);
    final month = monthOf(day);
    final locale = l10n.localeName;
    final monthName = DateFormat('MMMM', locale).format(month.toDateTime());
    final year = '${month.year}';

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, screen) {
            // Short screens (budget phones, split screen) scroll instead,
            // with a smaller dial.
            // Large text needs the room too.
            final compact =
                screen.maxHeight < _roomyHeight ||
                MediaQuery.textScalerOf(context).scale(1) > 1.3;
            final column = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.md,
                    Spacing.sm,
                    Spacing.md,
                    0,
                  ),
                  child: Row(
                    children: [
                      BakasIconButton(
                        icon: Icons.close_rounded,
                        semanticLabel: l10n.timeDialClose,
                        onPressed: () => context.canPop()
                            ? context.pop()
                            : context.goNamed(AppRoute.memories.name),
                      ),
                      Expanded(
                        child: Text(
                          l10n.memoriesTitle,
                          textAlign: TextAlign.center,
                          style: textTheme.labelLarge!.copyWith(
                            fontWeight: FontWeight.w600,
                            fontVariations: const [FontVariation.weight(600)],
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                      const SizedBox(width: ControlSizes.touch),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.lg,
                    Spacing.mlg,
                    Spacing.lg,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.timeDialTravelling.toUpperCase(),
                        style: textTheme.labelMedium!.mono.copyWith(
                          color: p.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: Spacing.xs),
                      EmphasizedText(
                        '$monthName $year',
                        emphasis: year,
                        style: context.bakasText.onboardingTitle,
                      ),
                      const SizedBox(height: Spacing.xs),
                      _MonthSummary(month: month),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.md,
                    18,
                    Spacing.md,
                    0,
                  ),
                  child: _MiniGrid(today: today, day: day),
                ),
                _DialSlot(
                  compact: compact,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = math.min(
                        timeDialSize,
                        math.min(constraints.maxWidth, constraints.maxHeight) -
                            Spacing.md,
                      );
                      if (size <= 0) return const SizedBox.shrink();
                      final center = Offset(size / 2, size / 2);
                      return Center(
                        child: Semantics(
                          label: l10n.timeDialSemantics,
                          value: l10n.timeDialValue(monthsBack),
                          increasedValue: monthsBack < maxMonths
                              ? l10n.timeDialValue(monthsBack + 1)
                              : null,
                          decreasedValue: monthsBack > 0
                              ? l10n.timeDialValue(monthsBack - 1)
                              : null,
                          onIncrease: monthsBack < maxMonths
                              ? () => _settleOn(monthsBack + 1)
                              : null,
                          onDecrease: monthsBack > 0
                              ? () => _settleOn(monthsBack - 1)
                              : null,
                          child: GestureDetector(
                            key: const Key('timeDial'),
                            behavior: HitTestBehavior.opaque,
                            onScaleStart: (d) => _onScaleStart(d, center),
                            onScaleUpdate: (d) => _onScaleUpdate(d, center),
                            onScaleEnd: (_) => _onScaleEnd(),
                            child: SizedBox.square(
                              dimension: size,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Positioned.fill(
                                    child: RepaintBoundary(
                                      child: CustomPaint(
                                        painter: TimeDialPainter(
                                          angle: _angle,
                                          palette: p,
                                        ),
                                      ),
                                    ),
                                  ),
                                  ExcludeSemantics(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          monthsBack == 0
                                              ? '0'
                                              : '−$monthsBack',
                                          style: context.bakasText.statNumber
                                              .copyWith(
                                                fontSize: 30,
                                                height: 1.2,
                                              ),
                                        ),
                                        Text(
                                          l10n
                                              .timeDialMonthsAgo(monthsBack)
                                              .toUpperCase(),
                                          style: textTheme.labelSmall!.mono
                                              .copyWith(color: p.inkSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.lg,
                    0,
                    Spacing.lg,
                    Spacing.xl,
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.rotate_right_rounded,
                            size: 18,
                            color: p.inkSecondary,
                          ),
                          const SizedBox(width: Spacing.sm),
                          Flexible(
                            child: Text(
                              l10n.timeDialHint,
                              style: textTheme.bodySmall!.copyWith(
                                color: p.inkSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      BakasButton(
                        label: l10n.timeDialStepInto(
                          DateFormat.MMMd(locale).format(day.toDateTime()),
                        ),
                        size: BakasButtonSize.medium,
                        onPressed: () {
                          unawaited(HapticFeedback.lightImpact());
                          context.goNamed(
                            AppRoute.day.name,
                            pathParameters: {RouteParams.date: day.iso},
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            );
            return compact ? SingleChildScrollView(child: column) : column;
          },
        ),
      ),
    );
  }
}

/// Below this height the screen scrolls and the dial shrinks.
const double _roomyHeight = 720;

/// Holds the dial: all the room left, or a fixed height when scrolling.
class _DialSlot extends StatelessWidget {
  const _DialSlot({required this.compact, required this.child});

  final bool compact;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      compact ? SizedBox(height: 260, child: child) : Expanded(child: child);
}

/// "23 days lit · your longest run was 11 days" for [month].
class _MonthSummary extends ConsumerWidget {
  const _MonthSummary({required this.month});

  final LocalDate month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final memory = ref.watch(monthMemoryProvider(month.iso)).value;
    final style = Theme.of(
      context,
    ).textTheme.bodySmall!.copyWith(color: p.inkSecondary);
    if (memory == null) return Text('', style: style);
    final lit = [for (final iso in memory.counts.keys) LocalDate.parse(iso)];
    final last = addMonths(month, 1).addDays(-1);
    final run = lit.isEmpty ? 0 : bestStreak(lit, today: last);
    return Text(
      [
        l10n.timeDialDaysLit(memory.daysLit),
        if (run > 0) l10n.timeDialLongestRun(run),
      ].join(' · '),
      style: style,
    );
  }
}

/// Half a year of the grid around the chosen month: that month bright, the
/// rest faded, the chosen day's week ringed (prototype TimeDial).
class _MiniGrid extends ConsumerWidget {
  const _MiniGrid({required this.today, required this.day});

  final LocalDate today;
  final LocalDate day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final month = monthOf(day);
    final monthEnd = addMonths(month, 1).addDays(-1);
    // Show what follows the month too, but never past today.
    var end = monthEnd.addDays(56);
    if (end.isAfter(today)) end = today;
    final start = end.startOfWeek.addDays(-7 * (timeDialWeeks - 1));
    final rows =
        ref.watch(checkInsBetweenProvider('${start.iso}|${end.iso}')).value ??
        const [];
    final weeks = buildGrid(
      today: end,
      counts: countByDay(rows.map((c) => LocalDate.parse(c.checkedDate))),
      weeks: timeDialWeeks,
    );
    final labelStyle = Theme.of(
      context,
    ).textTheme.labelSmall!.mono.copyWith(fontSize: 10, color: p.inkTertiary);

    return ExcludeSemantics(
      child: BakasCard(
        radius: Radii.card,
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.smd,
          vertical: 14,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stride = constraints.maxWidth / timeDialWeeks;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 14,
                  width: constraints.maxWidth,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final (i, week) in weeks.indexed)
                        if (week.newMonth case final m?)
                          Positioned(
                            left: i * stride,
                            child: Text(
                              DateFormat(
                                'MMM',
                                l10n.localeName,
                              ).format(DateTime(2000, m)).toUpperCase(),
                              style: m == month.month
                                  ? labelStyle.copyWith(
                                      color: p.ink,
                                      fontWeight: FontWeight.w700,
                                    )
                                  : labelStyle,
                            ),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: Spacing.sm),
                SizedBox(
                  width: constraints.maxWidth,
                  height: stride * 7,
                  child: CustomPaint(
                    painter: _MiniGridPainter(
                      weeks: weeks,
                      month: month,
                      day: day,
                      palette: p,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MiniGridPainter extends CustomPainter {
  _MiniGridPainter({
    required this.weeks,
    required this.month,
    required this.day,
    required this.palette,
  });

  final List<GridWeek> weeks;
  final LocalDate month;
  final LocalDate day;
  final BakasPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final stride = size.width / weeks.length;
    final cell = stride * 0.8;
    final paint = Paint();
    for (final (column, week) in weeks.indexed) {
      for (final (row, d) in week.days.indexed) {
        if (d.isFuture) continue;
        final inMonth =
            d.date.year == month.year && d.date.month == month.month;
        paint.color = palette
            .gridLevel(d.level)
            .withValues(alpha: inMonth ? 1 : 0.45);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(column * stride, row * stride, cell, cell),
            Radius.circular(cell / 4),
          ),
          paint,
        );
      }
      if (week.days.any((d) => d.date.iso == day.iso)) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              column * stride - 1.5,
              -1.5,
              cell + 3,
              7 * stride - (stride - cell) + 3,
            ),
            const Radius.circular(3),
          ),
          Paint()
            ..color = palette.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MiniGridPainter old) =>
      !identical(old.weeks, weeks) ||
      old.day.iso != day.iso ||
      old.palette != palette;
}

/// The dial: 48 ticks (12 big ones, one per month), and a coral arc from
/// the top, clockwise, as far back as it's turned. Exposed for tests.
class TimeDialPainter extends CustomPainter {
  TimeDialPainter({required this.angle, required this.palette})
    : super(repaint: angle);

  /// Radians turned back from today (clockwise).
  final Animation<double> angle;
  final BakasPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final s = size.width / timeDialSize;
    final turned = math.max(0, angle.value);
    // Within the current turn of the dial; a finished year keeps a faint
    // full ring underneath.
    final years = (turned / (2 * math.pi)).floor();
    final sweep = turned - years * 2 * math.pi;

    canvas
      ..drawCircle(c, 138 * s, Paint()..color = palette.surface)
      ..drawCircle(
        c,
        138 * s,
        Paint()
          ..color = palette.border
          ..style = PaintingStyle.stroke,
      );

    for (var i = 0; i < 48; i++) {
      final a = i / 48 * 2 * math.pi - math.pi / 2;
      final major = i % 4 == 0;
      final dir = Offset(math.cos(a), math.sin(a));
      final lit = years > 0 || i / 48 * 2 * math.pi <= sweep + 1e-6;
      canvas.drawLine(
        c + dir * 132 * s,
        c + dir * (major ? 108 : 118) * s,
        Paint()
          ..color = lit && turned > 0
              ? palette.accent
              : major
              ? palette.inkTertiary
              : palette.border
          ..strokeWidth = (major ? 2.5 : 1.5) * s
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.drawCircle(c, 86 * s, Paint()..color = palette.background);

    final arcRect = Rect.fromCircle(center: c, radius: 130 * s);
    final arc = Paint()
      ..color = palette.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * s
      ..strokeCap = StrokeCap.round;
    if (years > 0) {
      canvas.drawCircle(
        c,
        130 * s,
        Paint()
          ..color = palette.accent.withValues(alpha: 0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * s,
      );
    }
    canvas.drawArc(arcRect, -math.pi / 2, sweep, false, arc);
    final knob =
        c +
        Offset(math.cos(sweep - math.pi / 2), math.sin(sweep - math.pi / 2)) *
            130 *
            s;
    canvas.drawCircle(knob, 9 * s, Paint()..color = palette.accent);
  }

  @override
  bool shouldRepaint(TimeDialPainter old) =>
      old.angle != angle || old.palette != palette;
}
