import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/features/memories/data/gallery_import.dart';
import 'package:bakas/features/onboarding/presentation/permissions_screen.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_analytics.dart';
import '../../../helpers/pump_app.dart';

/// Answers the import without the photo picker or Drift (the real import
/// has its own tests).
class _FakeImport extends Fake implements GalleryImport {
  _FakeImport(this.answer);

  /// What [run] does: returns a result (or null), or throws.
  final FutureOr<ImportResult?> Function() answer;
  final List<String> users = [];

  @override
  Future<ImportResult?> run(String userId) async {
    users.add(userId);
    return answer();
  }
}

void main() {
  late AppDatabase db;
  late FakeAnalytics analytics;
  late _FakeImport import;

  setUp(() {
    db = openTestDatabase();
    analytics = FakeAnalytics();
    import = _FakeImport(() => (photos: 12, days: 9, skipped: 1));
  });

  Future<GoRouter> open(
    WidgetTester tester, {
    String location = '/onboarding/permissions',
    bool importPrompt = false,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      analytics: analytics,
      importPrompt: importPrompt,
      overrides: [galleryImportProvider.overrideWithValue(import)],
    );
    final router = container.read(appRouterProvider)..go(location);
    await tester.pumpAndSettle();
    return router;
  }

  /// The first button, "Choose photos" (its label hides while loading).
  BakasButton choose(WidgetTester tester) =>
      tester.widget(find.byType(BakasButton).first);

  testWidgets('says exactly what importing means', (tester) async {
    await open(tester);

    expect(find.byType(PermissionsScreen), findsOneWidget);
    expect(
      find.text('Fill your grid with past days?', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Only the photos you pick'), findsOneWidget);
    expect(
      find.text('You choose which photos. We never scan your whole gallery.'),
      findsOneWidget,
    );
    expect(find.text('Stays on your phone'), findsOneWidget);
    expect(find.text('Your streak stays honest'), findsOneWidget);
    expect(
      find.text('Imported days show as memories, not habit check-ins.'),
      findsOneWidget,
    );
    expect(find.text('Maybe later'), findsOneWidget);
  });

  testWidgets('opening it counts as offered, so it never opens by itself '
      'again', (tester) async {
    await open(tester);

    final offered = await tester.runAsync(
      () => db.settingsDao.watchValue(importOfferedKey('u1')).first,
    );
    expect(offered, 'true');
  });

  testWidgets('imports the picked photos, then goes on to Today', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.text('Choose photos'));
    await tester.pumpAndSettle();

    expect(import.users, ['u1']);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(analytics.last(AnalyticsEvent.photosImported), {
      'photos': 12,
      'days': 9,
    });
  });

  testWidgets('picking nothing stays, without an error', (tester) async {
    import = _FakeImport(() => null);
    await open(tester);

    await tester.tap(find.text('Choose photos'));
    await tester.pumpAndSettle();

    expect(find.byType(PermissionsScreen), findsOneWidget);
    expect(choose(tester).onPressed, isNotNull);
    expect(analytics.names, isNot(contains(AnalyticsEvent.photosImported)));
  });

  testWidgets('says so when no picked photo could be placed', (tester) async {
    import = _FakeImport(() => (photos: 0, days: 0, skipped: 3));
    await open(tester);

    await tester.tap(find.text('Choose photos'));
    await tester.pumpAndSettle();

    expect(find.byType(PermissionsScreen), findsOneWidget);
    expect(
      find.text(
        'None of those photos had a date we could read, or they’re '
        'already in your memories.',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
  });

  testWidgets('says so when the import fails', (tester) async {
    import = _FakeImport(() => throw const FileSystemExceptionStub());
    await open(tester);

    await tester.tap(find.text('Choose photos'));
    await tester.pumpAndSettle();

    expect(find.byType(PermissionsScreen), findsOneWidget);
    expect(
      find.text(
        'Couldn’t bring those photos in. Try again.',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(choose(tester).onPressed, isNotNull);
  });

  testWidgets('shows it is working while photos come in', (tester) async {
    final done = Completer<ImportResult?>();
    import = _FakeImport(() => done.future);
    await open(tester);

    await tester.tap(find.text('Choose photos'));
    await tester.pump();
    expect(choose(tester).loading, isTrue);
    expect(choose(tester).onPressed, isNull);

    done.complete(null);
    await tester.pumpAndSettle();
    expect(choose(tester).loading, isFalse);
  });

  testWidgets('Maybe later goes on to Today', (tester) async {
    await open(tester);

    await tester.tap(find.text('Maybe later'));
    await tester.pumpAndSettle();

    expect(import.users, isEmpty);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('offered once after a check-in, before Today', (tester) async {
    final run = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'x',
      color: '#E8472A',
      now: DateTime.utc(2026),
    );
    await open(
      tester,
      location: '/check-in/done?habit=$run',
      importPrompt: true,
    );

    await tester.tap(find.text('Back to today'));
    await tester.pumpAndSettle();

    expect(find.byType(PermissionsScreen), findsOneWidget);
  });

  testWidgets('Settings › Import past photos opens it, and back returns', (
    tester,
  ) async {
    await open(tester, location: '/profile/settings');

    expect(find.text('DATA'), findsOneWidget);
    await tester.tap(find.text('Import past photos'));
    await tester.pumpAndSettle();
    expect(find.byType(PermissionsScreen), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('from Settings, an import returns to Settings', (tester) async {
    await open(tester, location: '/profile/settings');
    await tester.tap(find.text('Import past photos'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choose photos'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
  });
}

/// Any failure while importing.
class FileSystemExceptionStub implements Exception {
  const FileSystemExceptionStub();
}
