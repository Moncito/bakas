import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  Future<void> openSettings(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester, database: db);
    container.read(appRouterProvider).go('/profile/settings');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  Switch gridSwitch(WidgetTester tester) => tester.widget<Switch>(
    find.descendant(
      of: find.byType(FriendsSeeGridRow),
      matching: find.byType(Switch),
    ),
  );

  testWidgets('sits above Share anonymous usage, with its sub line', (
    tester,
  ) async {
    await openSettings(tester);

    expect(find.text('Friends can see my grid'), findsOneWidget);
    expect(find.text('Notes and mood are always private.'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(FriendsSeeGridRow)).dy,
      lessThan(tester.getTopLeft(find.byType(ShareUsageRow)).dy),
    );
  });

  testWidgets('on but disabled before the profile is on this phone', (
    tester,
  ) async {
    await openSettings(tester);

    final toggle = gridSwitch(tester);
    expect(toggle.value, isTrue);
    expect(toggle.onChanged, isNull);
  });

  testWidgets('turning it off saves it for sync', (tester) async {
    await tester.runAsync(
      () => db.profilesDao.applyRemote(
        userId: 'u1',
        displayName: 'Sainty',
        bio: null,
        squareLight: SquareLight.amber,
        updatedAt: DateTime.utc(2026),
      ),
    );
    await openSettings(tester);

    expect(gridSwitch(tester).value, isTrue);
    expect(gridSwitch(tester).onChanged, isNotNull);

    await tester.tap(
      find.descendant(
        of: find.byType(FriendsSeeGridRow),
        matching: find.byType(Switch),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    final row = await tester.runAsync(
      () => db.profilesDao.pendingProfile('u1'),
    );
    expect(row, isNotNull);
    expect(row!.gridPublic, isFalse);
    expect(row.pendingPush, isTrue);
    expect(gridSwitch(tester).value, isFalse);
  });
}
