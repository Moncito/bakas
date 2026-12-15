import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/bakas_text_field.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/profile_square.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// How long typing pauses before FindFriends searches.
const Duration findFriendsDebounce = Duration(milliseconds: 300);

const double _squareSize = 32;
const double _squareRadius = 10;

/// Find friends by username (from EmptyFeed's "Find by username"). No
/// artboard: a simple search in the Settings / DeleteAccount style, with
/// one row per person that opens their FriendProfile. Online only.
class FindFriendsScreen extends ConsumerStatefulWidget {
  const FindFriendsScreen({super.key});

  @override
  ConsumerState<FindFriendsScreen> createState() => _FindFriendsScreenState();
}

class _FindFriendsScreenState extends ConsumerState<FindFriendsScreen> {
  final _field = TextEditingController();
  Timer? _debounce;

  /// What is searched: the typed username once typing pauses.
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    final query = usernameQuery(text);
    if (query.isEmpty) {
      setState(() => _query = '');
      return;
    }
    // Rebuild now so the spinner shows while typing pauses.
    setState(() {});
    _debounce = Timer(findFriendsDebounce, () {
      if (mounted) setState(() => _query = query);
    });
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.goNamed(AppRoute.feed.name);

  void _open(PublicProfile profile) {
    unawaited(HapticFeedback.selectionClick());
    unawaited(
      context.pushNamed(
        AppRoute.friendProfile.name,
        pathParameters: {RouteParams.username: profile.username},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final typed = usernameQuery(_field.text);
    final waiting = typed.isNotEmpty && typed != _query;
    final results = ref.watch(userSearchProvider(_query));

    final Widget body;
    if (typed.isEmpty) {
      body = _Message(l10n.findFriendsPrompt);
    } else if (waiting) {
      body = const _Searching();
    } else if (results.hasError && !results.hasValue) {
      body = _Message(
        isOfflineError(results.error!)
            ? l10n.findFriendsOffline
            : l10n.findFriendsFailed,
      );
    } else if (results.value case final people?) {
      body = people.isEmpty
          ? _Message(l10n.findFriendsNoResults)
          : Column(
              children: [
                for (final person in people)
                  _PersonRow(profile: person, onTap: () => _open(person)),
              ],
            );
    } else {
      body = const _Searching();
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
                  semanticLabel: l10n.findFriendsBack,
                  onPressed: _leave,
                ),
                const SizedBox(width: Spacing.smd),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.findFriendsTitle,
                      style: context.bakasText.pageTitle,
                      textScaler: headlineTextScaler(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            BakasTextField(
              controller: _field,
              hint: l10n.findFriendsHint,
              semanticLabel: l10n.findFriendsFieldLabel,
              style: textTheme.bodyLarge!.mono,
              autofocus: true,
              autocorrect: false,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
            ),
            const SizedBox(height: Spacing.smd),
            body,
          ],
        ),
      ),
    );
  }
}

/// A line in place of results (the hint, no one found, offline, …).
class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: Spacing.sm,
      vertical: Spacing.sm,
    ),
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

class _Searching extends StatelessWidget {
  const _Searching();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Spacing.md),
    child: Center(
      child: SizedBox.square(
        dimension: 18,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: context.palette.inkSecondary,
          semanticsLabel: context.l10n.findFriendsSearching,
        ),
      ),
    ),
  );
}

/// One person found: their square, name and `@username`.
class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.profile, required this.onTap});

  final PublicProfile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final handle = '@${profile.username}';
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Radii.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ControlSizes.medium),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.sm,
                vertical: Spacing.sm,
              ),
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
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: p.inkTertiary,
                    ),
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
