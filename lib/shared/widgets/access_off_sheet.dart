import 'dart:async';

import 'package:bakas/core/links/links.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Access (camera, microphone) was refused earlier, so the phone won't ask
/// again: says how to turn it back on instead of doing nothing.
Future<void> showAccessOffSheet({
  required BuildContext context,
  required String title,
  required String body,
}) => showBakasSheet<void>(
  context: context,
  builder: (sheetContext) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: sheetContext.bakasText.sheetTitle),
      const SizedBox(height: Spacing.sm),
      Text(
        body,
        style: Theme.of(sheetContext).textTheme.bodyMedium!.copyWith(
          color: sheetContext.palette.inkBody,
        ),
      ),
      const SizedBox(height: Spacing.lg),
      BakasButton(
        label: sheetContext.l10n.cameraDeniedOpenSettings,
        onPressed: () {
          final open = ProviderScope.containerOf(
            context,
            listen: false,
          ).read(openLinkProvider);
          Navigator.pop(sheetContext);
          unawaited(open(BakasLinks.appSettings));
        },
      ),
      const SizedBox(height: Spacing.sm),
      BakasButton(
        label: sheetContext.l10n.cameraDeniedNotNow,
        variant: BakasButtonVariant.text,
        onPressed: () => Navigator.pop(sheetContext),
      ),
    ],
  ),
);
