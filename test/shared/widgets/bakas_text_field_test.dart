import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/shared/widgets/bakas_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/golden.dart';

void main() {
  group('BakasTextField', () {
    Future<void> pump(WidgetTester tester, Widget field) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.day,
        home: Scaffold(body: Center(child: field)),
      ),
    );

    BoxBorder border(WidgetTester tester) =>
        (tester
                    .widget<Container>(
                      find
                          .descendant(
                            of: find.byType(BakasTextField),
                            matching: find.byType(Container),
                          )
                          .first,
                    )
                    .decoration!
                as BoxDecoration)
            .border!;

    testWidgets('is 56 px tall and thickens its border when focused', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pump(tester, BakasTextField(controller: controller));

      expect(tester.getSize(find.byType(BakasTextField)).height, 56);
      expect((border(tester) as Border).top.width, 1);

      await tester.tap(find.byType(BakasTextField));
      await tester.pump();
      expect((border(tester) as Border).top.width, 2);
    });

    testWidgets('reports changes and shows prefix and suffix', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      String? changed;
      await pump(
        tester,
        BakasTextField(
          controller: controller,
          onChanged: (v) => changed = v,
          prefix: const Text('@'),
          suffix: const Icon(Icons.check),
        ),
      );

      await tester.enterText(find.byType(TextField), 'sainty');
      expect(changed, 'sainty');
      expect(find.text('@'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
    });
  });

  unawaited(
    goldenTest(
      'BakasTextField',
      pumpBeforeTest: pumpOnce,
      fileName: 'bakas_text_field',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios([
          (
            'email',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const BakasFieldLabel('Email'),
                const SizedBox(height: 8),
                BakasTextField(
                  controller: TextEditingController(text: 'sainty@email.com'),
                ),
              ],
            ),
          ),
          (
            'username with check',
            BakasTextField(
              controller: TextEditingController(text: 'sainty'),
              prefix: Builder(
                builder: (context) => Text(
                  '@',
                  style: TextStyle(color: context.palette.inkSecondary),
                ),
              ),
              suffix: const Icon(Icons.check_rounded, size: 20),
            ),
          ),
        ]),
      ),
    ),
  );
}
