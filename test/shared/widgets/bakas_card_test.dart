import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/shared/widgets/bakas_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/golden.dart';

void main() {
  group('BakasCard', () {
    Future<Material> pumpCard(WidgetTester tester, BakasCard card) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.day,
          home: Scaffold(body: card),
        ),
      );
      return tester.widget<Material>(
        find.descendant(
          of: find.byType(BakasCard),
          matching: find.byType(Material),
        ),
      );
    }

    testWidgets('raised: white, hairline border, 20 px corners', (
      tester,
    ) async {
      final material = await pumpCard(
        tester,
        const BakasCard(child: Text('Your year in bakas')),
      );

      expect(material.color, DayColors.surfaceRaised);
      final shape = material.shape! as RoundedRectangleBorder;
      expect(shape.side.color, DayColors.border);
      expect(shape.borderRadius, BorderRadius.circular(Radii.card));
    });

    testWidgets('filled: surface, no border, 16 px corners', (tester) async {
      final material = await pumpCard(
        tester,
        const BakasCard(variant: BakasCardVariant.filled, child: Text('34')),
      );

      expect(material.color, DayColors.surface);
      final shape = material.shape! as RoundedRectangleBorder;
      expect(shape.side, BorderSide.none);
      expect(shape.borderRadius, BorderRadius.circular(Radii.lg));
    });

    testWidgets('calls onTap', (tester) async {
      var taps = 0;
      await pumpCard(
        tester,
        BakasCard(onTap: () => taps++, child: const Text('Morning run')),
      );

      await tester.tap(find.text('Morning run'));
      expect(taps, 1);
    });
  });

  unawaited(
    goldenTest(
      'BakasCard variants',
      pumpBeforeTest: pumpOnce,
      fileName: 'bakas_card',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios([
          (
            'raised',
            const BakasCard(
              child: Text('Your year in bakas'),
            ),
          ),
          (
            'filled',
            const BakasCard(
              variant: BakasCardVariant.filled,
              child: Text('Tip: one photo or one line is enough.'),
            ),
          ),
        ]),
      ),
    ),
  );
}
