import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// Visual style of a [BakasButton], from the v1 prototype.
enum BakasButtonVariant {
  /// Solid ink with background-colored text ("Send code", "Create habit").
  primary,

  /// Coral with ink text — the day's main action ("Leave today's bakas").
  accent,

  /// Raised surface with a hairline border ("Wait for Wi-Fi").
  secondary,

  /// Text only ("Cancel", "Import past photos instead").
  text,

  /// Deep coral with light text — an action that can't be undone
  /// ("Delete forever").
  destructive,
}

/// Height of a filled [BakasButton].
enum BakasButtonSize {
  /// 56 px — screen-level actions.
  large,

  /// 52 px — paired actions in sheets.
  medium,
}

/// The Bakas pill button.
///
/// Pass `onPressed: null` to disable it. [loading] shows a spinner and
/// ignores taps while keeping the button's size. Filled variants stretch to
/// the available width unless [expand] is false.
class BakasButton extends StatelessWidget {
  const BakasButton({
    required this.label,
    required this.onPressed,
    this.variant = BakasButtonVariant.primary,
    this.size = BakasButtonSize.large,
    this.icon,
    this.loading = false,
    this.expand = true,
    this.emphasized = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final BakasButtonVariant variant;
  final BakasButtonSize size;

  /// Optional leading icon, drawn in the label color.
  final IconData? icon;

  final bool loading;
  final bool expand;

  /// Text variant only: coral, bold — for "Save" and destructive actions.
  final bool emphasized;

  bool get _enabled => onPressed != null && !loading;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isText = variant == BakasButtonVariant.text;

    final (
      Color background,
      Color foreground,
      BorderSide side,
    ) = switch (variant) {
      BakasButtonVariant.primary => (p.ink, p.background, BorderSide.none),
      BakasButtonVariant.accent => (p.accent, p.onAccent, BorderSide.none),
      BakasButtonVariant.secondary => (
        p.surfaceRaised,
        p.ink,
        BorderSide(color: p.border),
      ),
      BakasButtonVariant.destructive => (
        p.accentInk,
        p.onAccentInk,
        BorderSide.none,
      ),
      BakasButtonVariant.text => (
        Colors.transparent,
        emphasized ? p.accentInk : p.ink,
        BorderSide.none,
      ),
    };

    final height = isText
        ? ControlSizes.touch
        : size == BakasButtonSize.large
        ? ControlSizes.large
        : ControlSizes.medium;

    final baseStyle = isText
        ? textTheme.titleSmall!.copyWith(
            fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
            fontVariations: [
              FontVariation.weight(emphasized ? 700 : 500),
            ],
          )
        : size == BakasButtonSize.large
        ? textTheme.titleMedium!
        : textTheme.titleSmall!;
    final labelStyle = baseStyle.copyWith(color: foreground);

    final content = loading
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              semanticsLabel: '',
              strokeWidth: 2,
              color: foreground,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: foreground),
                const SizedBox(width: Spacing.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  style: labelStyle,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          );

    final shape = StadiumBorder(side: side);
    // The label Text names the button; while loading it's replaced by a
    // spinner, so the label is given explicitly then.
    final button = Semantics(
      container: true,
      button: true,
      enabled: _enabled,
      label: loading ? label : null,
      child: Opacity(
        opacity: onPressed == null ? 0.4 : 1,
        child: Material(
          color: background,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _enabled ? onPressed : null,
            customBorder: shape,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isText ? Spacing.xs : Spacing.lg,
                  vertical: Spacing.sm,
                ),
                child: Center(widthFactor: 1, child: content),
              ),
            ),
          ),
        ),
      ),
    );

    if (isText || !expand) return button;
    return SizedBox(width: double.infinity, child: button);
  }
}
