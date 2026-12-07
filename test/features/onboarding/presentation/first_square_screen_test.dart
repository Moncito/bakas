import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

void main() {
  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester);
    container.read(appRouterProvider).go('/onboarding/first-square');
    await tester.pumpAndSettle();
  }

  testWidgets('shows step 3 and the first square', (tester) async {
    await open(tester);

    expect(find.text('STEP 3 OF 3'), findsOneWidget);
    expect(find.text('Light up today'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Your grid. Today is the first square.'),
      findsOneWidget,
    );
    // Gallery import waits on its product decision.
    expect(find.textContaining('Import past photos'), findsNothing);
  });

  testWidgets('Light up today opens the check-in over Today', (tester) async {
    await open(tester);

    await tester.tap(find.text('Light up today'));
    await tester.pumpAndSettle();

    expect(find.byType(CheckInSheet), findsOneWidget);
    expect(find.byType(HomeScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('with Reduce Motion, today is lit without animating', (
    tester,
  ) async {
    await open(tester);

    final grown = find.descendant(
      of: find.byType(GridView),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Transform &&
            (w.transform.getMaxScaleOnAxis() - 1.15).abs() < 0.001,
      ),
    );
    expect(grown, findsOneWidget);
  });
}
