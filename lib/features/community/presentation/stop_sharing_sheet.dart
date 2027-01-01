import 'dart:async';

import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/community/data/stop_sharing.dart';
import 'package:bakas/features/community/presentation/moderation_sheets.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_sheet.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A shared photo's ⋯ sheet on Day: Stop sharing. True when picked.
Future<bool> showSharedPhotoActions(BuildContext context) async {
  final picked = await showBakasSheet<bool>(
    context: context,
    builder: (sheetContext) => SheetOption(
      label: context.l10n.stopSharing,
      icon: Icons.visibility_off_outlined,
      onTap: () => Navigator.pop(sheetContext, true),
    ),
  );
  return picked ?? false;
}

/// "Stop sharing this photo?": what it does, Stop sharing and Cancel. True
/// when confirmed.
Future<bool> confirmStopSharing(BuildContext context) async {
  final l10n = context.l10n;
  final confirmed = await showBakasSheet<bool>(
    context: context,
    builder: (sheetContext) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EmphasizedText(
            l10n.stopSharingTitle,
            emphasis: l10n.stopSharingTitleEmphasis,
            style: sheetContext.bakasText.sheetTitle,
          ),
          const SizedBox(height: Spacing.smd),
          Text(
            l10n.stopSharingBody,
            style: Theme.of(sheetContext).textTheme.bodyMedium!.copyWith(
              color: sheetContext.palette.inkBody,
            ),
          ),
          const SizedBox(height: Spacing.mlg),
          BakasButton(
            label: l10n.stopSharing,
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
              label: l10n.stopSharingCancel,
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

/// The snackbar line after "Stop sharing".
String stopSharingMessage(AppLocalizations l10n, StopSharingResult result) =>
    switch (result) {
      StopSharingResult.done => l10n.stopSharingDone,
      StopSharingResult.whenOnline => l10n.stopSharingWhenOnline,
      StopSharingResult.keepsTrying => l10n.stopSharingKeepsTrying,
    };
