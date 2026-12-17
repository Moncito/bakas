import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/sync/sync_engine.dart' show isOfflineError;
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/hex_color.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/friend_compare.dart';
import 'package:bakas/features/community/presentation/moderation_sheets.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/empty_state.dart';
import 'package:bakas/shared/widgets/profile_square.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// One little grid on EmptyFeed (prototype: 4 × 4 squares of 16 px).
const double _previewCell = 16;
const double _previewGap = 5;
const int _previewColumns = 4;
const int _previewCells = 16;

/// The cell both little grids light up: the shared day.
const int _sharedDay = 10;

/// A post card (prototype Feed): 14 px inside, photo corners 14 px.
const double _cardPadding = 14;
const double _photoRadius = 14;

/// The author's avatar: 40 px, 13 px corners, initial at 20 px.
const double _avatarSize = 40;
const double _avatarRadius = 13;
const double _avatarInitialSize = 20;

/// The author's name (prototype: 14 px).
const double _nameSize = 14;

/// The habit's last two weeks under the photo: 11 px squares, 3 px apart.
const double _stripCell = 11;
const double _stripRadius = 3;
const double _stripGap = 3;

/// The groove button: a 40 px pill with a 10 px dot.
const double _grooveHeight = 40;
const double _grooveDot = 10;
const double _grooveDotRadius = 3;

/// The Friends tab (v1 prototype Feed and EmptyFeed): friends' shared
/// check-in photos, newest first, each with a groove; EmptyFeed when there
/// are none.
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
    final async = ref.watch(feedProvider);
    final controller = ref.read(feedProvider.notifier);
    final Widget body;
    var findFriends = false;

    if (async.hasValue && !async.hasError) {
      final page = async.requireValue;
      if (page.posts.isEmpty) {
        body = _EmptyFeed(
          message: page.followsAnyone
              ? l10n.feedNoPostsBody
              : l10n.feedEmptyBody,
          onRefresh: controller.refresh,
        );
      } else {
        findFriends = true;
        body = _PostList(posts: page.posts, onRefresh: controller.refresh);
      }
    } else if (async.hasError && !async.isLoading) {
      body = _LoadError(
        message: isOfflineError(async.error!)
            ? l10n.feedOffline
            : l10n.feedLoadFailed,
        onRetry: () => unawaited(controller.refresh()),
      );
    } else {
      // Loading: quiet, just the title.
      body = const SizedBox.shrink();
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
            Expanded(child: body),
          ],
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
        itemBuilder: (context, i) =>
            _PostCard(key: ValueKey(posts[i].id), post: posts[i]),
      ),
    );
  }
}

/// One post: who and when (and ⋯), the photo, the habit's last two weeks
/// and the groove button.
class _PostCard extends ConsumerWidget {
  const _PostCard({required this.post, super.key});

