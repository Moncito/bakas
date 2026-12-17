import 'dart:io';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/network/network_status.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/sync/shared_photo_uploads.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/habits/presentation/habit_detail_screen.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/features/habits/presentation/upload_failed_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_analytics.dart';
import '../../../helpers/fake_network_status.dart';
import '../../../helpers/pump_app.dart';

/// Lets real file and database reads finish (the photo's size).
Future<void> settleIo(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  late AppDatabase db;
  late String habit;
  late Directory documents;
  late FakeAnalytics analytics;
  late FakeNetworkStatus network;

  /// What each upload attempt returns, in order.
  late List<PhotoUpload> results;
  late List<bool> forced;
  late ProviderContainer container;

  setUp(() async {
    db = openTestDatabase();
    habit = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'move',
      color: '#E8472A',
      now: DateTime.utc(2026),
    );
    await db.checkInsDao.checkIn(
      habitId: habit,
      userId: 'u1',
      date: LocalDate.parse('2026-12-06'),
      photoPath: 'photos/a.jpg',
    );
    await db.sharedPhotosDao.share(
      userId: 'u1',
      habitId: habit,
      date: LocalDate.parse('2026-12-06'),
      photoPath: 'photos/a.jpg',
      id: () => 'p1',
    );
    // A 1.2 MB private copy.
    documents = Directory.systemTemp.createTempSync('bakas_upload_failed');
    Directory('${documents.path}/photos').createSync();
    File('${documents.path}/photos/a.jpg').writeAsBytesSync(
      List.filled(1200000, 0),
    );
    addTearDown(() => documents.deleteSync(recursive: true));
    analytics = FakeAnalytics();
    network = FakeNetworkStatus(NetworkKind.mobile);
    results = [];
    forced = [];
  });

  /// Opens Home, then Upload failed for `p1` after [first] failed, as
  /// SharedPhotoUploads would.
  Future<GoRouter> open(
    WidgetTester tester, {
    PhotoUpload first = PhotoUpload.timedOut,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    results = [first, ...results];
    container = await pumpBakasApp(
      tester,
      database: db,
      analytics: analytics,
      network: network,
      overrides: [
        documentsDirectoryProvider.overrideWith((ref) async => documents),
        sharedPhotoUploadsProvider.overrideWith(
          (ref) => SharedPhotoUploads(
            upload: (id, {force = false}) async {
              forced.add(force);
              return results.removeAt(0);
            },
            network: network,
            showFailed: (id) =>
                showUploadFailed(ref.read(appRouterProvider), id),
          ),
        ),
      ],
    );
    final router = container.read(appRouterProvider)
      ..goNamed('habitDetail', pathParameters: {'habitId': habit});
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => container.read(sharedPhotoUploadsProvider)!.afterCheckIn('p1'),
    );
    await settleIo(tester);
    return router;
  }

  testWidgets('shows the copy, the photo and why it failed', (tester) async {
    await open(tester);

    expect(find.byType(UploadFailedScreen), findsOneWidget);
    expect(find.text('Your photo didn’t upload.'), findsOneWidget);
    expect(
      find.text(
        'Don’t worry — your bakas for today is saved and your square is lit. '
        'Only the photo is waiting. We’ll try again on Wi-Fi.',
      ),
      findsOneWidget,
    );
    expect(find.text('Morning run · 1.2 MB'), findsOneWidget);
    expect(find.text('FAILED · WEAK SIGNAL'), findsOneWidget);
    expect(find.text('ERROR CODE · UPLOAD_TIMEOUT'), findsOneWidget);
    expect(find.text('Wait for Wi-Fi'), findsOneWidget);
    expect(find.text('Retry now'), findsOneWidget);
    expect(analytics.names, contains(AnalyticsEvent.uploadFailedShown));
  });

  testWidgets('a server error says so', (tester) async {
    await open(tester, first: PhotoUpload.failed);

    expect(find.text('FAILED'), findsOneWidget);
    expect(find.text('ERROR CODE · SERVER'), findsOneWidget);
  });

  testWidgets('Wait for Wi-Fi closes it, back where it opened', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.text('Wait for Wi-Fi'));
    await tester.pumpAndSettle();

    expect(find.byType(UploadFailedScreen), findsNothing);
    expect(find.byType(HabitDetailScreen), findsOneWidget);
    expect(forced, [false]);
  });

  testWidgets('Retry now uploads on mobile data and closes with a note', (
    tester,
  ) async {
    results = [PhotoUpload.uploaded];
    await open(tester);

    await tester.tap(find.text('Retry now'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(forced, [false, true]);
    expect(find.byType(UploadFailedScreen), findsNothing);
    expect(find.text('Photo shared.'), findsOneWidget);
    expect(analytics.names, contains(AnalyticsEvent.uploadRetried));
  });

  testWidgets('Retry now failing again stays, with the new reason', (
    tester,
  ) async {
    results = [PhotoUpload.offline];
    await open(tester);
    expect(find.text('FAILED · WEAK SIGNAL'), findsOneWidget);

    await tester.tap(find.text('Retry now'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(UploadFailedScreen), findsOneWidget);
    expect(find.text('FAILED · NO CONNECTION'), findsOneWidget);
    expect(find.text('ERROR CODE · NETWORK'), findsOneWidget);
  });

  testWidgets('shows once per photo', (tester) async {
    results = [PhotoUpload.failed];
    final router = await open(tester);
    await tester.tap(find.text('Wait for Wi-Fi'));
    await tester.pumpAndSettle();

    await tester.runAsync(
      () => container.read(sharedPhotoUploadsProvider)!.afterCheckIn('p1'),
    );
    await tester.pumpAndSettle();

    expect(find.byType(UploadFailedScreen), findsNothing);
    expect(router.state.name, 'habitDetail');
  });

  testWidgets('opened with no reason known (a restored link)', (tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      overrides: [
        documentsDirectoryProvider.overrideWith((ref) async => documents),
      ],
    );
    container.read(appRouterProvider).go('/upload-failed/p1');
    await settleIo(tester);

    expect(find.byType(UploadFailedScreen), findsOneWidget);
    expect(find.text('FAILED'), findsOneWidget);
    expect(find.textContaining('ERROR CODE'), findsNothing);

    await tester.tap(find.text('Wait for Wi-Fi'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
