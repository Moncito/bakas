import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/sync/sync_engine.dart' show isOfflineError;
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/community/data/communities_providers.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:bakas/features/community/presentation/community_widgets.dart';
import 'package:bakas/features/community/presentation/load_error.dart';
import 'package:bakas/features/community/presentation/moderation_sheets.dart';
import 'package:bakas/features/community/presentation/post_card.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The ghost grid on EmptyCommunity (prototype: 7 × 3 squares of 18 px,
/// 5 px apart, 5 px corners; the 18th dashed, waiting for a share).
const double _ghostCell = 18;
const double _ghostGap = 5;
const double _ghostRadius = 5;
const int _ghostColumns = 7;
const int _ghostCells = 21;
const int _ghostWaiting = 17;
const double _dashWidth = 1.5;
const double _dash = 3;

/// One community (v1.1 prototype CommunityDetail and EmptyCommunity): its
/// square, name, members and kind of habit, what it's about and Join /
/// Joined, then the check-in photos its members shared, as in the feed
/// (groove, ⋯ hide, report or block). Only members see posts, so for
/// anyone else, and for a member until someone shares, it's
/// EmptyCommunity. Online only, like the feed; pull to refresh.
class CommunityScreen extends ConsumerWidget {
  const CommunityScreen({required this.slug, super.key});

  /// The community's address.
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final provider = communityProvider(slug);
    final async = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    void leave() =>
        context.canPop() ? context.pop() : context.goNamed(AppRoute.feed.name);

    final List<Widget> body;
    if (async.hasValue && !async.hasError) {
      final page = async.value;
      if (page == null) {
        body = [
          Padding(
            padding: const EdgeInsets.only(top: Spacing.xl),
            child: EmptyState(
              title: l10n.communityNotFoundTitle,
              message: l10n.communityNotFoundMessage,
              actions: [
                BakasButton(
                  label: l10n.communityBack,
                  onPressed: leave,
                  variant: BakasButtonVariant.secondary,
                ),
              ],
            ),
          ),
        ];
      } else {
        final community = page.community;
        body = [
          _Header(
            community: community,
            onToggle: () => unawaited(_toggle(context, ref, community)),
          ),
          if (page.posts.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: Spacing.xxl),
              child: EmptyState(
                illustration: const _GhostGrid(),
                title: l10n.communityEmptyTitle,
                message: community.joined
                    ? l10n.communityEmptyJoined(community.name)
                    : l10n.communityEmptyNotJoined,
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.md,
                Spacing.md,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, post) in page.posts.indexed) ...[
                    if (i > 0) const SizedBox(height: Spacing.smd),
                    PostCard(
                      key: ValueKey(post.id),
                      post: post,
                      actions: (ref) => ref.read(provider.notifier),
                    ),
                  ],
                ],
              ),
            ),
        ];
      }
    } else if (async.hasError && !async.isLoading) {
      body = [
        LoadError(
          message: isOfflineError(async.error!)
              ? l10n.communityOffline
              : l10n.communityLoadFailed,
          onRetry: () => unawaited(controller.refresh()),
        ),
      ];
    } else {
      // Loading: quiet, just the back button.
      body = const [];
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: controller.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: Spacing.lg),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.smd,
                  Spacing.sm,
                  Spacing.smd,
                  0,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: BakasIconButton(
                    icon: Icons.chevron_left_rounded,
                    semanticLabel: l10n.communityBack,
                    onPressed: leave,
                  ),
                ),
              ),
              ...body,
            ],
          ),
        ),
      ),
    );
  }

  /// Joins or leaves: at once on screen, then on the server; a failure
  /// puts it back and says so in a snackbar.
  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    Community community,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    unawaited(HapticFeedback.selectionClick());
    try {
      await ref
          .read(communityProvider(slug).notifier)
          .setJoined(join: !community.joined);
    } on Object catch (error) {
      showMessage(messenger, actionFailedMessage(l10n, error));
    }
  }
}

/// The square, name, "1,204 MEMBERS · GYM", what it's about and Join /
/// Joined.
class _Header extends StatelessWidget {
  const _Header({required this.community, required this.onToggle});

  final Community community;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.xs,
        Spacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CommunitySquare.large(community: community),
              const SizedBox(width: Spacing.smd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        community.name,
                        style: context.bakasText.sheetTitle,
                        textScaler: headlineTextScaler(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      communityMeta(context, community),
                      style: textTheme.labelSmall!.mono.copyWith(
                        color: p.inkBody,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (community.description.isNotEmpty) ...[
            const SizedBox(height: Spacing.smd),
            Text(
              community.description,
              style: textTheme.bodyMedium!.copyWith(color: p.inkBody),
            ),
          ],
          const SizedBox(height: Spacing.smd),
          JoinButton(
            joined: community.joined,
            onPressed: onToggle,
            check: true,
            expand: true,
          ),
        ],
      ),
    );
  }
}

/// Faint squares with one dashed, waiting for the first share (prototype
/// EmptyCommunity). Decorative.
class _GhostGrid extends StatelessWidget {
  const _GhostGrid();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ExcludeSemantics(
      child: SizedBox(
        width: _ghostColumns * _ghostCell + (_ghostColumns - 1) * _ghostGap,
        child: Wrap(
          spacing: _ghostGap,
          runSpacing: _ghostGap,
          children: [
            for (var i = 0; i < _ghostCells; i++)
              if (i == _ghostWaiting)
                CustomPaint(
                  size: const Size.square(_ghostCell),
                  painter: _DashedSquarePainter(
                    color: HabitColor.blue.color,
                    fill: p.background,
                  ),
                )
              else
                Container(
                  width: _ghostCell,
                  height: _ghostCell,
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(_ghostRadius),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// A rounded square with a dashed [color] edge over [fill].
class _DashedSquarePainter extends CustomPainter {
  const _DashedSquarePainter({required this.color, required this.fill});

  final Color color;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(_dashWidth / 2),
      const Radius.circular(_ghostRadius),
    );
    canvas.drawRRect(rect, Paint()..color = fill);
    final edge = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _dashWidth;
    for (final metric in (Path()..addRRect(rect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 2 * _dash) {
        canvas.drawPath(metric.extractPath(d, d + _dash), edge);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedSquarePainter old) =>
      old.color != color || old.fill != fill;
}
