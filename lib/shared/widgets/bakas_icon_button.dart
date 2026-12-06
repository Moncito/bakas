import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// The round 44 px icon button (Back, Close in the prototype).
///
/// [semanticLabel] is required: icon-only buttons must be named for screen
/// readers. Pass it from ARB strings.
class BakasIconButton extends StatelessWidget {
  const BakasIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: semanticLabel,
      child: Opacity(
        opacity: onPressed == null ? 0.4 : 1,
        child: Material(
          color: p.surface,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: SizedBox.square(
              dimension: ControlSizes.touch,
              child: Icon(icon, size: 20, color: p.ink),
            ),
          ),
        ),
      ),
    );
  }
}
