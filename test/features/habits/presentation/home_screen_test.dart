import 'package:bakas/core/brand.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

void main() {
  group('HomeScreen', () {
    testWidgets('shows the wordmark on the cream background', (tester) async {
      await pumpBakasApp(tester);

      expect(find.text(Brand.wordmark), findsOneWidget);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      final context = tester.element(find.byType(Scaffold));
      final background =
          scaffold.backgroundColor ?? Theme.of(context).scaffoldBackgroundColor;
      expect(background, BakasColors.background);
    });
  });
}
