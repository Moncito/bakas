import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// Card style, from the v1 prototype.
enum BakasCardVariant {
  /// Raised surface with a hairline border — content cards and list rows.
  raised,

  /// Filled surface, no border — stat tiles and tips.
  filled,
}

/// A Bakas card. Tappable when [onTap] is set.
class BakasCard extends StatelessWidget {
  const BakasCard({
    required this.child,
    this.variant = BakasCardVariant.raised,
    this.padding = const EdgeInsets.all(Spacing.md),
    this.radius,
    this.onTap,
    super.key,
  });

  final Widget child;
  final BakasCardVariant variant;
  final EdgeInsetsGeometry padding;

  /// Defaults to [Radii.card] (raised) or [Radii.lg] (filled).
  final double? radius;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final raised = variant == BakasCardVariant.raised;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        radius ?? (raised ? Radii.card : Radii.lg),
      ),
      side: raised ? BorderSide(color: p.border) : BorderSide.none,
    );
    return Material(
      color: raised ? p.surfaceRaised : p.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
