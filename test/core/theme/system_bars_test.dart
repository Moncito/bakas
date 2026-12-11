import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/auth/presentation/welcome_screen.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  test('light icons on dark screens, dark icons on light ones', () {
    final dark = systemBarsFor(Brightness.dark);
    expect(dark.statusBarIconBrightness, Brightness.light);
    expect(dark.statusBarBrightness, Brightness.dark);
    expect(dark.systemNavigationBarIconBrightness, Brightness.light);
    expect(dark.statusBarColor, Colors.transparent);

    final light = systemBarsFor(Brightness.light);
    expect(light.statusBarIconBrightness, Brightness.dark);
    expect(light.statusBarBrightness, Brightness.light);
    expect(light.systemNavigationBarIconBrightness, Brightness.dark);
  });

  Brightness? statusIcons() =>
      SystemChrome.latestStyle?.statusBarIconBrightness;

  testWidgets('Welcome is dark, so its status bar icons are light at noon', (
    tester,
  ) async {
    await pumpBakasApp(tester, status: const AuthStatus.signedOut());
    expect(find.byType(WelcomeScreen), findsOneWidget);

    expect(statusIcons(), Brightness.light);
  });

  testWidgets('Home by day has dark status bar icons', (tester) async {
    await pumpBakasApp(tester);
    expect(find.byType(HomeScreen), findsOneWidget);

    expect(statusIcons(), Brightness.dark);
  });

  testWidgets('Home at night has light status bar icons', (tester) async {
    await pumpBakasApp(tester, clock: () => DateTime(2026, 12, 6, 23));
    expect(find.byType(HomeScreen), findsOneWidget);

    expect(statusIcons(), Brightness.light);
  });
}
