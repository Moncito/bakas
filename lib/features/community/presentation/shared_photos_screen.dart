import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/sync/sync_engine.dart' show isOfflineError;
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/presentation/moderation_sheets.dart';
import 'package:bakas/features/community/presentation/stop_sharing_sheet.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

const double _thumbSize = 56;
const double _thumbRadius = 12;

/// Settings › Photos you've shared (PROJECT_PLAN §5.1): every photo friends
/// can still see, the latest first, each with Stop. It also reaches photos
/// shared from an earlier phone. No artboard: the Blocked people style.
/// Online only.
class SharedPhotosScreen extends ConsumerWidget {
  const SharedPhotosScreen({super.key});

  Future<void> _stop(
    BuildContext context,
    WidgetRef ref,
    SharedPost post,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(mySharedPhotosProvider.notifier);
    if (!await confirmStopSharing(context)) return;
    final result = await controller.stop(post);
    showMessage(messenger, stopSharingMessage(l10n, result));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(mySharedPhotosProvider);
    final posts = async.hasError ? null : async.value;

    final Widget? message;
    if (posts != null) {
      message = posts.isEmpty ? _Message(l10n.sharedPhotosEmpty) : null;
    } else if (async.hasError && !async.isLoading) {
      message = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Message(
            isOfflineError(async.error!)
                ? l10n.sharedPhotosOffline
                : l10n.sharedPhotosLoadFailed,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
            child: BakasButton(
              label: l10n.sharedPhotosTryAgain,
              variant: BakasButtonVariant.secondary,
              size: BakasButtonSize.medium,
              expand: false,
              onPressed: () => ref.invalidate(mySharedPhotosProvider),
            ),
          ),
        ],
      );
    } else {
      message = Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Center(
          child: SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: context.palette.inkSecondary,
              semanticsLabel: l10n.sharedPhotosLoading,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.sm,
            Spacing.md,
            Spacing.lg,
          ),
          itemCount: 1 + (posts?.length ?? 0),
          itemBuilder: (context, i) {
            if (i > 0) {
              final post = posts![i - 1];
              return _SharedRow(
                key: ValueKey(post.id),
                post: post,
                onStop: () => unawaited(_stop(context, ref, post)),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [const _Header(), ?message],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.md),
      child: Row(
        children: [
          BakasIconButton(
            icon: Icons.chevron_left_rounded,
            semanticLabel: l10n.sharedPhotosBack,
            onPressed: () => context.canPop()
                ? context.pop()
                : context.goNamed(AppRoute.settings.name),
          ),
          const SizedBox(width: Spacing.smd),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                l10n.sharedPhotosTitle,
                style: context.bakasText.pageTitle,
                textScaler: headlineTextScaler(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A line in place of the list (nothing shared, offline, …).
class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Spacing.sm),
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium!.copyWith(color: context.palette.inkBody),
      ),
    ),
  );
}

/// One shared photo: a small picture, its habit, the day and Stop.
class _SharedRow extends StatelessWidget {
  const _SharedRow({required this.post, required this.onStop, super.key});

  final SharedPost post;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final day = DateFormat.yMMMd(
      l10n.localeName,
    ).format(post.date.toDateTime());
    final placeholder = ColoredBox(
      color: p.surface,
      child: Icon(Icons.image_outlined, size: 20, color: p.inkSecondary),
    );
    return Padding(
      padding: const EdgeInsets.all(Spacing.sm),
      child: Row(
        children: [
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_thumbRadius),
              child: SizedBox.square(
                dimension: _thumbSize,
                child: post.photoUrl == null
                    ? placeholder
                    : CachedNetworkImage(
                        imageUrl: post.photoUrl!,
                        cacheKey: post.photoKey,
                        fit: BoxFit.cover,
                        memCacheWidth:
                            (_thumbSize *
                                    2 *
                                    MediaQuery.devicePixelRatioOf(context))
                                .round(),
                        placeholder: (_, _) => placeholder,
                        errorWidget: (_, _, _) => placeholder,
                      ),
              ),
            ),
          ),
          const SizedBox(width: Spacing.smd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  post.habitName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w600,
                    fontVariations: const [FontVariation.weight(600)],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  day,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium!.mono.copyWith(
                    color: p.inkBody,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: Spacing.sm),
          Semantics(
            container: true,
            button: true,
            label: l10n.sharedPhotosStopSemantics(post.habitName, day),
            onTap: onStop,
            excludeSemantics: true,
            child: BakasButton(
              label: l10n.sharedPhotosStop,
              variant: BakasButtonVariant.secondary,
              size: BakasButtonSize.medium,
              expand: false,
              onPressed: onStop,
            ),
          ),
        ],
      ),
    );
  }
}
