import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/shared/widgets/tab_icons.dart';
import 'package:flutter/material.dart';

/// One tab in a [BakasTabBar].
@immutable
class BakasTabItem {
  const BakasTabItem({required this.glyph, required this.label});

  final TabGlyph glyph;
  final String label;
}

/// The bottom tab bar from the v1 prototype (Home, Memories, Feed, Profile):
/// a hairline top border, 22 px glyphs over 11 px labels; the open tab is ink
/// and semibold, the others secondary ink.
class BakasTabBar extends StatelessWidget {
  const BakasTabBar({
    required this.items,
    required this.currentIndex,
    required this.onTap,
    super.key,
  });

  final List<BakasTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Bar height above the bottom inset (76 px in the prototype, of which
  /// 14 px is bottom padding).
  static const double contentHeight = 62;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final caption = Theme.of(context).textTheme.labelSmall!;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.background,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 14),
        child: SizedBox(
          height: contentHeight,
          child: Row(
            children: [
              for (final (index, item) in items.indexed)
                Expanded(
                  child: _Tab(
                    item: item,
                    selected: index == currentIndex,
                    onTap: () => onTap(index),
                    color: index == currentIndex ? p.ink : p.inkSecondary,
                    style: caption.copyWith(
                      fontWeight: index == currentIndex
                          ? FontWeight.w600
                          : FontWeight.w400,
                      fontVariations: [
                        FontVariation.weight(index == currentIndex ? 600 : 400),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.color,
    required this.style,
  });

  final BakasTabItem item;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TabIcon(item.glyph, color: color),
            const SizedBox(height: Spacing.xs),
            Text(
              item.label,
              style: style.copyWith(color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
            ),
          ],
        ),
      ),
    );
  }
}
