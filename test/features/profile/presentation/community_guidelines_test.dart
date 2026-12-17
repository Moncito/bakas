import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/profile/presentation/community_guidelines_screen.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

void main() {
  Future<void> openSettings(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester);
    container.read(appRouterProvider).go('/profile/settings');
    await tester.pumpAndSettle();
  }

  Future<void> openGuidelines(WidgetTester tester) async {
    await openSettings(tester);
    await tester.scrollUntilVisible(
      find.text('Community guidelines'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Community guidelines'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Community guidelines'));
    await tester.pumpAndSettle();
  }

  testWidgets('Settings › ABOUT opens the community guidelines', (
    tester,
  ) async {
    await openSettings(tester);
    await tester.scrollUntilVisible(
      find.text('ABOUT'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('ABOUT'), findsOneWidget);

    await openGuidelines(tester);

    expect(find.byType(CommunityGuidelinesScreen), findsOneWidget);
  });

  testWidgets('shows the title, intro and every section', (tester) async {
    await openGuidelines(tester);

    expect(
      find.textContaining('Our community guidelines', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('cheering each other on'), findsOneWidget);
    const headings = [
      'Share your own bakas',
      'Keep it kind',
      'Keep it safe',
      'No spam or scams',
      'Respect privacy',
      'When something breaks these',
    ];
    final scrollable = find.descendant(
      of: find.byType(CommunityGuidelinesScreen),
      matching: find.byType(Scrollable),
    );
    for (final heading in headings) {
      await tester.scrollUntilVisible(
        find.text(heading),
        100,
        scrollable: scrollable,
      );
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    expect(find.textContaining('911'), findsOneWidget);
    expect(find.textContaining('Reports are anonymous'), findsOneWidget);
  });

  testWidgets('back returns to Settings', (tester) async {
    await openGuidelines(tester);

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(CommunityGuidelinesScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('back without history goes to Settings', (tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester);
    container
        .read(appRouterProvider)
        .go('/profile/settings/community-guidelines');
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
  });
}
