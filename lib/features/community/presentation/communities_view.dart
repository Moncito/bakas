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
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// A community row (prototype Communities): at least 68 px, 14 px inside.
const double _rowMinHeight = 68;
const double _rowPadding = 14;

/// Friends › Communities (v1.1 prototype Communities): the communities the
/// user joined, each opening its page, then the others to find, each with
/// Join. Online only, like the feed: offline it says so, with Try again.
///
/// A community joined from "Find more" stays there (now "Joined") until
/// the list reloads, so the row doesn't jump away from the finger.
class CommunitiesView extends ConsumerStatefulWidget {
  const CommunitiesView({super.key});

  @override
  ConsumerState<CommunitiesView> createState() => _CommunitiesViewState();
}

class _CommunitiesViewState extends ConsumerState<CommunitiesView> {
  /// Communities joined from "Find more" since the list loaded.
  final Set<String> _joinedHere = {};

  Future<void> _refresh() async {
    await ref.read(communitiesProvider.notifier).refresh();
    if (mounted) setState(_joinedHere.clear);
  }

  Future<void> _toggle(Community community) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final join = !community.joined;
    unawaited(HapticFeedback.selectionClick());
    if (join) setState(() => _joinedHere.add(community.id));
    try {
      await ref
          .read(communitiesProvider.notifier)
          .setJoined(community, join: join);
    } on Object catch (error) {
      showMessage(messenger, actionFailedMessage(l10n, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(communitiesProvider);

    if (async.hasError && !async.isLoading) {
      return LoadError(
        message: isOfflineError(async.error!)
            ? l10n.communitiesOffline
            : l10n.communitiesLoadFailed,
        onRetry: () => unawaited(_refresh()),
      );
    }
    if (!async.hasValue) {
      // Loading: quiet, like the feed.
      return const SizedBox.shrink();
    }

    final communities = async.requireValue;
    final yours = [
      for (final c in communities)
        if (c.joined && !_joinedHere.contains(c.id)) c,
    ];
    final more = [
      for (final c in communities)
        if (!c.joined || _joinedHere.contains(c.id)) c,
    ];

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          Spacing.md,
          Spacing.mlg,
          Spacing.md,
          Spacing.lg,
        ),
        children: [
          if (yours.isNotEmpty) ...[
            _SectionLabel(l10n.communitiesYours),
            _RowGroup(
              children: [
                for (final c in yours)
                  _CommunityRow(key: ValueKey(c.id), community: c),
              ],
            ),
            const SizedBox(height: Spacing.lg),
          ],
          if (more.isNotEmpty) ...[
            _SectionLabel(l10n.communitiesFindMore),
            _RowGroup(
              children: [
                for (final c in more)
                  _CommunityRow(
                    key: ValueKey(c.id),
                    community: c,
                    onToggle: () => unawaited(_toggle(c)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// "YOUR COMMUNITIES", "FIND MORE": mono capitals over a group.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.sm,
        0,
        Spacing.sm,
        Spacing.smd,
      ),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelSmall!.mono.copyWith(
            color: context.palette.inkBody,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}

/// A raised card holding rows, a hairline between them.
class _RowGroup extends StatelessWidget {
  const _RowGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surfaceRaised,
        border: Border.all(color: p.border),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: p.surface),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// A community: its square, name and "1,204 MEMBERS · GYM"; opens its
/// page. With [onToggle] (Find more), Join / Joined at the end; without
/// (joined), a chevron.
class _CommunityRow extends StatelessWidget {
  const _CommunityRow({required this.community, this.onToggle, super.key});

  final Community community;
  final VoidCallback? onToggle;

  void _open(BuildContext context) {
    unawaited(HapticFeedback.selectionClick());
    unawaited(
      context.pushNamed(
        AppRoute.community.name,
        pathParameters: {RouteParams.slug: community.slug},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final identity = Row(
      children: [
        CommunitySquare(community: community),
        const SizedBox(width: Spacing.smd),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                community.name,
                style: textTheme.titleSmall!.copyWith(color: p.ink),
              ),
              const SizedBox(height: 2),
              Text(
                communityMeta(context, community),
                style: textTheme.labelSmall!.mono.copyWith(color: p.inkBody),
              ),
            ],
          ),
        ),
      ],
    );

    final toggle = onToggle;
    if (toggle == null) {
      return MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: () => _open(context),
            child: _RowPadding(
              child: Row(
                children: [
                  Expanded(child: identity),
                  const SizedBox(width: Spacing.sm),
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: p.inkBody,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return _RowPadding(
      child: Row(
        children: [
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                button: true,
                child: InkWell(
                  onTap: () => _open(context),
                  borderRadius: BorderRadius.circular(Radii.smd),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: ControlSizes.touch,
                    ),
                    child: identity,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: Spacing.smd),
          JoinButton(
            joined: community.joined,
            semanticLabel: community.joined
                ? l10n.communityLeaveNamed(community.name)
                : l10n.communityJoinNamed(community.name),
            onPressed: toggle,
          ),
        ],
      ),
    );
  }
}

class _RowPadding extends StatelessWidget {
  const _RowPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _rowMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _rowPadding,
          vertical: Spacing.smd,
        ),
        child: child,
      ),
    );
  }
}