  final FeedPost post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surfaceRaised,
        border: Border.all(color: p.border),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(_cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: _Author(post: post)),
                _MoreButton(
                  onPressed: () => unawaited(_openMore(context, ref, post)),
                ),
              ],
            ),
            const SizedBox(height: Spacing.smd),
            _Photo(post: post),
            const SizedBox(height: Spacing.smd),
            // The groove button goes under the strip when they don't fit
            // side by side (large text).
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Spacing.sm,
              runSpacing: Spacing.xs,
              children: [
                _Strip(post: post),
                _GrooveButton(
                  grooved: post.grooved,
                  count: post.grooveCount,
                  onPressed: () {
                    unawaited(HapticFeedback.lightImpact());
                    // A failure puts the post back as it was.
                    ref.read(feedProvider.notifier).toggleGroove(post).ignore();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The card's ⋯: Hide this post, Report or Block (PROJECT_PLAN §6.2). Each
/// takes the post (or all the author's posts) out of the feed at once; a
/// failure puts them back and says so in a snackbar.
Future<void> _openMore(
  BuildContext context,
  WidgetRef ref,
  FeedPost post,
) async {
  // The card is gone once its post leaves the feed: take what's needed now.
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final controller = ref.read(feedProvider.notifier);
  unawaited(HapticFeedback.selectionClick());
  final action = await showPostActions(context, post.author);
  if (action == null || !context.mounted) return;
  try {
    switch (action) {
      case PostAction.hide:
        await controller.hide(post);
      case PostAction.report:
        final reason = await showReportReasons(context);
        if (reason == null) return;
        await controller.report(post, reason);
        showMessage(messenger, l10n.reportThanks);
      case PostAction.block:
        if (!await confirmBlock(context, post.author)) return;
        final name = firstNameOf(post.author);
        await controller.block(post.author);
        showMessage(messenger, l10n.blockDone(name));
    }
  } on Object catch (error) {
    showMessage(messenger, actionFailedMessage(l10n, error));
  }
}

/// "More options: report or block": a quiet 44 px ⋯ at the card header's
/// right (prototype Feed).
class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: context.l10n.feedMoreOptions,
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: ControlSizes.touch,
            child: Icon(
              Icons.more_horiz_rounded,
              size: 18,
              color: context.palette.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// The author's avatar, name and "GYM · DAY 61 · 2H AGO"; opens their
/// profile.
class _Author extends ConsumerWidget {
  const _Author({required this.post});

  final FeedPost post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final author = post.author;
    final now = ref.watch(clockProvider)();
    final meta = l10n.feedPostMeta(
      post.habit.name.toUpperCase(),
      post.streakDay,
      _ageLabel(context, post.createdAt, now),
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            unawaited(
              context.pushNamed(
                AppRoute.friendProfile.name,
                pathParameters: {RouteParams.username: author.username},
              ),
            );
          },
          borderRadius: BorderRadius.circular(Radii.smd),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ControlSizes.touch),
            child: Row(
              children: [
                _Avatar(profile: author),
                const SizedBox(width: Spacing.smd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        author.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall!.copyWith(
                          fontSize: _nameSize,
                          color: p.ink,
                        ),
                      ),
                      Text(
                        meta,
                        style: textTheme.labelSmall!.mono.copyWith(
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
    );
  }
}

/// "JUST NOW", "5M AGO", "2H AGO", "3D AGO", then the date ("DEC 5").
String _ageLabel(BuildContext context, DateTime createdAt, DateTime now) {
  final l10n = context.l10n;
  final age = feedAge(createdAt, now);
  return switch (age.unit) {
    FeedAgeUnit.justNow => l10n.feedJustNow,
    FeedAgeUnit.minutes => l10n.feedMinutesAgo(age.value),
    FeedAgeUnit.hours => l10n.feedHoursAgo(age.value),
    FeedAgeUnit.days => l10n.feedDaysAgo(age.value),
    FeedAgeUnit.date => DateFormat(
      'MMM d',
      l10n.localeName,
    ).format(createdAt.toLocal()).toUpperCase(),
  };
}

/// A rounded square in a pastel of the author's light, with their initial.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.profile});

  final PublicProfile profile;

  @override
  Widget build(BuildContext context) {
    final colors = squareLightColors(profile.squareLight);
    final name = profile.displayName?.trim();
    final initial = (name == null || name.isEmpty ? profile.username : name)
        .characters
        .first
        .toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: _avatarSize,
        height: _avatarSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.first,
          borderRadius: BorderRadius.circular(_avatarRadius),
        ),
        child: Text(
          initial,
          textScaler: TextScaler.noScaling,
          style: Theme.of(context).textTheme.titleLarge!.serif.copyWith(
            fontSize: _avatarInitialSize,
            height: 1,
            color: colors.last,
          ),
        ),
      ),
    );
  }
}

/// The shared photo, 4:3; a quiet block while it loads or when it can't.
class _Photo extends StatelessWidget {
  const _Photo({required this.post});

  final FeedPost post;

  @override
  Widget build(BuildContext context) {
    final url = post.photoUrl;
    const placeholder = _PhotoPlaceholder();
    return Semantics(
      image: true,
      label: context.l10n.feedPhotoSemantics(
        firstNameOf(post.author),
        post.habit.name,
      ),
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_photoRadius),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: url == null
                ? placeholder
                : CachedNetworkImage(
                    imageUrl: url,
                    // Signed URLs change; the photo doesn't.
                    cacheKey: post.photoPath,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => placeholder,
                    errorWidget: (_, _, _) => placeholder,
                  ),
          ),
        ),
      ),
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ColoredBox(
      color: p.surface,
      child: Center(
        child: Icon(
          Icons.image_outlined,
          size: Spacing.xl,
          color: p.inkTertiary,
        ),
      ),
    );
  }
}

/// The habit's last [feedStripDays] days, ending on the post's day.
/// Decorative.
class _Strip extends StatelessWidget {
  const _Strip({required this.post});

  final FeedPost post;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lit = colorFromHex(post.habit.color, fallback: p.accent);
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, done) in post.strip.indexed) ...[
            if (i > 0) const SizedBox(width: _stripGap),
            Container(
              width: _stripCell,
              height: _stripCell,
              decoration: BoxDecoration(
                color: done ? lit : p.gridEmpty,
                borderRadius: BorderRadius.circular(_stripRadius),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Groove · 12": outlined with a coral dot; filled ink with an amber dot
/// once grooved. A toggle for screen readers, its count as the value.
class _GrooveButton extends StatelessWidget {
  const _GrooveButton({
    required this.grooved,
    required this.count,
    required this.onPressed,
  });

  final bool grooved;
  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final shape = StadiumBorder(
      side: BorderSide(color: grooved ? p.ink : p.border),
    );
    return Semantics(
      container: true,
      button: true,
      toggled: grooved,
      label: l10n.feedGroove,
      value: '$count',
      onTap: onPressed,
      excludeSemantics: true,
      // The pill is 40 px; the touch target is 44.
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: ControlSizes.touch),
        child: Center(
          widthFactor: 1,
          child: Material(
            color: grooved ? p.ink : p.surfaceRaised,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              customBorder: shape,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _grooveHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: _cardPadding,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: _grooveDot,
                        height: _grooveDot,
                        decoration: BoxDecoration(
                          color: grooved ? p.glow2 : p.accent,
                          borderRadius: BorderRadius.circular(
                            _grooveDotRadius,
                          ),
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      Flexible(
                        child: Text(
                          l10n.feedGrooveCount(count),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge!
                              .copyWith(
                                color: grooved ? p.background : p.ink,
                                fontWeight: FontWeight.w600,
                                fontVariations: const [
                                  FontVariation.weight(600),
                                ],
                                letterSpacing: 0,
                              ),
                        ),
                      ),
                    ],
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

/// The feed didn't load: why, and Try again.
class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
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
            label: context.l10n.feedTryAgain,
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
