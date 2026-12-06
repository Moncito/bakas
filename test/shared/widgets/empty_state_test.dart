import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/golden.dart';

/// Stand-in preview: a few grid squares in the light scale.
class _MiniGrid extends StatelessWidget {
  const _MiniGrid();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: 5,
      children: [
        for (var i = 0; i < 5; i++)
          SizedBox.square(
            dimension: 16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.gridLevel(i),
                borderRadius: BorderRadius.circular(Radii.sm),
              ),
            ),
          ),
      ],
    );
  }
}

void main() {
  group('EmptyState', () {
    testWidgets('shows title with italic emphasis, message and actions', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.day,
          home: Scaffold(
            body: EmptyState(
              title: 'Nothing to look back on',
              titleEmphasis: 'yet.',
              message: 'Every bakas you leave becomes a day you can step into.',
              illustration: const _MiniGrid(),
              actions: [
                BakasButton(label: 'Leave today’s bakas', onPressed: () {}),
              ],
            ),
          ),
        ),
      );

      final title = tester.widget<RichText>(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText() == 'Nothing to look back on yet.',
        ),
      );
      TextSpan? emphasis;
      title.text.visitChildren((span) {
        if (span is TextSpan && span.text == ' yet.') emphasis = span;
        return true;
      });
      expect(emphasis?.style?.fontStyle, FontStyle.italic);
      expect(find.byType(_MiniGrid), findsOneWidget);
      expect(find.text('Leave today’s bakas'), findsOneWidget);

      final message = tester.widget<Text>(
        find.text('Every bakas you leave becomes a day you can step into.'),
      );
      expect(message.style!.color, DayColors.inkBody);
    });
  });

  unawaited(
    goldenTest(
      'EmptyState',
      pumpBeforeTest: pumpOnce,
      fileName: 'empty_state',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios(width: 360, [
          (
            'memories',
            EmptyState(
              title: 'Nothing to look back on',
              titleEmphasis: 'yet.',
              message: 'Every bakas you leave becomes a day you can step into.',
              illustration: const _MiniGrid(),
              actions: [
                BakasButton(label: 'Leave today’s bakas', onPressed: () {}),
                BakasButton(
                  label: 'Import past photos instead',
                  variant: BakasButtonVariant.text,
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ]),
      ),
    ),
  );
}
