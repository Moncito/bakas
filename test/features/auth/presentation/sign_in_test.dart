import 'package:bakas/core/links/links.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/auth/presentation/email_code_screen.dart';
import 'package:bakas/features/auth/presentation/email_entry_screen.dart';
import 'package:bakas/features/auth/presentation/welcome_screen.dart';
import 'package:bakas/features/onboarding/presentation/username_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late FakeAuthRepository auth;
  late List<Uri> opened;

  setUp(() {
    auth = FakeAuthRepository();
    opened = [];
  });

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpBakasApp(
      tester,
      auth: auth,
      overrides: [
        openLinkProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
    );
  }

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<InkWell>(find.widgetWithText(InkWell, label)).onTap != null;

  Future<void> toEmailEntry(WidgetTester tester) async {
    await open(tester);
    await tester.tap(find.text('Continue with email'));
    await tester.pumpAndSettle();
  }

  Future<void> toEmailCode(WidgetTester tester) async {
    await toEmailEntry(tester);
    await tester.enterText(find.byType(TextField), ' sainty@email.com ');
    await tester.pump();
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
  }

  /// Leaves the screen so the resend countdown timer is cancelled.
  Future<void> closeApp(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  group('Welcome', () {
    testWidgets('signed-out users see the wordmark and email sign-in', (
      tester,
    ) async {
      await open(tester);

      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.text('bakas'), findsOneWidget);
      expect(find.textContaining('Build habits.'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Bakas: a grid with one square lit'),
        findsOneWidget,
      );
      // Google and Apple wait on native sign-in.
      expect(find.textContaining('Google'), findsNothing);
      expect(find.textContaining('Apple'), findsNothing);
    });

    testWidgets('the Terms and Privacy Policy links open their pages', (
      tester,
    ) async {
      await open(tester);

      expect(
        find.text(
          'By continuing you agree to the Terms and Privacy Policy.',
          findRichText: true,
        ),
        findsOneWidget,
      );
      await tester.tapOnText(find.textRange.ofSubstring('Terms'));
      await tester.tapOnText(find.textRange.ofSubstring('Privacy Policy'));

      expect(opened, [BakasLinks.terms, BakasLinks.privacy]);
    });

    testWidgets('Continue with email opens EmailEntry', (tester) async {
      await toEmailEntry(tester);

      expect(find.byType(EmailEntryScreen), findsOneWidget);
      expect(
        find.text('New here? The same code creates your account.'),
        findsOneWidget,
      );
    });
  });

  group('EmailEntry', () {
    testWidgets('Send code is off until something is typed', (tester) async {
      await toEmailEntry(tester);

      expect(enabled(tester, 'Send code'), isFalse);
      await tester.enterText(find.byType(TextField), 'a');
      await tester.pump();
      expect(enabled(tester, 'Send code'), isTrue);
    });

    testWidgets('a malformed address is caught before sending', (
      tester,
    ) async {
      await toEmailEntry(tester);

      await tester.enterText(find.byType(TextField), 'sainty@email');
      await tester.pump();
      await tester.tap(find.text('Send code'));
      await tester.pump();

      expect(find.text('That email doesn’t look right.'), findsOneWidget);
      expect(auth.codesSentTo, isEmpty);
    });

    testWidgets('sends the code and shows where it went', (tester) async {
      await toEmailCode(tester);

      expect(auth.codesSentTo, ['sainty@email.com']);
      expect(find.byType(EmailCodeScreen), findsOneWidget);
      expect(
        find.textContaining(
          'We sent a code to sainty@email.com.',
          findRichText: true,
        ),
        findsOneWidget,
      );
      await closeApp(tester);
    });

    testWidgets('offline, it says so and stays', (tester) async {
      auth.failure = const NetworkFailure();
      await toEmailEntry(tester);

      await tester.enterText(find.byType(TextField), 'sainty@email.com');
      await tester.pump();
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();

      expect(
        find.text('You’re offline. Connect and try again.'),
        findsOneWidget,
      );
      expect(find.byType(EmailEntryScreen), findsOneWidget);
    });

    testWidgets('too many tries asks to wait', (tester) async {
      auth.failure = const RateLimited();
      await toEmailEntry(tester);

      await tester.enterText(find.byType(TextField), 'sainty@email.com');
      await tester.pump();
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();

      expect(
        find.text('Too many tries. Wait a minute, then try again.'),
        findsOneWidget,
      );
    });

    testWidgets('back returns to Welcome', (tester) async {
      await toEmailEntry(tester);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();

      expect(find.byType(WelcomeScreen), findsOneWidget);
    });
  });

  group('EmailCode', () {
    testWidgets('the right code signs in and moves on to Username', (
      tester,
    ) async {
      await toEmailCode(tester);

      await tester.enterText(
        find.byType(TextField),
        FakeAuthRepository.validCode,
      );
      await tester.pumpAndSettle();

      expect(auth.currentStatus, isA<NeedsUsername>());
      expect(find.byType(UsernameScreen), findsOneWidget);
    });

    testWidgets('shows typed digits in the boxes', (tester) async {
      await toEmailCode(tester);

      await tester.enterText(find.byType(TextField), '482');
      await tester.pump();

      for (final digit in ['4', '8', '2']) {
        expect(find.text(digit), findsOneWidget);
      }
      expect(enabled(tester, 'Verify'), isFalse);
      await closeApp(tester);
    });

    testWidgets('only digits are taken', (tester) async {
      await toEmailCode(tester);

      await tester.enterText(find.byType(TextField), '4a8-2');
      await tester.pump();

      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '482',
      );
      await closeApp(tester);
    });

    testWidgets('a wrong code is explained and cleared', (tester) async {
      await toEmailCode(tester);

      await tester.enterText(find.byType(TextField), '000000');
      await tester.pumpAndSettle();

      expect(
        find.text('That code didn’t work. Check it, or send a new one.'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(auth.currentStatus, isA<SignedOut>());
      await closeApp(tester);
    });

    testWidgets('a new code can be sent after the countdown', (tester) async {
      await toEmailCode(tester);

      expect(find.text('RESEND IN 1:00'), findsOneWidget);
      await tester.pump(const Duration(seconds: 18));
      expect(find.text('RESEND IN 0:42'), findsOneWidget);
      expect(find.text('Send a new code'), findsNothing);

      await tester.pump(const Duration(seconds: 42));
      await tester.tap(find.text('Send a new code'));
      await tester.pump();

      expect(auth.codesSentTo, ['sainty@email.com', 'sainty@email.com']);
      expect(find.text('New code sent.'), findsOneWidget);
      expect(find.text('RESEND IN 1:00'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('back returns to EmailEntry', (tester) async {
      await toEmailCode(tester);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();

      expect(find.byType(EmailEntryScreen), findsOneWidget);
    });
  });
}
