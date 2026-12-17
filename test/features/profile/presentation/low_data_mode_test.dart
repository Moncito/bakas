import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/settings/low_data_mode.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_analytics.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late FakeAnalytics analytics;

  setUp(() {
    db = openTestDatabase();
    analytics = FakeAnalytics();
  });

  Future<void> openSettings(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      analytics: analytics,
    );
    container.read(appRouterProvider).go('/profile/settings');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  final toggle = find.descendant(
    of: find.byType(LowDataModeRow),
    matching: find.byType(Switch),
  );

  testWidgets('first in DATA, above Import past photos, with its sub line', (
    tester,
  ) async {
    await openSettings(tester);

    expect(find.text('Low-data mode'), findsOneWidget);
    expect(find.text('Compress photos, upload on Wi-Fi'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(LowDataModeRow)).dy,
      lessThan(tester.getTopLeft(find.text('Import past photos')).dy),
    );
  });

  testWidgets('on by default', (tester) async {
    await openSettings(tester);

    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(await tester.runAsync(() => readLowDataMode(db)), isTrue);
  });

  testWidgets('turning it off saves it and is tracked; back on again', (
    tester,
  ) async {
    await openSettings(tester);

    await tester.tap(toggle);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(await tester.runAsync(() => readLowDataMode(db)), isFalse);
    expect(analytics.names, contains(AnalyticsEvent.lowDataModeChanged));

    await tester.tap(toggle);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(await tester.runAsync(() => readLowDataMode(db)), isTrue);
  });

  testWidgets('one toggle for screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await openSettings(tester);

    expect(
      tester.getSemantics(toggle),
      isSemantics(
        label: 'Low-data mode\nCompress photos, upload on Wi-Fi',
        hasToggledState: true,
        isToggled: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
  });
}
