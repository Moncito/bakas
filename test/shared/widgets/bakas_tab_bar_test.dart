import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/shared/widgets/bakas_tab_bar.dart';
import 'package:bakas/shared/widgets/tab_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/golden.dart';

const _items = [
  BakasTabItem(glyph: TabGlyph.today, label: 'Today'),
  BakasTabItem(glyph: TabGlyph.memories, label: 'Memories'),
  BakasTabItem(glyph: TabGlyph.friends, label: 'Friends'),
  BakasTabItem(glyph: TabGlyph.you, label: 'You'),
];

void main() {
  group('BakasTabBar', () {
    testWidgets('colors the open tab ink and the rest secondary', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.day,
          home: Scaffold(
            bottomNavigationBar: BakasTabBar(
              items: _items,
              currentIndex: 1,
              onTap: (_) {},
            ),
          ),
        ),
      );

      expect(
        tester.widget<Text>(find.text('Memories')).style!.color,
        DayColors.ink,
      );
      expect(
        tester.widget<Text>(find.text('Today')).style!.color,
        DayColors.inkSecondary,
      );
      expect(
        tester.widget<Text>(find.text('Memories')).style!.fontWeight,
        FontWeight.w600,
      );
    });

    testWidgets('reports the tapped index', (tester) async {
      int? tapped;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.day,
          home: Scaffold(
            bottomNavigationBar: BakasTabBar(
              items: _items,
              currentIndex: 0,
              onTap: (i) => tapped = i,
            ),
          ),
        ),
      );

      await tester.tap(find.text('You'));
      expect(tapped, 3);
    });

    testWidgets('is 76 px tall without a bottom inset, as designed', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.day,
          home: Scaffold(
            bottomNavigationBar: BakasTabBar(
              items: _items,
              currentIndex: 0,
              onTap: (_) {},
            ),
          ),
        ),
      );

      // 62 content + 14 bottom padding; the border is drawn inside.
      expect(tester.getSize(find.byType(BakasTabBar)).height, 76);
    });
  });

  unawaited(
    goldenTest(
      'BakasTabBar',
      pumpBeforeTest: pumpOnce,
      fileName: 'bakas_tab_bar',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios(width: 390, [
          (
            'today open',
            BakasTabBar(items: _items, currentIndex: 0, onTap: (_) {}),
          ),
          (
            'memories open',
            BakasTabBar(items: _items, currentIndex: 1, onTap: (_) {}),
          ),
        ]),
      ),
    ),
  );
}
