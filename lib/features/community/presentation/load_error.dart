import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:flutter/material.dart';

/// A Friends list (the feed, communities, a community) didn't load: why,
/// and Try again.
class LoadError extends StatelessWidget {
  const LoadError({required this.message, required this.onRetry, super.key});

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
