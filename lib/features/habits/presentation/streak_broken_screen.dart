import 'dart:async';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/streak.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/habits/data/freeze_providers.dart';
import 'package:bakas/features/habits/domain/streak_freeze.dart';
import 'package:bakas/features/habits/presentation/habit_providers.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

// Prototype StreakBroken geometry.
const int _stripDays = 14;
const double _stripCell = 18;
const double _stripGap = 5;
const double _stripRadius = 5;
const double _stripBorder = 2;
const double _dash = 3;
const double _sidePadding = 28;
const double _optionMinHeight = 64;
const double _optionTile = 36;
const double _optionTileRadius = 10;
const double _optionIcon = 20;
const double _labelSpacing = 1;

/// How long yesterday's square takes to freeze over (scale .7 → 1.25 → 1).
const Duration _freezeDuration = Duration(milliseconds: 480);

enum _Choice { undecided, freeze, fresh }

/// "Okay lang. Life happens." — the prototype's StreakBroken, opened by the
/// app shell the day after a habit's streak of [minStreakToRescue]+ days
/// broke (once per missed day).
///
/// Offers this month's streak freeze, which covers yesterday and keeps the
/// streak, or starting fresh, which stores nothing. Either way the lit days
/// stay on the grid. Opening it counts as asked.
class StreakBrokenScreen extends ConsumerStatefulWidget {
  const StreakBrokenScreen({required this.habitId, super.key});

  final String habitId;

  @override
  ConsumerState<StreakBrokenScreen> createState() => _StreakBrokenScreenState();
}

class _StreakBrokenScreenState extends ConsumerState<StreakBrokenScreen> {
  _Choice _choice = _Choice.undecided;
  bool _saving = false;

  /// The streak that broke, fixed on first read: a freeze changes the data
  /// but not the number this screen talks about.
  int? _lost;

  @override
  void initState() {
    super.initState();
    unawaited(markStreakAsked(ref));
  }

  void _close() =>
      context.canPop() ? context.pop() : context.goNamed(AppRoute.home.name);

  Future<void> _freeze() async {
    final user = ref.read(signedInUserProvider);
    if (user == null) return;
    setState(() => _saving = true);
    unawaited(HapticFeedback.mediumImpact());
    await ref
        .read(appDatabaseProvider)
        .checkInsDao
        .freeze(
          habitId: widget.habitId,
          userId: user.userId,
          date: ref.read(todayProvider).addDays(-1),
          now: ref.read(clockProvider)(),
        );
    if (mounted) {
      setState(() {
        _saving = false;
        _choice = _Choice.freeze;
      });
    }
  }

  void _startFresh() {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _choice = _Choice.fresh);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final yesterday = today.addDays(-1);
    final habit = ref.watch(habitProvider(widget.habitId)).value;
    final checkIns = ref.watch(habitCheckInsProvider(widget.habitId)).value;
    final frozenByHabit = ref.watch(frozenDaysProvider).value;

    final ready = habit != null && checkIns != null && frozenByHabit != null;
    final lit = {
      for (final c in checkIns ?? const <CheckInRow>[])
        LocalDate.parse(c.checkedDate),
    };
    final frozen = {...?frozenByHabit?[widget.habitId]};
    if (ready) {
      _lost ??= currentStreak(
        {...lit, ...frozen}..remove(yesterday),
        today: yesterday,
        isDue: dueFor(habit),
      );
    }
    final count = _lost ?? 0;
    final left = freezesLeft(
      allFrozenDays(frozenByHabit ?? const {}),
      day: yesterday,
    );

