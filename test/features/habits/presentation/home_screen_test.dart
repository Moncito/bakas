import 'package:bakas/app.dart';
import 'package:bakas/core/brand.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HomeScreen', () {
    testWidgets('shows the wordmark on the cream background', (tester) async {
      await tester.pumpWidget(const ProviderScope(child: BakasApp()));

      expect(find.text(Brand.wordmark), findsOneWidget);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      final context = tester.element(find.byType(Scaffold));
      final background =
          scaffold.backgroundColor ?? Theme.of(context).scaffoldBackgroundColor;
      expect(background, BakasColors.background);
    });
  });
}
