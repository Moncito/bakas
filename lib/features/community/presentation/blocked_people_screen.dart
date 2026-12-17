import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/sync/sync_engine.dart' show isOfflineError;
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/presentation/moderation_sheets.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/profile_square.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const double _squareSize = 32;
const double _squareRadius = 10;

/// Settings › Blocked people (PROJECT_PLAN §6.2): everyone the user
/// blocked, the latest first, each with Unblock. No artboard: the
/// Settings / FindFriends style. Online only.
class BlockedPeopleScreen extends ConsumerWidget {
  const BlockedPeopleScreen({super.key});

  Future<void> _unblock(
    BuildContext context,
    WidgetRef ref,
    PublicProfile person,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    unawaited(HapticFeedback.lightImpact());
    try {
      await ref.read(blockedPeopleProvider.notifier).unblock(person);
    } on Object catch (error) {
      showMessage(messenger, actionFailedMessage(l10n, error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(blockedPeopleProvider);

    final Widget body;
    if (async.hasValue && !async.hasError) {
      final people = async.requireValue;
      body = people.isEmpty
          ? _Message(l10n.blockedEmpty)
          : Column(
              children: [
                for (final person in people)
                  _BlockedRow(
                    key: ValueKey(person.userId),
                    profile: person,
                    onUnblock: () => unawaited(_unblock(context, ref, person)),
                  ),
              ],
            );
    } else if (async.hasError && !async.isLoading) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Message(
            isOfflineError(async.error!)
                ? l10n.blockedOffline
                : l10n.blockedLoadFailed,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
            child: BakasButton(
              label: l10n.blockedTryAgain,
              variant: BakasButtonVariant.secondary,
              size: BakasButtonSize.medium,
              expand: false,
              onPressed: () => ref.invalidate(blockedPeopleProvider),
            ),
          ),
        ],
      );
    } else {
      body = Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Center(
          child: SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: context.palette.inkSecondary,
              semanticsLabel: l10n.blockedLoading,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.sm,
            Spacing.md,
            Spacing.lg,
          ),
          children: [
            Row(
              children: [
                BakasIconButton(
                  icon: Icons.chevron_left_rounded,
                  semanticLabel: l10n.blockedBack,
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.goNamed(AppRoute.settings.name),
                ),
                const SizedBox(width: Spacing.smd),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.blockedTitle,
                      style: context.bakasText.pageTitle,
                      textScaler: headlineTextScaler(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            body,
          ],
        ),
      ),
    );
  }
}

/// A line in place of the list (nobody blocked, offline, …).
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

/// One blocked person: their square, name, `@username` and Unblock.
class _BlockedRow extends StatelessWidget {
  const _BlockedRow({
    required this.profile,
    required this.onUnblock,
    super.key,
  });

  final PublicProfile profile;
  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final handle = '@${profile.username}';
    return Padding(
      padding: const EdgeInsets.all(Spacing.sm),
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
                Text(
                  profile.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w600,
                    fontVariations: const [FontVariation.weight(600)],
                  ),
                ),
                if (profile.name != handle) ...[
                  const SizedBox(height: 2),
                  Text(
                    handle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium!.mono.copyWith(
                      color: p.inkBody,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: Spacing.sm),
          Semantics(
            container: true,
            button: true,
            label: l10n.blockedUnblockSemantics(profile.name),
            onTap: onUnblock,
            excludeSemantics: true,
            child: BakasButton(
              label: l10n.blockedUnblock,
              variant: BakasButtonVariant.secondary,
              size: BakasButtonSize.medium,
              expand: false,
              onPressed: onUnblock,
            ),
          ),
        ],
      ),
    );
  }
}
