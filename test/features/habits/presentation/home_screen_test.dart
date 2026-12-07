import 'package:bakas/core/brand.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

void main() {
  group('HomeScreen', () {
    testWidgets('shows the wordmark on the cream background', (tester) async {
      await pumpBakasApp(tester);

      expect(find.text(Brand.wordmark), findsOneWidget);

      final homeScaffold = find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(Scaffold),
      );
      final scaffold = tester.widget<Scaffold>(homeScaffold);
      final context = tester.element(homeScaffold);
      final background =
          scaffold.backgroundColor ?? Theme.of(context).scaffoldBackgroundColor;
      expect(background, DayColors.background);
    });
  });
}
