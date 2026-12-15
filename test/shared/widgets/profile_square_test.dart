import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/shared/widgets/profile_square.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/golden.dart';

void main() {
  testWidgets('stays still with Reduce Motion', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Center(child: ProfileSquare(light: SquareLight.violet)),
      ),
    );

    // No endless breathing to wait on.
    await tester.pumpAndSettle();
    expect(find.byType(ProfileSquare), findsOneWidget);
  });

  unawaited(
    goldenTest(
      'ProfileSquare lights',
      pumpBeforeTest: pumpOnce,
      fileName: 'profile_square',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios([
          (
            'all five',
            Wrap(
              spacing: 24,
              runSpacing: 24,
              children: [
                for (final light in SquareLight.values)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: ProfileSquare(light: light, size: 40, radius: 12),
                  ),
              ],
            ),
          ),
        ], width: 360),
      ),
    ),
  );
}
