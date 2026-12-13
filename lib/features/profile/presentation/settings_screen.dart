import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/profile/presentation/export_data.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Settings (v1 prototype). For now only its ACCOUNT section: the DATA,
/// REMINDERS & LOOK and PRIVACY rows arrive with their M4 features.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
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
                  semanticLabel: l10n.settingsBack,
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.goNamed(AppRoute.profile.name),
                ),
                const SizedBox(width: Spacing.smd),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.settingsTitle,
                      style: context.bakasText.pageTitle,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            SettingsGroup(
              title: l10n.settingsAccount,
              rows: [
                ExportData(
                  builder: (context, {required busy, required onTap}) =>
                      SettingsRow(
                        label: l10n.settingsExport,
                        busy: busy,
                        onTap: onTap,
                      ),
                ),
                SettingsRow(
                  label: l10n.settingsSignOut,
                  onTap: () => ref.read(authRepositoryProvider).signOut(),
                ),
                SettingsRow(
                  label: l10n.settingsDeleteAccount,
                  color: p.accentInk,
                  bold: true,
                  onTap: () => context.goNamed(AppRoute.deleteAccount.name),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A titled group of [SettingsRow]s on one raised card (prototype Settings).
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({required this.title, required this.rows, super.key});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.labelSmall!.mono.copyWith(color: p.inkBody),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: p.surfaceRaised,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.group),
            side: BorderSide(color: p.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: p.surface),
                row,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One tappable row in a [SettingsGroup].
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.label,
    required this.onTap,
    this.color,
    this.bold = false,
    this.busy = false,
    super.key,
  });

  final String label;

  /// Null while [busy].
  final VoidCallback? onTap;

  /// Shows a small spinner at the end while its action runs.
  final bool busy;

  /// Label color; ink by default, coral for destructive rows.
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final weight = bold ? 600.0 : 500.0;
    return Semantics(
      button: true,
      container: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ControlSizes.medium),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                      color: color ?? context.palette.ink,
                      fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
                      fontVariations: [FontVariation.weight(weight)],
                    ),
                  ),
                ),
                if (busy)
                  SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.palette.inkSecondary,
                      semanticsLabel: context.l10n.exportPreparing,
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
