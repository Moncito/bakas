import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/auth/presentation/auth_messages.dart';
import 'package:bakas/features/memories/data/gallery_import.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Size of a promise's icon tile.
const double _tileSize = 40;

/// "Fill your grid with past days?" (v1 prototype Permissions;
/// PROJECT_PLAN §6.1): what gallery import does, then the system photo
/// picker. Offered once after a check-in, and from Settings and an empty
/// Memories.
///
/// Picked photos land on the days they were taken as memories, never
/// check-ins. Leaving goes back where it came from, else Today.
class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen> {
  bool _importing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Seen once is offered: it won't open by itself again.
    unawaited(markImportOffered(ref));
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.goNamed(AppRoute.home.name);

  Future<void> _choose() async {
    final user = ref.read(signedInUserProvider);
    if (user == null) return;
    final l10n = context.l10n;
    setState(() {
      _importing = true;
      _error = null;
    });
    unawaited(HapticFeedback.lightImpact());
    try {
      final result = await ref.read(galleryImportProvider).run(user.userId);
      if (!mounted) return;
      if (result == null) return; // Picked nothing.
      if (result.photos == 0) {
        setState(() => _error = l10n.importNoneDated);
        return;
      }
      unawaited(HapticFeedback.mediumImpact());
      ref.track(AnalyticsEvent.photosImported, {
        'photos': result.photos,
        'days': result.days,
      });
      _leave();
    } on Object {
      if (mounted) setState(() => _error = l10n.importFailed);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    return Scaffold(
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
                alignment: Alignment.centerLeft,
                child: BakasIconButton(
                  icon: Icons.chevron_left_rounded,
                  semanticLabel: l10n.importBack,
                  onPressed: _importing ? null : _leave,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.md,
                  Spacing.lg,
                  Spacing.md,
                  Spacing.md,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: EmphasizedText(
                            l10n.importTitle,
                            emphasis: l10n.importTitleEmphasis,
                            style: context.bakasText.screenTitle,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.importBody,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium!.copyWith(color: p.inkBody),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Spacing.lg),
                  _Promises(
                    promises: [
                      (
                        icon: Icons.image_outlined,
                        tile: p.accentSoft,
                        color: p.accentInk,
                        title: l10n.importPromisePickTitle,
                        body: l10n.importPromisePickBody,
                      ),
                      (
                        icon: Icons.lock_outline_rounded,
                        tile: p.surface,
                        color: p.ink,
                        title: l10n.importPromisePrivateTitle,
                        body: l10n.importPromisePrivateBody,
                      ),
                      (
                        icon: Icons.grid_view_rounded,
                        tile: p.glow1,
                        color: p.glow4,
                        title: l10n.importPromiseHonestTitle,
                        body: l10n.importPromiseHonestBody,
                      ),
                    ],
                  ),
                  if (_error case final error?)
                    Padding(
                      padding: const EdgeInsets.only(top: Spacing.sm),
                      child: AuthErrorText(error),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.mlg,
                Spacing.sm,
                Spacing.mlg,
                Spacing.md,
              ),
              child: Column(
                children: [
                  BakasButton(
                    label: l10n.importChoose,
                    loading: _importing,
                    onPressed: _importing ? null : _choose,
                  ),
                  const SizedBox(height: Spacing.sm),
                  BakasButton(
                    label: l10n.importLater,
                    variant: BakasButtonVariant.text,
                    onPressed: _importing ? null : _leave,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _Promise = ({
  IconData icon,
  Color tile,
  Color color,
  String title,
  String body,
});

/// The card of what importing means: each promise with its icon tile.
class _Promises extends StatelessWidget {
  const _Promises({required this.promises});

  final List<_Promise> promises;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surfaceRaised,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: p.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: 6,
        ),
        child: Column(
          children: [
            for (final (i, promise) in promises.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: p.surface),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: MergeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox.square(
                        dimension: _tileSize,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: promise.tile,
                            borderRadius: BorderRadius.circular(Radii.smd),
                          ),
                          child: ExcludeSemantics(
                            child: Icon(
                              promise.icon,
                              size: 20,
                              color: promise.color,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              promise.title,
                              style: textTheme.bodyMedium!.copyWith(
                                fontWeight: FontWeight.w600,
                                fontVariations: const [
                                  FontVariation.weight(600),
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              promise.body,
                              style: textTheme.labelMedium!.copyWith(
                                color: p.inkBody,
                                letterSpacing: 0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