    final (title, emphasis, body) = switch (_choice) {
      _Choice.undecided => (
        l10n.streakBrokenTitle,
        l10n.streakBrokenTitleEmphasis,
        l10n.streakBrokenBody(count),
      ),
      _Choice.freeze => (
        l10n.streakBrokenFrozenTitle,
        l10n.streakBrokenFrozenTitleEmphasis,
        l10n.streakBrokenFrozenBody(count),
      ),
      _Choice.fresh => (
        l10n.streakBrokenFreshTitle,
        l10n.streakBrokenFreshTitleEmphasis,
        l10n.streakBrokenFreshBody(count),
      ),
    };

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.sm,
                Spacing.md,
                0,
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: BakasIconButton(
                  icon: Icons.close,
                  semanticLabel: l10n.streakBrokenClose,
                  onPressed: _close,
                ),
              ),
            ),
            Expanded(
              child: !ready
                  ? const SizedBox.expand()
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        _sidePadding,
                        Spacing.lg,
                        _sidePadding,
                        Spacing.lg,
                      ),
                      children: [
                        Semantics(
                          label: _choice == _Choice.freeze
                              ? l10n.streakBrokenStripFrozen
                              : l10n.streakBrokenStripMissed,
                          image: true,
                          child: ExcludeSemantics(
                            child: Center(
                              child: _Strip(
                                today: today,
                                lit: lit,
                                frozen: frozen,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: Spacing.xl),
                        Text(
                          l10n.streakBrokenMissed(habit.name).toUpperCase(),
                          style: textTheme.labelLarge!.mono.copyWith(
                            fontWeight: FontWeight.w400,
                            letterSpacing: _labelSpacing,
                            color: p.inkBody,
                          ),
                        ),
                        const SizedBox(height: Spacing.smd),
                        Semantics(
                          header: true,
                          liveRegion: true,
                          child: EmphasizedText(
                            title,
                            emphasis: emphasis,
                            style: context.bakasText.rescueTitle,
                          ),
                        ),
                        const SizedBox(height: Spacing.smd),
                        Text(
                          body,
                          style: textTheme.bodyMedium!.copyWith(
                            color: p.inkBody,
                          ),
                        ),
                        if (_choice == _Choice.undecided) ...[
                          const SizedBox(height: Spacing.lg),
                          _Option(
                            icon: Icons.ac_unit,
                            tile: FreezeColors.ice,
                            ink: FreezeColors.iceInk,
                            title: l10n.streakBrokenFreeze,
                            detail: left > 0
                                ? l10n.streakBrokenFreezeDetail(count, left)
                                : l10n.streakBrokenNoFreezes,
                            onTap: left > 0 && !_saving ? _freeze : null,
                          ),
                          const SizedBox(height: Spacing.smd),
                          _Option(
                            icon: Icons.restart_alt,
                            tile: FreezeColors.fresh,
                            ink: FreezeColors.freshInk,
                            title: l10n.streakBrokenFresh,
                            detail: l10n.streakBrokenFreshDetail(count),
                            onTap: _saving ? null : _startFresh,
                          ),
                        ],
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.mlg,
                0,
                Spacing.mlg,
                Spacing.md,
              ),
              child: BakasButton(
                label: l10n.homeCheckInCta,
                onPressed: () => context.goNamed(
                  AppRoute.checkIn.name,
                  queryParameters: {'habit': widget.habitId},
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The habit's last two weeks: lit days in amber, earlier freezes in ice,
/// yesterday dashed (or freezing over), today outlined in coral.
class _Strip extends StatelessWidget {
  const _Strip({required this.today, required this.lit, required this.frozen});

  final LocalDate today;
  final Set<LocalDate> lit;
  final Set<LocalDate> frozen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final yesterday = today.addDays(-1);
    return Wrap(
      spacing: _stripGap,
      runSpacing: _stripGap,
      alignment: WrapAlignment.center,
      children: [
        for (var i = _stripDays - 1; i >= 0; i--)
          switch (today.addDays(-i)) {
            final day when day == today => _Square(
              color: p.surface,
              border: p.accent,
            ),
            final day when day == yesterday =>
              frozen.contains(day)
                  ? const _Freezing()
                  : _DashedSquare(color: p.handle),
            final day when lit.contains(day) => _Square(color: p.glow2),
            final day when frozen.contains(day) => const _Square(
              color: FreezeColors.ice,
              border: FreezeColors.iceInk,
            ),
            _ => _Square(color: p.gridEmpty),
          },
      ],
    );
  }
}

class _Square extends StatelessWidget {
  const _Square({required this.color, this.border});

  final Color color;
  final Color? border;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: _stripCell,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(_stripRadius),
        border: switch (border) {
          final c? => Border.all(color: c, width: _stripBorder),
          null => null,
        },
      ),
    ),
  );
}

/// Yesterday, missed: a dashed outline.
class _DashedSquare extends StatelessWidget {
  const _DashedSquare({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(_stripCell),
    painter: _DashedPainter(color),
  );
}

class _DashedPainter extends CustomPainter {
  _DashedPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stripBorder / 2);
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(_stripRadius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stripBorder;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += _dash * 2) {
        canvas.drawPath(metric.extractPath(d, d + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPainter old) => old.color != color;
}

/// Yesterday, covered by a freeze: pops in (.7 → 1.25 → 1) unless Reduce
/// Motion is on.
class _Freezing extends StatelessWidget {
  const _Freezing();

  static final Animatable<double> _pop = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 0.7,
        end: 1.25,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 50,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1.25,
        end: 1,
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: 50,
    ),
  ]);

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    const square = _Square(
      color: FreezeColors.ice,
      border: FreezeColors.iceInk,
    );
    if (reduceMotion) return square;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _freezeDuration,
      builder: (context, t, child) =>
          Transform.scale(scale: _pop.transform(t), child: child),
      child: square,
    );
  }
}

/// A way to continue: an icon tile, a title and a line under it.
class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.tile,
    required this.ink,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final Color tile;
  final Color ink;
  final String title;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      enabled: onTap != null,
      container: true,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Material(
          color: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.group),
            side: BorderSide(color: p.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _optionMinHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                  vertical: Spacing.smd,
                ),
                child: Row(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: tile,
                        borderRadius: BorderRadius.circular(_optionTileRadius),
                      ),
                      child: SizedBox.square(
                        dimension: _optionTile,
                        child: Icon(icon, size: _optionIcon, color: ink),
                      ),
                    ),
                    const SizedBox(width: Spacing.smd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: textTheme.titleSmall!.copyWith(
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            detail,
                            style: textTheme.bodySmall!.copyWith(
                              color: p.inkSecondary,
                            ),
                          ),
                        ],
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
