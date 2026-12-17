import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/sync/sync_engine.dart' show isOfflineError;
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/friend_compare.dart';
import 'package:bakas/features/community/domain/moderation.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_sheet.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// What the feed card's ⋯ sheet offers (PROJECT_PLAN §6.2).
enum PostAction { hide, report, block }

/// The feed card's ⋯ sheet: Hide this post, Report, Block [author]. Null
/// when dismissed.
Future<PostAction?> showPostActions(
  BuildContext context,
  PublicProfile author,
) {
  final l10n = context.l10n;
  return showBakasSheet<PostAction>(
    context: context,
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetOption(
          label: l10n.feedHidePost,
          icon: Icons.visibility_off_outlined,
          onTap: () => Navigator.pop(sheetContext, PostAction.hide),
        ),
        SheetOption(
          label: l10n.feedReportPost,
          icon: Icons.flag_outlined,
          onTap: () => Navigator.pop(sheetContext, PostAction.report),
        ),
        SheetOption(
          label: l10n.feedBlockPerson(firstNameOf(author)),
          icon: Icons.block_rounded,
          destructive: true,
          onTap: () => Navigator.pop(sheetContext, PostAction.block),
        ),
      ],
    ),
  );
}

/// The report sheet: "Why are you reporting this?", the reasons and the
/// line about anonymity. Null when dismissed.
Future<ReportReason?> showReportReasons(BuildContext context) {
  final l10n = context.l10n;
  String label(ReportReason reason) => switch (reason) {
    ReportReason.spam => l10n.reportSpam,
    ReportReason.sexual => l10n.reportSexual,
    ReportReason.harassment => l10n.reportHarassment,
    ReportReason.violence => l10n.reportViolence,
    ReportReason.other => l10n.reportOther,
  };
  return showBakasSheet<ReportReason>(
    context: context,
    builder: (sheetContext) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.reportTitle,
              style: sheetContext.bakasText.sheetTitle,
            ),
          ),
          const SizedBox(height: Spacing.sm),
          for (final reason in ReportReason.values)
            SheetOption(
              label: label(reason),
              onTap: () => Navigator.pop(sheetContext, reason),
            ),
          const SizedBox(height: Spacing.sm),
          Text(
            l10n.reportNote,
            style: Theme.of(sheetContext).textTheme.bodySmall!.copyWith(
              color: sheetContext.palette.inkBody,
            ),
          ),
          const SizedBox(height: Spacing.xs),
          BakasButton(
            label: l10n.reportGuidelinesLink,
            variant: BakasButtonVariant.text,
            onPressed: () {
              Navigator.pop(sheetContext);
              unawaited(context.pushNamed(AppRoute.communityGuidelines.name));
            },
          ),
        ],
      ),
    ),
  );
}

/// "Block Bea?": what blocking does, Block and Cancel. True when confirmed.
Future<bool> confirmBlock(BuildContext context, PublicProfile person) async {
  final l10n = context.l10n;
  final name = firstNameOf(person);
  final confirmed = await showBakasSheet<bool>(
    context: context,
    builder: (sheetContext) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EmphasizedText(
            l10n.blockTitle(name),
            emphasis: name,
            style: sheetContext.bakasText.sheetTitle,
          ),
          const SizedBox(height: Spacing.smd),
          Text(
            l10n.blockBody,
            style: Theme.of(sheetContext).textTheme.bodyMedium!.copyWith(
              color: sheetContext.palette.inkBody,
            ),
          ),
          const SizedBox(height: Spacing.mlg),
          BakasButton(
            label: l10n.blockConfirm,
            variant: BakasButtonVariant.destructive,
            size: BakasButtonSize.medium,
            onPressed: () {
              unawaited(HapticFeedback.mediumImpact());
              Navigator.pop(sheetContext, true);
            },
          ),
          const SizedBox(height: Spacing.xs),
          Center(
            child: BakasButton(
              label: l10n.blockCancel,
              variant: BakasButtonVariant.text,
              onPressed: () => Navigator.pop(sheetContext, false),
            ),
          ),
        ],
      ),
    ),
  );
  return confirmed ?? false;
}

/// Shows [message] in a snackbar on [messenger] (captured before the
/// screen or card that asked may be gone).
void showMessage(ScaffoldMessengerState messenger, String message) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// The snackbar line for a hide, report, block or unblock that failed.
String actionFailedMessage(AppLocalizations l10n, Object error) =>
    isOfflineError(error) ? l10n.feedActionOffline : l10n.feedActionFailed;

/// One tappable line in a sheet: an optional icon and a label; coral and
/// bold when [destructive] (like Settings' "Delete account").
class SheetOption extends StatelessWidget {
  const SheetOption({
    required this.label,
    required this.onTap,
    this.icon,
    this.destructive = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final bool destructive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = destructive ? p.accentInk : p.ink;
    final weight = destructive ? 600.0 : 500.0;
    return Semantics(
      button: true,
      container: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.smd),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ControlSizes.medium),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
            child: Row(
              children: [
                if (icon != null) ...[
                  ExcludeSemantics(child: Icon(icon, size: 20, color: color)),
                  const SizedBox(width: Spacing.smd),
                ],
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      color: color,
                      fontWeight: destructive
                          ? FontWeight.w600
                          : FontWeight.w500,
                      fontVariations: [FontVariation.weight(weight)],
                    ),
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
