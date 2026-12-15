import 'dart:async';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/profile/presentation/edit_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  Future<void> openEditProfile(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester, database: db);
    final router = container.read(appRouterProvider)..go('/profile');
    await tester.pumpAndSettle();
    unawaited(router.push('/profile/edit'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  Future<ProfileRow?> profile(WidgetTester tester) => tester
      .runAsync<ProfileRow?>(() => db.profilesDao.watchProfile('u1').first);

  Finder field(String label) => find.descendant(
    of: find.bySemanticsLabel(label),
    matching: find.byType(TextField),
  );

  EditableText editable(WidgetTester tester, int index) =>
      tester.widget<EditableText>(find.byType(EditableText).at(index));

  bool selected(WidgetTester tester, String light) => tester
      .getSemantics(find.bySemanticsLabel(light))
      .flagsCollection
      .isSelected
      .toBoolOrNull()!;

  testWidgets('opens at /profile/edit with empty fields and amber', (
    tester,
  ) async {
    await openEditProfile(tester);

    expect(find.byType(EditProfileScreen), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Your square — pick its light'), findsOneWidget);
    expect(editable(tester, 0).controller.text, isEmpty);
    expect(editable(tester, 1).controller.text, isEmpty);
    expect(selected(tester, 'Amber'), isTrue);
    expect(selected(tester, 'Violet'), isFalse);
  });

  testWidgets('starts from the saved profile', (tester) async {
    await db.profilesDao.saveEdit(
      userId: 'u1',
      displayName: 'Sainty V.',
      bio: 'Tumatakbo tuwing umaga.',
      squareLight: SquareLight.blue,
    );
    await openEditProfile(tester);

    expect(editable(tester, 0).controller.text, 'Sainty V.');
    expect(editable(tester, 1).controller.text, 'Tumatakbo tuwing umaga.');
    expect(selected(tester, 'Blue'), isTrue);
    expect(selected(tester, 'Amber'), isFalse);
  });

  testWidgets('shows the username read-only', (tester) async {
    await openEditProfile(tester);

    expect(find.text('Username'), findsOneWidget);
    expect(find.text('@sainty'), findsOneWidget);
    // Only the name and the line are editable.
    expect(find.byType(TextField), findsNWidgets(2));
    expect(
      find.ancestor(of: find.text('@sainty'), matching: find.byType(TextField)),
      findsNothing,
    );
  });

  testWidgets('saves the light, name and line, then returns', (tester) async {
    await openEditProfile(tester);

    await tester.tap(find.bySemanticsLabel('Violet'));
    await tester.pump();
    expect(selected(tester, 'Violet'), isTrue);
    await tester.enterText(field('Display name'), '  Sainty  ');
    await tester.enterText(field('One line about you'), 'Isang hakbang.');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfileScreen), findsNothing);
    final saved = await profile(tester);
    expect(saved!.displayName, 'Sainty');
    expect(saved.bio, 'Isang hakbang.');
    expect(saved.squareLight, SquareLight.violet);
    expect(saved.pendingPush, isTrue);
  });

  testWidgets('cancel stores nothing', (tester) async {
    await openEditProfile(tester);

    await tester.tap(find.bySemanticsLabel('Coral'));
    await tester.enterText(field('Display name'), 'Someone else');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfileScreen), findsNothing);
    expect(await profile(tester), isNull);
  });

  testWidgets('limits the name to 50 and the line to 160 characters', (
    tester,
  ) async {
    await openEditProfile(tester);

    await tester.enterText(field('Display name'), 'a' * 60);
    await tester.enterText(field('One line about you'), 'b' * 200);
    await tester.pump();

    expect(editable(tester, 0).controller.text, hasLength(50));
    expect(editable(tester, 1).controller.text, hasLength(160));
  });
}
