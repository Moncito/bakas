import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/auth/presentation/splash_screen.dart';
import 'package:bakas/features/auth/presentation/welcome_screen.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/features/onboarding/presentation/username_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/pump_app.dart';

/// Splash plays for 1.2 s; past this it has moved on.
const _played = Duration(milliseconds: 1300);

/// Long enough for the page transition after Splash.
const _transition = Duration(seconds: 1);

void main() {
  Future<ProviderContainer> coldStart(
    WidgetTester tester, {
    AuthStatus status = signedInStatus,
    bool reduceMotion = false,
  }) => pumpBakasApp(
    tester,
    status: status,
    splash: true,
    reduceMotion: reduceMotion,
    settle: false,
  );

  // Without Reduce Motion pumpAndSettle can't be used: Home's grid pulses
  // forever. Fixed pumps instead.

  testWidgets('a cold start shows Splash, then Home when signed in', (
    tester,
  ) async {
    await coldStart(tester);

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('bakas'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);

    await tester.pump(_played);
    await tester.pump(_transition);
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('signed out, Splash continues to Welcome', (tester) async {
    await coldStart(tester, status: const AuthStatus.signedOut());
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pump(_played);
    await tester.pump(_transition);
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('without a username, Splash continues to Username', (
    tester,
  ) async {
    await coldStart(tester, status: needsUsernameStatus);

    await tester.pump(_played);
    await tester.pump(_transition);
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(UsernameScreen), findsOneWidget);
  });

  testWidgets('a tap anywhere skips it', (tester) async {
    await coldStart(tester);
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byType(SplashScreen));
    await tester.pump();
    await tester.pump(_transition);
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('with Reduce Motion it continues at once', (tester) async {
    await coldStart(tester, reduceMotion: true);
    expect(find.byType(SplashScreen), findsOneWidget);
    // The final frame: the wordmark is already in.
    expect(find.text('bakas'), findsOneWidget);

    await tester.pump();
    await tester.pump();
    expect(find.byType(HomeScreen), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('is labeled for screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await coldStart(tester);

    expect(find.bySemanticsLabel('Bakas. Tap to continue.'), findsOneWidget);

    await tester.pump(_played);
    await tester.pump(_transition);
    semantics.dispose();
  });

  testWidgets('does not show again in the same run', (tester) async {
    final container = await coldStart(tester);
    await tester.pump(_played);
    await tester.pump(_transition);
    expect(container.read(showSplashProvider), isFalse);

    // A new router in the same run (e.g. rebuilt) starts on Home.
    container.invalidate(appRouterProvider);
    await tester.pump();
    await tester.pump(_transition);
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
