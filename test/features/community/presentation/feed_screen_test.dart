import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/community/presentation/feed_screen.dart';
import 'package:bakas/features/community/presentation/find_friends_screen.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

void main() {
  Future<void> openFeed(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester);
    container.read(appRouterProvider).go('/feed');
    await tester.pumpAndSettle();
  }

  testWidgets('shows EmptyFeed', (tester) async {
    final semantics = tester.ensureSemantics();
    await openFeed(tester);

    expect(find.byType(FeedScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FeedScreen),
        matching: find.text('Friends'),
      ),
      findsOneWidget,
    );
    expect(find.text('Habits are easier sabay.'), findsOneWidget);
    expect(
      find.text(
        "Add your barkada to see each other's grids grow. They only see "
        'what you choose to share.',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Two grids side by side with a shared glowing day'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the invite link and QR wait for the domain', (tester) async {
    await openFeed(tester);

    expect(find.text('Share my invite link'), findsNothing);
    expect(find.text('Scan QR'), findsNothing);
    final button = tester.widget<BakasButton>(
      find.widgetWithText(BakasButton, 'Find by username'),
    );
    expect(button.variant, BakasButtonVariant.primary);
    expect(button.icon, Icons.search_rounded);
  });

  testWidgets('Find by username opens FindFriends', (tester) async {
    await openFeed(tester);

    await tester.tap(find.text('Find by username'));
    await tester.pumpAndSettle();

    expect(find.byType(FindFriendsScreen), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(FindFriendsScreen), findsNothing);
    expect(find.byType(FeedScreen), findsOneWidget);
  });
}
