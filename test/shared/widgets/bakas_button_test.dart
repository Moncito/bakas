import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/golden.dart';

void main() {
  Widget app(Widget child) => MaterialApp(
    theme: AppTheme.day,
    home: Scaffold(body: Center(child: child)),
  );

  group('BakasButton', () {
    testWidgets('calls onPressed when tapped', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        app(BakasButton(label: 'Send code', onPressed: () => taps++)),
      );

      await tester.tap(find.text('Send code'));
      expect(taps, 1);
    });

    testWidgets('ignores taps while loading and shows a spinner', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        app(
          BakasButton(
            label: 'Send code',
            loading: true,
            onPressed: () => taps++,
          ),
        ),
      );

      await tester.tap(find.byType(BakasButton));
      expect(taps, 0);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Send code'), findsNothing);
    });

    testWidgets('is announced as a disabled button without onPressed', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        app(const BakasButton(label: 'Send code', onPressed: null)),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Send code')),
        matchesSemantics(
          label: 'Send code',
          isButton: true,
          hasEnabledState: true,
          // isEnabled: false (the default) and no tap action.
        ),
      );
      semantics.dispose();
    });

    testWidgets('keeps its name for screen readers while loading', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        app(BakasButton(label: 'Send code', loading: true, onPressed: () {})),
      );

      expect(find.bySemanticsLabel('Send code'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('filled buttons are 56 px (large) and 52 px (medium)', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BakasButton(key: const Key('l'), label: 'A', onPressed: () {}),
              BakasButton(
                key: const Key('m'),
                label: 'B',
                size: BakasButtonSize.medium,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );

      expect(tester.getSize(find.byKey(const Key('l'))).height, 56);
      expect(tester.getSize(find.byKey(const Key('m'))).height, 52);
    });

    testWidgets('accent uses coral with ink text', (tester) async {
      await tester.pumpWidget(
        app(
          BakasButton(
            label: 'Leave today’s bakas',
            variant: BakasButtonVariant.accent,
            onPressed: () {},
          ),
        ),
      );

      final material = tester.widget<Material>(
        find.descendant(
          of: find.byType(BakasButton),
          matching: find.byType(Material),
        ),
      );
      expect(material.color, DayColors.accent);
      expect(
        tester.widget<Text>(find.text('Leave today’s bakas')).style!.color,
        DayColors.onAccent,
      );
    });

    testWidgets('emphasized text button uses the coral text color', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          BakasButton(
            label: 'Save',
            variant: BakasButtonVariant.text,
            emphasized: true,
            onPressed: () {},
          ),
        ),
      );

      expect(
        tester.widget<Text>(find.text('Save')).style!.color,
        DayColors.accentInk,
      );
    });
  });

  unawaited(
    goldenTest(
      'BakasButton variants',
      pumpBeforeTest: pumpOnce,
      fileName: 'bakas_button',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios([
          ('primary', BakasButton(label: 'Send code', onPressed: () {})),
          (
            'accent with icon',
            BakasButton(
              label: 'Leave today’s bakas',
              icon: Icons.add,
              variant: BakasButtonVariant.accent,
              onPressed: () {},
            ),
          ),
          (
            'secondary medium',
            BakasButton(
              label: 'Wait for Wi-Fi',
              variant: BakasButtonVariant.secondary,
              size: BakasButtonSize.medium,
              onPressed: () {},
            ),
          ),
          (
            'text + emphasized',
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                BakasButton(
                  label: 'Cancel',
                  variant: BakasButtonVariant.text,
                  onPressed: () {},
                ),
                BakasButton(
                  label: 'Save',
                  variant: BakasButtonVariant.text,
                  emphasized: true,
                  onPressed: () {},
                ),
              ],
            ),
          ),
          (
            'destructive',
            BakasButton(
              label: 'Delete forever',
              variant: BakasButtonVariant.destructive,
              onPressed: () {},
            ),
          ),
          (
            'disabled',
            const BakasButton(label: 'Send code', onPressed: null),
          ),
          (
            'loading',
            BakasButton(label: 'Send code', loading: true, onPressed: () {}),
          ),
        ]),
      ),
    ),
  );
}
