import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/hex_color.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/friend_compare.dart';
import 'package:bakas/features/community/presentation/moderation_sheets.dart';
import 'package:bakas/features/profile/data/profile_providers.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/bakas_sheet.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/empty_state.dart';
import 'package:bakas/shared/widgets/profile_square.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Size of the friend's grid squares (prototype FriendProfile: 9 px).
const double _cellSize = 9;

/// The friend's square next to their name (prototype: 48 px, 14 px corners).
const double _squareSize = 48;
const double _squareRadius = 14;

/// Size of a legend swatch and a habit card's color dot.
const double _swatchSize = 9;
const double _dotSize = 8;

/// The grid's fade-in when it appears or the view changes (none with
/// Reduce Motion).
const Duration _fadeIn = Duration(milliseconds: 300);

/// Someone else's profile (v1 prototype FriendProfile): a dark header with
/// their square, name, streak and Follow button, their last 26 weeks — on
/// their own or side by side with the user's — then the habits they share.
///
/// The header's ⋯ blocks them (PROJECT_PLAN §6.2); once blocked, Unblock
/// takes Follow's place. Not built yet, waiting on their own tasks: "Send a
/// glow" and reactions ("You grooved …").
class FriendProfileScreen extends ConsumerStatefulWidget {
  const FriendProfileScreen({required this.username, super.key});

  /// Without the `@`.
  final String username;

  @override
  ConsumerState<FriendProfileScreen> createState() =>
      _FriendProfileScreenState();
}

class _FriendProfileScreenState extends ConsumerState<FriendProfileScreen> {
  bool _sideBySide = false;
  bool _saving = false;
  String? _followError;

  void _leave() =>
      context.canPop() ? context.pop() : context.goNamed(AppRoute.feed.name);

