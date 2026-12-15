import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// One little grid on EmptyFeed (prototype: 4 × 4 squares of 16 px).
const double _previewCell = 16;
const double _previewGap = 5;
const int _previewColumns = 4;
const int _previewCells = 16;

/// The cell both little grids light up: the shared day.
const int _sharedDay = 10;

/// The Friends tab (v1 prototype EmptyFeed).
///
/// For now it always shows EmptyFeed: friends' posts arrive with the feed
/// task. The prototype's "Share my invite link" and "Scan QR" wait for the
/// domain (invite links need it), so "Find by username" is the one action.
class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
                Spacing.lg,
                0,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  l10n.feedTitle,
                  style: context.bakasText.screenTitle,
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: Spacing.lg),
                  child: EmptyState(
                    illustration: const _TwoGrids(),
                    title: l10n.feedEmptyTitle,
                    titleEmphasis: l10n.feedEmptyTitleEmphasis,
                    message: l10n.feedEmptyBody,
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
          ],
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
