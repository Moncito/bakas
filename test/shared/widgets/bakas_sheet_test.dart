import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/golden.dart';

void main() {
  group('showBakasSheet', () {
    Future<void> pumpOpener(
      WidgetTester tester, {
      bool isDismissible = true,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.day,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showBakasSheet<void>(
                    context: context,
                    isDismissible: isDismissible,
                    builder: (_) => const Text('Your photo didn’t upload.'),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the content on a sheet over the scrim', (
      tester,
    ) async {
      await pumpOpener(tester);

      expect(find.text('Your photo didn’t upload.'), findsOneWidget);
      expect(find.byType(BakasSheet), findsOneWidget);
      final barrier = tester.widget<ModalBarrier>(
        find.byType(ModalBarrier).last,
      );
      expect(barrier.color, DayColors.scrim);
    });

    testWidgets('closes when the scrim is tapped', (tester) async {
      await pumpOpener(tester);

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(find.byType(BakasSheet), findsNothing);
    });

    testWidgets('stays open when not dismissible', (tester) async {
      await pumpOpener(tester, isDismissible: false);

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(find.byType(BakasSheet), findsOneWidget);
    });
  });

  unawaited(
    goldenTest(
      'BakasSheet',
      pumpBeforeTest: pumpOnce,
      fileName: 'bakas_sheet',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios(width: 360, [
          (
            'error sheet',
            BakasSheet(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Your photo didn’t upload.'),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: BakasButton(
                          label: 'Wait',
                          variant: BakasButtonVariant.secondary,
                          size: BakasButtonSize.medium,
                          onPressed: () {},
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: BakasButton(
                          label: 'Retry now',
                          size: BakasButtonSize.medium,
                          onPressed: () {},
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ]),
      ),
    ),
  );
}
