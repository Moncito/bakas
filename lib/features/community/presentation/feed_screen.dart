import 'dart:async';
import 'dart:ui' show SemanticsRole;

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/sync/sync_engine.dart' show isOfflineError;
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/community/data/communities_providers.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/presentation/communities_view.dart';
import 'package:bakas/features/community/presentation/load_error.dart';
import 'package:bakas/features/community/presentation/post_card.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// One little grid on EmptyFeed (prototype: 4 × 4 squares of 16 px).
const double _previewCell = 16;
const double _previewGap = 5;
const int _previewColumns = 4;
const int _previewCells = 16;

/// The cell both little grids light up: the shared day.
const int _sharedDay = 10;

/// Following · Communities (prototype: 14 px semibold).
const double _segmentFontSize = 14;

/// The Friends tab (v1 prototype Feed and EmptyFeed, v1.1 Communities):
/// under the title, a switch between Following — friends' shared check-in
/// photos, newest first, each with a groove; EmptyFeed when there are none
/// — and Communities ([CommunitiesView]). The switch remembers its side
/// while the app runs.
///
/// The prototype's "Share my invite link" and "Scan QR" wait for the
/// domain (invite links need it), so "Find by username" is EmptyFeed's one
/// action. The card's "Save" waits for a design. Its ⋯ hides, reports or
/// blocks (PROJECT_PLAN §6.2).
class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final section = ref.watch(friendsSectionProvider);
    final Widget body;
    // EmptyFeed has its own Find by username: no Find friends over it.
    var findFriends = true;

    if (section == FriendsSection.communities) {
      body = const CommunitiesView();
    } else {
      final async = ref.watch(feedProvider);
      final controller = ref.read(feedProvider.notifier);
      if (async.hasValue && !async.hasError) {
        final page = async.requireValue;
        if (page.posts.isEmpty) {
          findFriends = false;
          body = _EmptyFeed(
            message: page.followsAnyone
                ? l10n.feedNoPostsBody
                : l10n.feedEmptyBody,
            onRefresh: controller.refresh,
          );
        } else {
          body = _PostList(posts: page.posts, onRefresh: controller.refresh);
        }
      } else if (async.hasError && !async.isLoading) {
        findFriends = false;
        body = LoadError(
          message: isOfflineError(async.error!)
              ? l10n.feedOffline
              : l10n.feedLoadFailed,
          onRetry: () => unawaited(controller.refresh()),
        );
      } else {
        // Loading: quiet, just the title.
        findFriends = false;
        body = const SizedBox.shrink();
      }
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.md,
                Spacing.md,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        l10n.feedTitle,
                        style: context.bakasText.screenTitle,
                      ),
                    ),
                  ),
                  if (findFriends)
                    BakasIconButton(
                      icon: Icons.person_add_alt_1_rounded,
                      semanticLabel: l10n.feedFindFriends,
                      onPressed: () =>
                          context.pushNamed(AppRoute.findFriends.name),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.md,
                Spacing.md,
                0,
              ),
              child: _SectionSwitch(
                selected: section,
                onSelected: (value) {
                  if (value == section) return;
                  unawaited(HapticFeedback.selectionClick());
                  ref.read(friendsSectionProvider.notifier).select(value);
                },
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// Following · Communities (prototype Communities): a pill track in the
/// muted surface, the selected side raised. Tabs for screen readers.
class _SectionSwitch extends StatelessWidget {
  const _SectionSwitch({required this.selected, required this.onSelected});

  final FriendsSection selected;
  final ValueChanged<FriendsSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      role: SemanticsRole.tabBar,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(Radii.xl),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.xs),
          child: Row(
            children: [
              for (final (i, (section, label)) in [
                (FriendsSection.following, l10n.friendsFollowing),
                (FriendsSection.communities, l10n.friendsCommunities),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: Spacing.xs),
                Expanded(
                  child: _Segment(
                    label: label,
                    selected: section == selected,
                    onTap: () => onSelected(section),
                  ),
                ),
              ],
            ],
          ),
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
    const shape = StadiumBorder();
    return Semantics(
      role: SemanticsRole.tab,
      container: true,
      selected: selected,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? p.surfaceRaised : p.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ControlSizes.touch),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.sm,
                  vertical: Spacing.xs,
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall!.copyWith(
                    fontSize: _segmentFontSize,
                    color: selected ? p.ink : p.inkBody,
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

/// EmptyFeed: nobody followed yet, or nobody has shared a photo yet
/// ([message] says which). Pull to refresh.
class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed({required this.message, required this.onRefresh});

  final String message;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return LayoutBuilder(
      builder: (context, constraints) => RefreshIndicator(
        onRefresh: onRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: Spacing.lg),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 2 * Spacing.lg).clamp(
                0,
                double.infinity,
              ),
            ),
            child: Center(
              child: EmptyState(
                illustration: const _TwoGrids(),
                title: l10n.feedEmptyTitle,
                titleEmphasis: l10n.feedEmptyTitleEmphasis,
                message: message,
                actions: [
                  BakasButton(
                    label: l10n.feedFindByUsername,
                    icon: Icons.search_rounded,
                    onPressed: () =>
                        context.pushNamed(AppRoute.findFriends.name),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The posts, newest first. Pull to refresh.
class _PostList extends StatelessWidget {
  const _PostList({required this.posts, required this.onRefresh});

  final List<FeedPost> posts;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          Spacing.md,
          Spacing.md,
          Spacing.md,
          Spacing.lg,
        ),
        itemCount: posts.length,
        separatorBuilder: (_, _) => const SizedBox(height: Spacing.smd),
        itemBuilder: (context, i) => PostCard(
          key: ValueKey(posts[i].id),
          post: posts[i],
          actions: (ref) => ref.read(feedProvider.notifier),
        ),
      ),
    );
  }
}

/// Two little grids side by side, one day glowing in both (prototype
/// EmptyFeed). Decorative, with one label for screen readers.
class _TwoGrids extends StatelessWidget {
  const _TwoGrids();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: context.l10n.feedEmptyGridsSemantics,
      child: const ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LittleGrid(color: FriendsPreviewColors.coral, seed: 5),
            SizedBox(width: 10),
            _LittleGrid(color: FriendsPreviewColors.green, seed: 7),
          ],
        ),
      ),
    );
  }
}

class _LittleGrid extends StatelessWidget {
  const _LittleGrid({required this.color, required this.seed});

  final Color color;

  /// Which cells are lit, as in the prototype: cell `i` is lit unless
  /// `i * seed` is a multiple of 3.
  final int seed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget cell(int i) {
      final shared = i == _sharedDay;
      return Container(
        width: _previewCell,
        height: _previewCell,
        decoration: BoxDecoration(
          color: shared
              ? p.glow2
              : (i * seed) % 3 != 0
              ? color
              : p.gridEmpty,
          borderRadius: BorderRadius.circular(Radii.sm),
          boxShadow: shared
              ? [BoxShadow(color: p.gridGlow, blurRadius: 12, spreadRadius: 3)]
              : null,
        ),
      );
    }

    return SizedBox(
      width:
          _previewColumns * _previewCell + (_previewColumns - 1) * _previewGap,
      child: Wrap(
        spacing: _previewGap,
        runSpacing: _previewGap,
        children: [for (var i = 0; i < _previewCells; i++) cell(i)],
      ),
    );
  }
}
