import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/onboarding/presentation/first_habit_screen.dart';
import 'package:bakas/features/onboarding/presentation/username_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late FakeAuthRepository auth;

  setUp(() {
    db = openTestDatabase();
    auth = FakeAuthRepository(needsUsernameStatus);
  });

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpBakasApp(tester, auth: auth, database: db);
  }

  Finder field(int index) => find.byType(TextField).at(index);

  /// Types a username and waits out the availability debounce.
  Future<void> typeUsername(WidgetTester tester, String text) async {
    await tester.enterText(field(0), text);
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('a new user lands on step 1 of 3', (tester) async {
    await open(tester);

    expect(find.byType(UsernameScreen), findsOneWidget);
    expect(find.text('1 OF 3'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Display name'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
  });

  testWidgets('Continue is off until something is typed', (tester) async {
    await open(tester);

    final button = find.widgetWithText(InkWell, 'Continue');
    expect(tester.widget<InkWell>(button).onTap, isNull);

    await typeUsername(tester, 'sa');
    expect(tester.widget<InkWell>(button).onTap, isNotNull);
  });

  testWidgets('keeps usernames lowercase letters, digits and _', (
    tester,
  ) async {
    await open(tester);

    await typeUsername(tester, 'Sainty.H-03_');

    expect(
      tester.widget<TextField>(field(0)).controller!.text,
      'saintyh03_',
    );
  });

  testWidgets('says when a username is available', (tester) async {
    await open(tester);

    await typeUsername(tester, 'sainty');

    expect(find.text('Available · bakas.app/@sainty'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('says when a username is taken', (tester) async {
    await open(tester);

    await typeUsername(tester, 'taken');

    expect(find.text('@taken is taken. Try another.'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
  });

  testWidgets('says nothing about availability while offline', (
    tester,
  ) async {
    auth.failure = const NetworkFailure();
    await open(tester);

    await typeUsername(tester, 'sainty');

    expect(find.textContaining('bakas.app'), findsNothing);
  });

  testWidgets('a too-short username is explained on Continue', (
    tester,
  ) async {
    await open(tester);

    await typeUsername(tester, 'sa');
    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(find.text('Use at least 3 letters, numbers or _.'), findsOneWidget);
    expect(auth.claimed, isNull);
  });

  testWidgets('Continue claims the username and moves on to FirstHabit', (
    tester,
  ) async {
    await open(tester);

    await typeUsername(tester, 'sainty');
    await tester.enterText(field(1), '  Sainty Hernandez ');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(auth.claimed, ('sainty', '  Sainty Hernandez '));
    expect(find.byType(FirstHabitScreen), findsOneWidget);
  });

  testWidgets('a username taken in the meantime stays on the screen', (
    tester,
  ) async {
    await open(tester);

    await tester.enterText(field(0), 'taken');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.byType(UsernameScreen), findsOneWidget);
    expect(find.text('@taken is taken. Try another.'), findsOneWidget);
  });

  testWidgets('offline, Continue asks to connect', (tester) async {
    await open(tester);
    auth.failure = const NetworkFailure();

    await tester.enterText(field(0), 'sainty');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(
      find.text('You’re offline. Connect to claim your username.'),
      findsOneWidget,
    );
    expect(find.byType(UsernameScreen), findsOneWidget);
  });

  testWidgets('FIL switches the app to Filipino and remembers it', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.bySemanticsLabel('Filipino'));
    // Drift writes, then the language stream updates the app.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Wika'), findsOneWidget);
    expect(find.text('1 SA 3'), findsOneWidget);
    final stored = await tester.runAsync(
      () => db.settingsDao.watchValue(SettingsKeys.language).first,
    );
    expect(stored, 'fil');
  });

  testWidgets('back signs out', (tester) async {
    await open(tester);

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    expect(auth.signedOut, isTrue);
    expect(find.byType(UsernameScreen), findsNothing);
  });
}
