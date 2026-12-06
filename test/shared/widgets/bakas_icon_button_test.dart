import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/golden.dart';

void main() {
  group('BakasIconButton', () {
    testWidgets('is a 44 px named button that calls onPressed', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.day,
          home: Scaffold(
            body: Center(
              child: BakasIconButton(
                icon: Icons.chevron_left,
                semanticLabel: 'Back',
                onPressed: () => taps++,
              ),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(BakasIconButton)), const Size(44, 44));
      expect(
        tester.getSemantics(find.byType(BakasIconButton)),
        matchesSemantics(
          label: 'Back',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
        ),
      );
      await tester.tap(find.byType(BakasIconButton));
      expect(taps, 1);
      semantics.dispose();
    });
  });

  unawaited(
    goldenTest(
      'BakasIconButton',
      pumpBeforeTest: pumpOnce,
      fileName: 'bakas_icon_button',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios(width: 120, [
          (
            'back',
            BakasIconButton(
              icon: Icons.chevron_left,
              semanticLabel: 'Back',
              onPressed: () {},
            ),
          ),
          (
            'close disabled',
            const BakasIconButton(
              icon: Icons.close,
              semanticLabel: 'Close',
              onPressed: null,
            ),
          ),
        ]),
      ),
    ),
  );
}
