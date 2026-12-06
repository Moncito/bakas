import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:flutter/material.dart';

/// An empty screen that shows what it *will* hold (PROJECT_PLAN.md §6.1).
///
/// Layout from EmptyMemories / EmptyFeed: a preview [illustration], a serif
/// [title] whose optional [titleEmphasis] tail is italic ("Nothing to look
/// back on *yet.*"), a softer [message], then [actions] stacked full width.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    required this.message,
    this.titleEmphasis,
    this.illustration,
    this.actions = const [],
    super.key,
  });

  final String title;
  final String? titleEmphasis;
  final String message;

  /// Preview of the filled screen (a mini grid, the bakas buddy, …).
  final Widget? illustration;

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final titleStyle = textTheme.headlineSmall!.serif;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (illustration != null) ...[
            Center(child: illustration),
            const SizedBox(height: Spacing.lg),
          ],
          Text.rich(
            TextSpan(
              text: title,
              children: [
                if (titleEmphasis != null)
                  TextSpan(
                    text: ' $titleEmphasis',
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
              ],
            ),
            style: titleStyle,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            style: textTheme.bodyMedium!.copyWith(color: p.inkBody),
            textAlign: TextAlign.center,
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: Spacing.lg),
            for (final (i, action) in actions.indexed) ...[
              if (i > 0) const SizedBox(height: Spacing.sm),
              action,
            ],
          ],
        ],
      ),
    );
  }
}