  Future<void> _toggleFollow(FriendView view) async {
    final l10n = context.l10n;
    final follow = !view.following;
    unawaited(HapticFeedback.lightImpact());
    setState(() {
      _saving = true;
      _followError = null;
    });
    try {
      await setFollowing(ref, view.profile, follow: follow);
      ref.track(AnalyticsEvent.followed, {'following': follow});
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _followError = isOfflineError(error)
              ? l10n.friendFollowOffline
              : l10n.friendFollowFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// ⋯ › Block: confirm, block, then leave the profile.
  Future<void> _openMore(FriendView view) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final name = firstNameOf(view.profile);
    unawaited(HapticFeedback.selectionClick());
    final block = await showBakasSheet<bool>(
      context: context,
      builder: (sheetContext) => SheetOption(
        label: l10n.feedBlockPerson(name),
        icon: Icons.block_rounded,
        destructive: true,
        onTap: () => Navigator.pop(sheetContext, true),
      ),
    );
    if (block != true || !mounted) return;
    if (!await confirmBlock(context, view.profile) || !mounted) return;
    setState(() => _saving = true);
    try {
      await setBlocked(ref, view.profile, block: true);
      showMessage(messenger, l10n.blockDone(name));
      if (mounted) _leave();
    } on Object catch (error) {
      showMessage(messenger, actionFailedMessage(l10n, error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _unblock(FriendView view) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    unawaited(HapticFeedback.lightImpact());
    setState(() => _saving = true);
    try {
      await setBlocked(ref, view.profile, block: false);
    } on Object catch (error) {
      showMessage(messenger, actionFailedMessage(l10n, error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(friendViewProvider(widget.username));
    final Widget header;
    final List<Widget> body;

    if (async.hasValue && !async.hasError) {
      final view = async.value;
      if (view == null) {
        header = _Header(onBack: _leave);
        body = [_NotFound(username: widget.username, onBack: _leave)];
      } else {
        header = _Header(
          onBack: _leave,
          follow: view.blocked
              ? _FollowButton(
                  following: false,
                  label: context.l10n.friendUnblock,
                  saving: _saving,
                  onPressed: () => unawaited(_unblock(view)),
                )
              : _FollowButton(
                  following: view.following,
                  saving: _saving,
                  onPressed: () => unawaited(_toggleFollow(view)),
                ),
          more: view.blocked
              ? null
              : BakasIconButton(
                  icon: Icons.more_horiz_rounded,
                  semanticLabel: context.l10n.friendMoreOptions,
                  onPressed: _saving ? null : () => unawaited(_openMore(view)),
                ),
          children: [
            _Identity(view: view),
            if (_followError case final error?) ...[
              const SizedBox(height: Spacing.sm),
              _FollowError(message: error),
            ],
            const SizedBox(height: Spacing.md),
            ..._gridArea(view),
          ],
        );
        body = view.access == GridAccess.visible
            ? _visibleBody(view)
            : const [];
      }
    } else if (async.hasError && !async.isLoading) {
      header = _Header(onBack: _leave);
      final name = '@${widget.username}';
      body = [
        _LoadError(
          message: isOfflineError(async.error!)
              ? context.l10n.friendOffline(name)
              : context.l10n.friendLoadFailed(name),
          onRetry: () => ref.invalidate(friendViewProvider(widget.username)),
        ),
      ];
    } else {
      // Loading: quiet, just the header's shape.
      header = _Header(onBack: _leave);
      body = const [];
    }

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [header, ...body],
      ),
    );
  }

  /// The toggle and grid, or one line saying why there's no grid.
  List<Widget> _gridArea(FriendView view) {
    final l10n = context.l10n;
    final name = firstNameOf(view.profile);
    return switch (view.access) {
      GridAccess.visible => [
        _ViewToggle(
          name: name,
          sideBySide: _sideBySide,
          onChanged: (value) => setState(() => _sideBySide = value),
        ),
        const SizedBox(height: Spacing.md),
        _FriendGrid(view: view, sideBySide: _sideBySide),
      ],
      GridAccess.notFollowing => [_GridNote(l10n.friendFollowToSee(name))],
      GridAccess.private => [_GridNote(l10n.friendPrivate(name))],
      GridAccess.blocked => [_GridNote(l10n.friendBlocked(name))],
    };
  }

  List<Widget> _visibleBody(FriendView view) {
    final today = ref.watch(todayProvider);
    final name = firstNameOf(view.profile);
    final habits = view.grid.habits;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          Spacing.mlg,
          Spacing.lg,
          0,
        ),
        child: _Sentence(view: view, sideBySide: _sideBySide),
      ),
      if (habits.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.md,
            Spacing.md,
            0,
          ),
          child: Column(
            children: [
              for (var i = 0; i < habits.length; i += 2) ...[
                if (i > 0) const SizedBox(height: Spacing.sm),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _HabitCard(
                          habit: habits[i],
                          streak: view.grid.habitStreak(habits[i], today),
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      Expanded(
                        child: i + 1 < habits.length
                            ? _HabitCard(
                                habit: habits[i + 1],
                                streak: view.grid.habitStreak(
                                  habits[i + 1],
                                  today,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          Spacing.xl,
          Spacing.xl,
          Spacing.xl,
          Spacing.xl,
        ),
        child: Text(
          context.l10n.friendFooter(name),
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodySmall!.copyWith(color: context.palette.inkBody),
        ),
      ),
    ];
  }
}

/// The dark rounded header (night palette, like the user's own Profile):
/// back, [follow] and [more] on top, then [children].
class _Header extends StatelessWidget {
  const _Header({
    required this.onBack,
    this.follow,
    this.more,
    this.children = const [],
  });

  final VoidCallback onBack;
  final Widget? follow;
  final Widget? more;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.night,
      child: Builder(
        builder: (context) {
          final p = context.palette;
          return SystemBars(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.background,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(Radii.xl + Spacing.sm),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  Spacing.md,
                  MediaQuery.paddingOf(context).top + Spacing.sm,
                  Spacing.md,
                  Spacing.mlg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        BakasIconButton(
                          icon: Icons.chevron_left_rounded,
                          semanticLabel: context.l10n.friendBack,
                          onPressed: onBack,
                        ),
                        // Follow gives way (wraps) before the row overflows
                        // at large text.
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: follow,
                          ),
                        ),
                        if (more != null) ...[
                          const SizedBox(width: Spacing.sm),
                          more!,
                        ],
                      ],
                    ),
                    if (children.isNotEmpty) ...[
                      const SizedBox(height: Spacing.md),
                      ...children,
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "Follow" (filled) / "Following" (outlined), a pressed toggle for screen
/// readers; with a [label], a plain filled button ("Unblock").
class _FollowButton extends StatelessWidget {
  const _FollowButton({
    required this.following,
    required this.saving,
    required this.onPressed,
    this.label,
  });

  final bool following;

  /// In place of Follow / Following; not a toggle then.
  final String? label;
  final bool saving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final label =
        this.label ?? (following ? l10n.friendFollowing : l10n.friendFollow);
    final background = following ? Colors.transparent : p.ink;
    final foreground = following ? p.ink : p.background;
    final shape = StadiumBorder(
      side: BorderSide(color: following ? p.inkTertiary : p.ink),
    );
    final style = Theme.of(context).textTheme.labelLarge!.copyWith(
      color: foreground,
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation.weight(600)],
      letterSpacing: 0,
    );

    return Semantics(
      container: true,
      button: true,
      toggled: this.label == null ? following : null,
      enabled: !saving,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: saving ? null : onPressed,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: ControlSizes.touch,
              minWidth: ControlSizes.touch,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: Center(
                widthFactor: 1,
                child: saving
                    ? SizedBox.square(
                        dimension: Spacing.md,
                        child: CircularProgressIndicator(
                          semanticsLabel: '',
                          strokeWidth: 2,
                          color: foreground,
                        ),
                      )
                    : Text(label, style: style),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Why following or unfollowing didn't work.
class _FollowError extends StatelessWidget {
  const _FollowError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        textAlign: TextAlign.end,
        style: Theme.of(
          context,
        ).textTheme.labelMedium!.copyWith(color: context.palette.accentInk),
      ),
    );
  }
}

/// Their square, name and "@username · N-day streak".
class _Identity extends ConsumerWidget {
  const _Identity({required this.view});

  final FriendView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final profile = view.profile;
    final streak = view.access == GridAccess.visible
        ? view.grid.currentStreakOn(ref.watch(todayProvider))
        : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
      child: Row(
        children: [
          ProfileSquare(
            light: profile.squareLight,
            size: _squareSize,
            radius: _squareRadius,
          ),
          const SizedBox(width: Spacing.smd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    profile.name,
                    style: context.bakasText.dayTitle,
                    textScaler: headlineTextScaler(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  streak > 0
                      ? l10n.friendHandleStreak(profile.username, streak)
                      : l10n.friendHandle(profile.username),
                  style: Theme.of(
                    context,
                  ).textTheme.labelMedium!.mono.copyWith(color: p.inkBody),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One line in the header where the grid would be.
class _GridNote extends StatelessWidget {
  const _GridNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.sm,
        vertical: Spacing.sm,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium!.copyWith(color: context.palette.inkBody),
      ),
    );
  }
}

/// "{name}'s grid" / "Side by side".
class _ViewToggle extends StatelessWidget {
  const _ViewToggle({
    required this.name,
    required this.sideBySide,
    required this.onChanged,
  });

  final String name;
  final bool sideBySide;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.surfaceRaised,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.xs),
        child: Row(
          children: [
            Expanded(
              child: _Segment(
                label: l10n.friendTheirGrid(name),
                selected: !sideBySide,
                onTap: () => onChanged(false),
              ),
            ),
            Expanded(
              child: _Segment(
                label: l10n.friendSideBySide,
                selected: sideBySide,
                onTap: () => onChanged(true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.smd),
    );
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? p.ink : Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: selected
              ? null
              : () {
                  unawaited(HapticFeedback.selectionClick());
                  onTap();
                },
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ControlSizes.touch),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.sm,
                vertical: Spacing.xs,
              ),
              child: Center(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge!.copyWith(
                    color: selected ? p.background : p.ink,
                    fontWeight: FontWeight.w600,
                    fontVariations: const [FontVariation.weight(600)],
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A painted square: its color and whether it glows.
typedef _Cell = ({Color color, Color? glow});

/// The last [friendGridWeeks] weeks: the friend's days in their light, or
/// side by side with the user's own (sabay days glow amber), plus a legend.
class _FriendGrid extends ConsumerWidget {
  const _FriendGrid({required this.view, required this.sideBySide});

  final FriendView view;
  final bool sideBySide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final today = ref.watch(todayProvider);
    final weeks = buildGrid(today: today, weeks: friendGridWeeks);
    final theirs = view.grid.litDays.toSet();
    final name = firstNameOf(view.profile);
    final theirLight = squareLightColors(view.profile.squareLight);

    final List<List<_Cell>> cells;
    final String semantics;
    Widget? legend;
    if (!sideBySide) {
      cells = [
        for (final week in weeks)
          [
            for (final day in week.days)
              (
                color: !day.isFuture && theirs.contains(day.date)
                    ? theirLight[1]
                    : p.gridEmpty,
                glow: null,
              ),
          ],
      ];
      semantics = l10n.friendGridSemantics(
        name,
        theirs.where((d) => !d.isAfter(today)).length,
      );
    } else {
      final mine = ref.watch(myFriendGridDaysProvider).value ?? const {};
      final myLight = squareLightColors(
        ref.watch(myProfileProvider).value?.squareLight ?? SquareLight.amber,
      );
      final their = theirLight.last;
      final my = myLight.last;
      cells = [
        for (final week in weeks)
          [
            for (final day in week.days)
              day.isFuture
                  ? (color: p.gridEmpty, glow: null)
                  : switch (compareDay(day.date, theirs: theirs, mine: mine)) {
                      CompareDay.sabay => (color: p.glow2, glow: p.gridGlow),
                      CompareDay.theirs => (color: their, glow: null),
                      CompareDay.mine => (color: my, glow: null),
                      CompareDay.none => (color: p.gridEmpty, glow: null),
                    },
          ],
      ];
      semantics = l10n.friendCompareSemantics(
        name,
        sabayDays(theirs: theirs, mine: mine, today: today),
      );
      legend = Wrap(
        alignment: WrapAlignment.center,
        spacing: Spacing.md,
        runSpacing: Spacing.xs,
        children: [
          _LegendItem(color: p.glow2, label: l10n.friendLegendSabay),
          _LegendItem(color: their, label: name),
          _LegendItem(color: my, label: l10n.friendLegendYou),
        ],
      );
    }

    const stride = _cellSize + GridMetrics.cellGap;
    final size = Size(
      cells.length * stride - GridMetrics.cellGap,
      GridMetrics.daysPerWeek * stride - GridMetrics.cellGap,
    );
    Widget grid = Semantics(
      container: true,
      label: semantics,
      child: ExcludeSemantics(
        child: Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: RepaintBoundary(
              child: CustomPaint(
                size: size,
                painter: _FriendGridPainter(cells),
              ),
            ),
          ),
        ),
      ),
    );
    if (!MediaQuery.disableAnimationsOf(context)) {
      grid = TweenAnimationBuilder<double>(
        key: ValueKey(sideBySide),
        tween: Tween(begin: 0, end: 1),
        duration: _fadeIn,
        curve: Curves.easeOut,
        builder: (context, opacity, child) =>
            Opacity(opacity: opacity, child: child),
        child: grid,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        grid,
        if (legend != null) ...[
          const SizedBox(height: Spacing.smd),
          legend,
        ],
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(
              _swatchSize * GridMetrics.cornerRatio,
            ),
          ),
          child: const SizedBox.square(dimension: _swatchSize),
        ),
        const SizedBox(width: Spacing.xs),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelSmall!.copyWith(color: context.palette.inkBody),
        ),
      ],
    );
  }
}

/// Paints [cells] as columns of seven small rounded squares.
class _FriendGridPainter extends CustomPainter {
  _FriendGridPainter(this.cells);

  final List<List<_Cell>> cells;

  @override
  void paint(Canvas canvas, Size size) {
    const stride = _cellSize + GridMetrics.cellGap;
    const radius = Radius.circular(_cellSize * GridMetrics.cornerRatio);
    final paint = Paint();
    for (final (w, week) in cells.indexed) {
      for (final (d, cell) in week.indexed) {
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * stride, d * stride, _cellSize, _cellSize),
          radius,
        );
        if (cell.glow case final glow?) {
          canvas.drawRRect(
            rect.inflate(1),
            Paint()
              ..color = glow
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
          );
        }
        canvas.drawRRect(rect, paint..color = cell.color);
      }
    }
  }

  @override
  bool shouldRepaint(_FriendGridPainter oldDelegate) =>
      oldDelegate.cells != cells;
}

/// "Bea has shown up 61 days in a row." / the sabay days.
class _Sentence extends ConsumerWidget {
  const _Sentence({required this.view, required this.sideBySide});

  final FriendView view;
  final bool sideBySide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final today = ref.watch(todayProvider);
    final name = firstNameOf(view.profile);
    final text = sideBySide
        ? l10n.friendSabaySentence(
            name,
            sabayDays(
              theirs: view.grid.litDays.toSet(),
              mine: ref.watch(myFriendGridDaysProvider).value ?? const {},
              today: today,
            ),
          )
        : l10n.friendStreakSentence(name, view.grid.currentStreakOn(today));
    return Text(text, style: context.bakasText.yearSentence);
  }
}

/// A shared habit: color dot, name and its streak.
class _HabitCard extends StatelessWidget {
  const _HabitCard({required this.habit, required this.streak});

  final SharedHabit habit;
  final int streak;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.smd,
          vertical: Spacing.smd,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorFromHex(habit.color, fallback: p.accent),
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                  child: const SizedBox.square(dimension: _dotSize),
                ),
                const SizedBox(width: Spacing.sm),
                Expanded(
                  child: Text(
                    habit.name,
                    style: textTheme.labelLarge!.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w600,
                      fontVariations: const [FontVariation.weight(600)],
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              context.l10n.friendHabitDays(streak),
              style: textTheme.labelMedium!.mono.copyWith(color: p.inkBody),
            ),
          ],
        ),
      ),
    );
  }
}

/// The profile didn't load: why, and Try again.
class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.xl,
        Spacing.lg,
        Spacing.lg,
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: context.palette.inkBody),
          ),
          const SizedBox(height: Spacing.md),
          BakasButton(
            label: context.l10n.friendTryAgain,
            onPressed: onRetry,
            variant: BakasButtonVariant.secondary,
            size: BakasButtonSize.medium,
            expand: false,
          ),
        ],
      ),
    );
  }
}

/// Nobody has this username.
class _NotFound extends StatelessWidget {
  const _NotFound({required this.username, required this.onBack});

  final String username;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.xl),
      child: EmptyState(
        title: l10n.friendNotFoundTitle(username),
        message: l10n.friendNotFoundMessage,
        actions: [
          BakasButton(
            label: l10n.friendBack,
            onPressed: onBack,
            variant: BakasButtonVariant.secondary,
          ),
        ],
      ),
    );
  }
}
