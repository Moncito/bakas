import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/auth/presentation/welcome_screen.dart';
import 'package:bakas/features/profile/data/account_deletion.dart';
import 'package:bakas/features/profile/presentation/delete_account_screen.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/pump_app.dart';

/// Deletes through the fake auth only; the real erase has its own tests
/// (Drift work inside a widget test's fake clock would never finish).
class _FakeDeletion extends Fake implements AccountDeletion {
  _FakeDeletion(this.fakeAuth);

  final FakeAuthRepository fakeAuth;
  String? deletedUser;

  @override
  Future<void> delete(String userId) async {
    await fakeAuth.deleteAccount();
    deletedUser = userId;
    await fakeAuth.signOut();
  }
}

void main() {
  group('confirmsDeletion', () {
    test('takes the handle with or without @, any case', () {
      expect(confirmsDeletion('@sainty', 'sainty'), isTrue);
      expect(confirmsDeletion('sainty', 'sainty'), isTrue);
      expect(confirmsDeletion('  @Sainty ', 'sainty'), isTrue);
    });

    test('rejects anything else', () {
      expect(confirmsDeletion('', 'sainty'), isFalse);
      expect(confirmsDeletion('@saint', 'sainty'), isFalse);
      expect(confirmsDeletion('@@sainty', 'sainty'), isFalse);
    });
  });

  late FakeAuthRepository auth;
  late _FakeDeletion deletion;

  Future<void> openSettings(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    auth = FakeAuthRepository(signedInStatus);
    deletion = _FakeDeletion(auth);
    final container = await pumpBakasApp(
      tester,
      auth: auth,
      overrides: [accountDeletionProvider.overrideWithValue(deletion)],
    );
    container.read(appRouterProvider).go('/profile');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
  }

  Future<void> openDelete(WidgetTester tester) async {
    await openSettings(tester);
    await tester.ensureVisible(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
  }

  BakasButton deleteButton(WidgetTester tester) =>
      tester.widget(find.widgetWithText(BakasButton, 'Delete forever'));

  testWidgets('the You tab opens Settings with the account rows', (
    tester,
  ) async {
    await openSettings(tester);

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('ACCOUNT'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('Delete account'), findsOneWidget);
  });

  testWidgets('Sign out goes back to Welcome', (tester) async {
    await openSettings(tester);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(auth.signedOut, isTrue);
    expect(auth.accountDeleted, isFalse);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('says what is deleted and asks for the handle', (tester) async {
    await openDelete(tester);

    expect(find.byType(DeleteAccountScreen), findsOneWidget);
    expect(find.text('Delete your account?', findRichText: true), findsOne);
    expect(
      find.text(
        'Your profile, habits and check-ins are deleted from our servers.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Private notes, voice notes, photos, places and moods on this phone '
        'are erased.',
      ),
      findsOneWidget,
    );
    expect(find.text('Type @sainty to confirm', findRichText: true), findsOne);
    // Not true until friends exist (v1.1).
    expect(find.textContaining('Friends'), findsNothing);
  });

  testWidgets('Delete forever stays off until the handle is typed', (
    tester,
  ) async {
    await openDelete(tester);
    expect(deleteButton(tester).onPressed, isNull);

    await tester.enterText(find.byType(TextField), '@someone');
    await tester.pump();
    expect(deleteButton(tester).onPressed, isNull);

    await tester.enterText(find.byType(TextField), '@sainty');
    await tester.pump();
    expect(deleteButton(tester).onPressed, isNotNull);
  });

  testWidgets('deletes the account and lands on Welcome', (tester) async {
    await openDelete(tester);

    await tester.enterText(find.byType(TextField), 'sainty');
    await tester.pump();
    await tester.tap(find.text('Delete forever'));
    await tester.pumpAndSettle();

    expect(auth.accountDeleted, isTrue);
    expect(deletion.deletedUser, 'u1');
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('offline, it says so and keeps the account', (tester) async {
    await openDelete(tester);
    auth.failure = const NetworkFailure();

    await tester.enterText(find.byType(TextField), '@sainty');
    await tester.pump();
    await tester.tap(find.text('Delete forever'));
    await tester.pumpAndSettle();

    expect(
      find.text('You’re offline. Connect to delete your account.'),
      findsOneWidget,
    );
    expect(auth.accountDeleted, isFalse);
    expect(find.byType(DeleteAccountScreen), findsOneWidget);
  });

  testWidgets('Keep my account goes back to Settings', (tester) async {
    await openDelete(tester);

    await tester.tap(find.text('Keep my account'));
    await tester.pumpAndSettle();

    expect(find.byType(DeleteAccountScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });
}
