import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The prototype's 56 px rounded text field (EmailEntry, Username): raised
/// surface, 1 px hairline, 2 px ink border while focused.
///
/// Optional [prefix] (Username's `@`) and [suffix] (the "Available" check)
/// sit inside the border. Pair it with a label above, as the screens do.
class BakasTextField extends StatefulWidget {
  const BakasTextField({
    required this.controller,
    this.style,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.autocorrect = true,
    this.autofocus = false,
    this.autofillHints,
    this.inputFormatters,
    this.enabled = true,
    this.prefix,
    this.suffix,
    this.hint,
    this.semanticLabel,
    super.key,
  });

  final TextEditingController controller;

  /// Defaults to `bodyLarge` (16 / 24).
  final TextStyle? style;

  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;

  /// Also turns suggestions off when false (usernames, emails).
  final bool autocorrect;

  final bool autofocus;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;
  final Widget? prefix;
  final Widget? suffix;

  /// Placeholder shown while empty, in the tertiary ink ("@sainty").
  final String? hint;

  /// What screen readers call the field — the label shown above it
  /// ("Email"), since that label is a separate widget.
  final String? semanticLabel;

  @override
  State<BakasTextField> createState() => _BakasTextFieldState();
}

class _BakasTextFieldState extends State<BakasTextField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final focused = _focus.hasFocus;
    final style = widget.style ?? Theme.of(context).textTheme.bodyLarge!;
    return GestureDetector(
      // Screen readers focus the text field itself, not this padding.
      excludeFromSemantics: true,
      onTap: widget.enabled ? _focus.requestFocus : null,
      child: Container(
        height: ControlSizes.large,
        padding: EdgeInsets.symmetric(
          // Keep the text still when the border thickens.
          horizontal: Spacing.md - (focused ? 1 : 0),
        ),
        decoration: BoxDecoration(
          color: p.surfaceRaised,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(
            color: focused ? p.ink : p.border,
            width: focused ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            if (widget.prefix case final prefix?) ...[
              prefix,
              const SizedBox(width: 2),
            ],
            Expanded(
              child: Semantics(
                label: widget.semanticLabel,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  style: style,
                  maxLength: widget.maxLength,
                  keyboardType: widget.keyboardType,
                  textCapitalization: widget.textCapitalization,
                  textInputAction: widget.textInputAction,
                  autocorrect: widget.autocorrect,
                  enableSuggestions: widget.autocorrect,
                  autofocus: widget.autofocus,
                  autofillHints: widget.autofillHints,
                  inputFormatters: widget.inputFormatters,
                  enabled: widget.enabled,
                  cursorColor: p.accent,
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    hintStyle: style.copyWith(color: p.inkTertiary),
                    border: InputBorder.none,
                    counterText: '',
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
            ?widget.suffix,
          ],
        ),
      ),
    );
  }
}

/// The 13 px semibold label above a [BakasTextField] ("Email", "Username").
class BakasFieldLabel extends StatelessWidget {
  const BakasFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation.weight(600)],
      letterSpacing: 0,
    ),
  );
}
