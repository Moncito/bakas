import 'dart:async';

import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/palette.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The contribution grid (v1 prototype: Home, EmptyHome, HabitDetail).
///
/// Draws [weeks] (from `buildGrid`) as columns of seven squares in one
/// [CustomPainter], scrolled so today's column is visible. Tapping a past or
/// present day plays a light haptic and calls [onDayTap] ("Tap a square
/// to step into that day").
///
/// * All-habits grid: squares use the light scale by check-in count, and the
///   brightest level glows.
/// * One habit: pass [habitColor]; checked days use it (HabitDetail).
/// * Today with nothing yet: a white square with an accent border and a
///   gentle pulse (EmptyHome), still when Reduce Motion is on.
class HabitGrid extends StatefulWidget {
  const HabitGrid({
    required this.weeks,
    this.onDayTap,
    this.habitColor,
    this.cellSize = GridMetrics.cellSize,
    this.gap = GridMetrics.cellGap,
    this.semanticLabel,
    this.monthLabel,
    super.key,
  });

  final List<GridWeek> weeks;
  final ValueChanged<LocalDate>? onDayTap;
  final Color? habitColor;
  final double cellSize;
  final double gap;

  /// A summary for screen readers (e.g. "Your year: 128 days lit"), from ARB.
  final String? semanticLabel;

  /// When set, labels each column where a month starts (HabitDetail:
  /// "JUL AUG …"). Receives the month, 1–12; format it with the locale.
  final String Function(int month)? monthLabel;

  /// Height of the month label row, including the gap below it.
  static const double monthLabelHeight = 18;

  /// Room around the squares for the glow and today's pulse ring.
  static const double inset = 6;

  @override
  State<HabitGrid> createState() => _HabitGridState();
}

