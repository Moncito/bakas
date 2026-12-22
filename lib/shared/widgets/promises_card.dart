import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// Size of a promise's icon tile.
const double _tileSize = 40;

/// One promise: its icon tile, and what it says.
typedef Promise = ({
  IconData icon,
  Color tile,
  Color color,
  String title,
  String body,
});

/// What allowing something means (prototype Permissions): each promise with
/// its icon tile, in one card. Shown before a system prompt (§6.2).
class PromisesCard extends StatelessWidget {
  const PromisesCard({required this.promises, super.key});

  final List<Promise> promises;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surfaceRaised,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: p.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: 6,
        ),
        child: Column(
          children: [
            for (final (i, promise) in promises.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: p.surface),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: MergeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox.square(
                        dimension: _tileSize,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: promise.tile,
                            borderRadius: BorderRadius.circular(Radii.smd),
                          ),
                          child: ExcludeSemantics(
                            child: Icon(
                              promise.icon,
                              size: 20,
                              color: promise.color,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              promise.title,
                              style: textTheme.bodyMedium!.copyWith(
                                fontWeight: FontWeight.w600,
                                fontVariations: const [
                                  FontVariation.weight(600),
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              promise.body,
                              style: textTheme.labelMedium!.copyWith(
                                color: p.inkBody,
                                letterSpacing: 0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
