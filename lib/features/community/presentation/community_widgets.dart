import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/hex_color.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// How much of the community's color its square takes (the rest is the
/// raised surface): a pastel by day, a deep tint at night, the initial in
/// ink readable on both (prototype Communities: `#A8D5B5` for a green).
const double _squareTint = 0.45;

/// The Join / Joined pill (prototype Communities, CommunityDetail): 44 px,
/// at least 76 wide in a row.
const double _joinMinWidth = 76;
const double _joinPadding = 14;
const double _checkSize = 16;

/// "1,204 MEMBERS · GYM": the member count in the phone's language and the
/// community's kind of habit.
String communityMeta(BuildContext context, Community community) => context.l10n
    .communityMeta(community.memberCount, community.topic.toUpperCase());

/// A community's rounded square in a tint of its color, with its initial
/// (prototype: 44 px in the list, 56 on its page). Decorative.
class CommunitySquare extends StatelessWidget {
  const CommunitySquare({
    required this.community,
    this.size = 44,
    this.radius = 13,
    this.fontSize = 22,
    super.key,
  });

  /// The large one at the top of a community's page.
  const CommunitySquare.large({required this.community, super.key})
    : size = 56,
      radius = 17,
      fontSize = 28;

  final Community community;
  final double size;
  final double radius;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = colorFromHex(community.color, fallback: p.accent);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Color.lerp(p.surfaceRaised, color, _squareTint),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Text(
          community.initial.toUpperCase(),
          textScaler: TextScaler.noScaling,
          style: Theme.of(context).textTheme.titleLarge!.serif.copyWith(
            fontSize: fontSize,
            height: 1,
            color: p.ink,
          ),
        ),
      ),
    );
  }
}

/// "Join" (filled ink) or "Joined" (outlined; with a check when [check]):
/// a toggle for screen readers, pressed once joined. [semanticLabel]
/// replaces the visible word for them (e.g. "Join Gym rats PH").
class JoinButton extends StatelessWidget {
  const JoinButton({
    required this.joined,
    required this.onPressed,
    this.semanticLabel,
    this.check = false,
    this.expand = false,
    super.key,
  });

  final bool joined;
  final VoidCallback onPressed;
  final String? semanticLabel;

  /// Shows a check before "Joined" (on the community's page).
  final bool check;

  /// Takes the full width (on the community's page).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final label = joined ? l10n.communityJoined : l10n.communityJoin;
    final foreground = joined ? p.ink : p.background;
    final shape = StadiumBorder(
      side: BorderSide(color: joined ? p.border : p.ink),
    );
    return Semantics(
      container: true,
      button: true,
      toggled: joined,
      label: semanticLabel ?? label,
      onTap: onPressed,
      excludeSemantics: true,
      child: Material(
        color: joined ? p.surfaceRaised : p.ink,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: ControlSizes.touch,
              minWidth: expand ? double.infinity : _joinMinWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _joinPadding,
                vertical: Spacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (check && joined) ...[
                    Icon(Icons.check_rounded, size: _checkSize, color: p.ink),
                    const SizedBox(width: Spacing.sm),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelLarge!.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w600,
                        fontVariations: const [FontVariation.weight(600)],
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