class _HabitGridState extends State<HabitGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  bool get _todayIsWaiting => widget.weeks.any(
    (week) => week.days.any((day) => day.isToday && day.level == 0),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(HabitGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  void _syncPulse() {
    final animate = _todayIsWaiting && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_pulse.isAnimating) {
      unawaited(_pulse.repeat());
    } else if (!animate && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _handleTap(TapUpDetails details) {
    final top =
        HabitGrid.inset +
        (widget.monthLabel == null ? 0 : HabitGrid.monthLabelHeight);
    final day = gridDayAt(
      details.localPosition - Offset(HabitGrid.inset, top),
      weeks: widget.weeks,
      cellSize: widget.cellSize,
      gap: widget.gap,
    );
    if (day == null || day.isFuture || widget.onDayTap == null) return;
    // Motion spec 04 (Square → day): light impact on tap.
    unawaited(HapticFeedback.lightImpact());
    widget.onDayTap!(day.date);
  }

  @override
  Widget build(BuildContext context) {
    final stride = widget.cellSize + widget.gap;
    final size = Size(
      widget.weeks.length * stride - widget.gap,
      GridMetrics.daysPerWeek * stride - widget.gap,
    );

    final content = GestureDetector(
      // Screen readers read the grid as one labeled image (and reach each
      // day through the Memories calendar), so the tap area stays silent.
      excludeFromSemantics: true,
      behavior: HitTestBehavior.opaque,
      onTapUp: _handleTap,
      child: Padding(
        padding: const EdgeInsets.all(HabitGrid.inset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.monthLabel != null)
              _MonthLabels(
                weeks: widget.weeks,
                stride: stride,
                width: size.width,
                label: widget.monthLabel!,
              ),
            RepaintBoundary(
              child: CustomPaint(
                size: size,
                painter: HabitGridPainter(
                  weeks: widget.weeks,
                  palette: context.palette,
                  habitColor: widget.habitColor,
                  cellSize: widget.cellSize,
                  gap: widget.gap,
                  pulse: _pulse,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      // Under loose constraints (e.g. inside Center) this shrinks to the
      // grid; under tight ones (a stretched card) it scrolls.
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        // Start at the end: today's column is the last one.
        reverse: true,
        child: content,
      ),
    );
  }
}

/// Month names above the columns where each month starts.
class _MonthLabels extends StatelessWidget {
  const _MonthLabels({
    required this.weeks,
    required this.stride,
    required this.width,
    required this.label,
  });

  final List<GridWeek> weeks;
  final double stride;
  final double width;
  final String Function(int month) label;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall!.mono.copyWith(
      color: context.palette.inkSecondary,
    );
    return SizedBox(
      width: width,
      height: HabitGrid.monthLabelHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (column, week) in weeks.indexed)
            if (week.newMonth case final month?)
              Positioned(
                left: column * stride,
                top: 0,
                child: Text(label(month), style: style),
              ),
        ],
      ),
    );
  }
}

/// The square under [position] (relative to the first square's top-left), or
/// null in the gaps or outside the grid.
GridDay? gridDayAt(
  Offset position, {
  required List<GridWeek> weeks,
  required double cellSize,
  required double gap,
}) {
  final stride = cellSize + gap;
  if (position.dx < 0 || position.dy < 0) return null;
  final column = position.dx ~/ stride;
  final row = position.dy ~/ stride;
  if (column >= weeks.length || row >= GridMetrics.daysPerWeek) return null;
  final inGap =
      position.dx - column * stride > cellSize ||
      position.dy - row * stride > cellSize;
  return inGap ? null : weeks[column].days[row];
}

/// Paints the grid squares. Exposed for tests.
class HabitGridPainter extends CustomPainter {
  HabitGridPainter({
    required this.weeks,
    required this.palette,
    required this.cellSize,
    required this.gap,
    this.habitColor,
    this.pulse,
  }) : super(repaint: pulse);

  final List<GridWeek> weeks;
  final BakasPalette palette;
  final Color? habitColor;
  final double cellSize;
  final double gap;

  /// 0 → 1 → (repeats). Drives today's ring while it waits for a check-in.
  final Animation<double>? pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final stride = cellSize + gap;
    final radius = Radius.circular(cellSize * GridMetrics.cornerRatio);
    final fill = Paint();
    final glow = Paint()
      ..color = palette.gridGlow
      // CSS blur radius 6 px ≈ Gaussian sigma 3.
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    for (final (column, week) in weeks.indexed) {
      for (final (row, day) in week.days.indexed) {
        if (day.isFuture) continue;
        final square = RRect.fromRectAndRadius(
          Rect.fromLTWH(column * stride, row * stride, cellSize, cellSize),
          radius,
        );

        if (day.isToday && day.level == 0) {
          _paintWaitingToday(canvas, square);
          continue;
        }

        if (day.frozen && day.count == 0) {
          _paintFrozen(canvas, square);
          continue;
        }

        if (habitColor != null) {
          fill.color = day.count > 0 ? habitColor! : palette.gridEmpty;
        } else {
          if (day.level == 4) canvas.drawRRect(square, glow);
          fill.color = palette.gridLevel(day.level);
        }
        canvas.drawRRect(square, fill);
      }
    }
  }

  /// A day kept by a streak freeze: ice blue with a blue outline.
  void _paintFrozen(Canvas canvas, RRect square) {
    canvas
      ..drawRRect(square, Paint()..color = FreezeColors.ice)
      ..drawRRect(
        square.deflate(0.75),
        Paint()
          ..color = FreezeColors.iceInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
  }

  /// White square, 2 px accent border, and a ring that swells 0 → 4 px and
  /// back (EmptyHome `bkWait`, 1.8 s ease-in-out).
  void _paintWaitingToday(Canvas canvas, RRect square) {
    final t = pulse?.value ?? 0;
    final swell = Curves.easeInOut.transform(t < 0.5 ? t * 2 : (1 - t) * 2);
    if (swell > 0) {
      canvas.drawRRect(
        square.inflate(4 * swell),
        Paint()..color = palette.accent.withValues(alpha: 0.25),
      );
    }
    canvas
      ..drawRRect(square, Paint()..color = palette.surfaceRaised)
      ..drawRRect(
        square.deflate(1),
        Paint()
          ..color = palette.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(HabitGridPainter old) =>
      !identical(old.weeks, weeks) ||
      old.palette != palette ||
      old.habitColor != habitColor ||
      old.cellSize != cellSize ||
      old.gap != gap;
}
