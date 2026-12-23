import 'dart:io';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/db/tables/shared_photos.dart';
import 'package:bakas/core/links/links.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/network/network_status.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/sync/shared_photo_uploads.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:bakas/features/habits/presentation/check_in_done_screen.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/features/habits/presentation/upload_failed_screen.dart';
import 'package:bakas/shared/widgets/local_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_analytics.dart';
import '../../../helpers/fake_friends_repository.dart';
import '../../../helpers/fake_network_status.dart';
import '../../../helpers/pump_app.dart';

final _today = LocalDate.parse('2026-12-06');

/// In-memory photo store: no disk I/O inside fake-async widget tests.
class _FakePhotoStore extends PhotoStore {
  _FakePhotoStore()
    : super(picker: (_) async => null, root: Directory('/nonexistent'));

  final List<PhotoSource> asked = [];
  final List<String> removed = [];
  int _next = 0;

  /// Camera access was refused earlier.
  bool cameraDenied = false;

  @override
  Future<String?> add(PhotoSource source) async {
    asked.add(source);
    if (cameraDenied && source == PhotoSource.camera) {
      throw const CameraAccessDenied();
    }
    return 'photos/test-${_next++}.jpg';
  }

  @override
  Future<void> remove(String path) async => removed.add(path);
}

void main() {
  late AppDatabase db;
  late String run;
  late String read;
  late String journal;

  setUp(() async {
    db = openTestDatabase();
    Future<String> add(String name, String color) => db.habitsDao.createHabit(
      userId: 'u1',
      name: name,
      icon: 'x',
      color: color,
      now: DateTime.utc(2026),
    );
    run = await add('Morning run', '#E8472A');
    read = await add('Read', '#2AA8E8');
    journal = await add('Journal one line', '#8B5CF6');
    await db.checkInsDao.checkIn(habitId: run, userId: 'u1', date: _today);
  });

  late _FakePhotoStore photos;
  late List<Uri> opened;
  late FakeAnalytics analytics;

  Future<GoRouter> openSheet(
    WidgetTester tester, {
    String? habit,
    PhotoUpload? uploadResult,
    FakeFriendsRepository? friends,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    photos = _FakePhotoStore();
    opened = [];
    analytics = FakeAnalytics();
    final container = await pumpBakasApp(
      tester,
      database: db,
      analytics: analytics,
      friends: friends,
      clock: () => DateTime(2026, 12, 6, 21, 58),
      overrides: [
        photoStoreProvider.overrideWith((ref) async => photos),
        documentsDirectoryProvider.overrideWith(
          (ref) async => Directory('/nonexistent'),
        ),
        openLinkProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
        if (uploadResult != null)
          sharedPhotoUploadsProvider.overrideWith(
            (ref) => SharedPhotoUploads(
              upload: (id, {force = false}) async => uploadResult,
              network: FakeNetworkStatus(NetworkKind.mobile),
              showFailed: (id) =>
                  showUploadFailed(ref.read(appRouterProvider), id),
            ),
          ),
      ],
    );
    final router = container.read(appRouterProvider)
      ..go(habit == null ? '/check-in' : '/check-in?habit=$habit');
    await tester.pumpAndSettle();
    return router;
  }

  Future<List<CheckInRow>> todays(WidgetTester tester) async =>
      (await tester.runAsync(
        () => db.checkInsDao.watchDay('u1', _today).first,
      ))!;

  Finder selected(String label) => find.byWidgetPredicate(
    (w) =>
        w is Semantics &&
        (w.properties.selected ?? false) &&
        w.child != null &&
        find
            .descendant(of: find.byWidget(w), matching: find.text(label))
            .evaluate()
            .isNotEmpty,
  );

  testWidgets('shows the prototype layout over Home', (tester) async {
    await openSheet(tester);

    expect(find.byType(CheckInSheet), findsOneWidget);
    expect(find.byType(HomeScreen), findsOneWidget); // still underneath
    expect(
      find.text('Leave today’s bakas', findRichText: true),
      findsWidgets,
    );
    expect(find.text('Which habit?'), findsOneWidget);
    expect(find.text('Morning run · done'), findsOneWidget);
    expect(find.text('A line for future you'), findsOneWidget);
    expect(find.text('How did today feel?'), findsOneWidget);
    for (final mood in ['Rough', 'Meh', 'Okay', 'Good', 'Great']) {
      expect(find.text(mood), findsOneWidget, reason: mood);
    }
    expect(
      find.text('Note, voice and mood stay on your phone.'),
      findsOneWidget,
    );
    expect(find.text('Light up today'), findsOneWidget);
  });

  testWidgets('preselects the first habit not done today', (tester) async {
    await openSheet(tester);

    expect(selected('Read'), findsOneWidget);
    expect(selected('Morning run · done'), findsNothing);
  });

  testWidgets('?habit= preselects a habit', (tester) async {
    await openSheet(tester, habit: journal);

    expect(selected('Journal one line'), findsOneWidget);
  });

  testWidgets('saves habit, note and mood, then shows Today is lit', (
    tester,
  ) async {
    final router = await openSheet(tester);

    await tester.tap(find.text('Journal one line'));
    await tester.enterText(
      find.byType(TextField),
      '  Long shift pero masaya. ',
    );
    await tester.tap(find.text('Good'));
    await tester.pump();
    await tester.tap(find.text('Light up today'));
    await tester.pumpAndSettle();

    // The sheet makes way for CheckInDone, told what was added.
    expect(find.byType(CheckInSheet), findsNothing);
    expect(find.byType(CheckInDoneScreen), findsOneWidget);
    expect(
      router.routerDelegate.currentConfiguration.uri.queryParameters,
      {'habit': journal, 'note': 'true', 'mood': 'good'},
    );
    final saved = (await todays(
      tester,
    )).singleWhere((c) => c.habitId == journal);
    expect(saved.note, 'Long shift pero masaya.');
    expect(saved.mood, Mood.good);
    // Back on Home: run + journal done.
    await tester.tap(find.text('Back to today'));
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
  });

  testWidgets('a mood can be cleared by tapping it again', (tester) async {
    await openSheet(tester);

    await tester.tap(find.text('Meh'));
    await tester.pump();
    await tester.tap(find.text('Meh'));
    await tester.pump();
    await tester.tap(find.text('Light up today'));
    await tester.pumpAndSettle();

    final saved = (await todays(tester)).singleWhere((c) => c.habitId == read);
    expect(saved.mood, isNull);
    expect(saved.note, isNull);
  });

  testWidgets('Close leaves without saving', (tester) async {
    await openSheet(tester);

    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pumpAndSettle();

    expect(find.byType(CheckInSheet), findsNothing);
    expect(await todays(tester), hasLength(1));
  });

  testWidgets('works in Filipino', (tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      locale: const Locale('fil'),
    );
    container.read(appRouterProvider).go('/check-in');
    await tester.pumpAndSettle();

    expect(find.text('Aling habit?'), findsOneWidget);
    expect(find.text('Pailawan ang araw na ito'), findsOneWidget);
    expect(find.text('Morning run · tapos na'), findsOneWidget);
  });

  group('photo', () {
    Future<void> addPhoto(WidgetTester tester, String source) async {
      await tester.tap(find.text('Photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(source));
      await tester.pumpAndSettle();
    }

    testWidgets('take a photo, then light up today with it', (tester) async {
      await openSheet(tester);

      await addPhoto(tester, 'Take a photo');
      expect(photos.asked, [PhotoSource.camera]);
      expect(find.byType(LocalPhoto), findsOneWidget);
      expect(find.bySemanticsLabel('Remove photo'), findsOneWidget);

      await tester.ensureVisible(find.text('Light up today'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light up today'));
      await tester.pumpAndSettle();

      final saved = (await todays(
        tester,
      )).singleWhere((c) => c.habitId == read);
      expect(saved.photoPath, 'photos/test-0.jpg');
      expect(photos.removed, isEmpty);
    });

    testWidgets('camera turned off: explains and opens Settings', (
      tester,
    ) async {
      await openSheet(tester);
      photos.cameraDenied = true;

      await addPhoto(tester, 'Take a photo');

      expect(find.text('Camera is off for Bakas'), findsOneWidget);
      expect(find.byType(LocalPhoto), findsNothing);
      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();
      expect(opened, [BakasLinks.appSettings]);
      expect(find.text('Camera is off for Bakas'), findsNothing);
    });

    testWidgets('camera turned off: Not now just closes', (tester) async {
      await openSheet(tester);
      photos.cameraDenied = true;

      await addPhoto(tester, 'Take a photo');
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();

      expect(find.text('Camera is off for Bakas'), findsNothing);
      expect(opened, isEmpty);
    });

    testWidgets('choose from your photos', (tester) async {
      await openSheet(tester);

      await addPhoto(tester, 'Choose from your photos');

      expect(photos.asked, [PhotoSource.gallery]);
      expect(find.byType(LocalPhoto), findsOneWidget);
    });

    testWidgets('remove deletes the photo and brings back the tile', (
      tester,
    ) async {
      await openSheet(tester);
      await addPhoto(tester, 'Take a photo');

      await tester.tap(find.bySemanticsLabel('Remove photo'));
      await tester.pumpAndSettle();

      expect(photos.removed, ['photos/test-0.jpg']);
      expect(find.byType(LocalPhoto), findsNothing);
      expect(find.text('Photo'), findsOneWidget);
    });

    testWidgets('a new photo replaces and deletes the previous one', (
      tester,
    ) async {
      await openSheet(tester);
      await addPhoto(tester, 'Take a photo');

      await tester.tap(find.byType(LocalPhoto));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      await tester.pumpAndSettle();

      expect(photos.removed, ['photos/test-0.jpg']);
      await tester.ensureVisible(find.text('Light up today'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light up today'));
      await tester.pumpAndSettle();
      final saved = (await todays(
        tester,
      )).singleWhere((c) => c.habitId == read);
      expect(saved.photoPath, 'photos/test-1.jpg');
    });

    testWidgets('closing without saving deletes the photo', (tester) async {
      await openSheet(tester);
      await addPhoto(tester, 'Take a photo');

      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pumpAndSettle();

      expect(photos.removed, ['photos/test-0.jpg']);
      expect(await todays(tester), hasLength(1)); // only the seeded run
    });
  });

  group('share with friends', () {
    final share = find.text('Share this photo with friends');

    /// The user's profile on this phone, with their grid shared or not.
    Future<void> profile({required bool gridPublic}) =>
        db.profilesDao.applyRemote(
          userId: 'u1',
          displayName: null,
          bio: null,
          squareLight: SquareLight.amber,
          updatedAt: DateTime.utc(2026),
          gridPublic: gridPublic,
        );

    Future<void> addPhoto(WidgetTester tester) async {
      await tester.tap(find.text('Photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      await tester.pumpAndSettle();
    }

    Future<void> submit(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Light up today'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light up today'));
      await tester.pumpAndSettle();
    }

    Future<List<SharedPhotoRow>> shared(WidgetTester tester) async =>
        (await tester.runAsync(() => db.select(db.sharedPhotos).get()))!;

    testWidgets('hidden without a photo', (tester) async {
      await profile(gridPublic: true);
      await openSheet(tester);

      expect(share, findsNothing);
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('hidden when friends can’t see the grid', (tester) async {
      await profile(gridPublic: false);
      await openSheet(tester);
      await addPhoto(tester);

      expect(share, findsNothing);
    });

    testWidgets('off by default under the photo, one toggle for screen '
        'readers', (tester) async {
      final semantics = tester.ensureSemantics();
      await profile(gridPublic: true);
      await openSheet(tester);
      await addPhoto(tester);

      expect(share, findsOneWidget);
      expect(
        find.text(
          'Your followers see it in their feed with the habit and day.',
        ),
        findsOneWidget,
      );
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(
        tester.getSemantics(find.byType(Switch)),
        isSemantics(
          label:
              'Share this photo with friends\n'
              'Your followers see it in their feed with the habit and day.',
          hasToggledState: true,
          isToggled: false,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });

    testWidgets('on: queues the photo for the feed after the check-in', (
      tester,
    ) async {
      await profile(gridPublic: true);
      await openSheet(tester);
      await addPhoto(tester);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      await submit(tester);

      final row = (await shared(tester)).single;
      expect(row.habitId, read);
      expect(row.userId, 'u1');
      expect(row.date, '2026-12-06');
      expect(row.photoPath, 'photos/test-0.jpg');
      expect(row.uploadedAt, isNull);
      expect(analytics.names, contains(AnalyticsEvent.checkInShared));
      // "Friends' activity" is offered once Today is back.
      final prompt = await tester.runAsync(
        () =>
            db.settingsDao.watchValue(SettingsKeys.friendsActivityPrompt).first,
      );
      expect(prompt, 'due');
    });

    testWidgets('on: a real upload failure opens Upload failed over '
        'CheckInDone; Wait for Wi-Fi goes on to Today', (tester) async {
      await profile(gridPublic: true);
      await openSheet(tester, uploadResult: PhotoUpload.failed);
      await addPhoto(tester);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      await submit(tester);
      await tester.pumpAndSettle();

      expect(find.byType(UploadFailedScreen), findsOneWidget);
      expect(find.byType(CheckInDoneScreen), findsOneWidget);
      expect(analytics.names, contains(AnalyticsEvent.uploadFailedShown));

      await tester.tap(find.text('Wait for Wi-Fi'));
      await tester.pumpAndSettle();
      expect(find.byType(UploadFailedScreen), findsNothing);
      expect(find.byType(CheckInDoneScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      // Still queued for Wi-Fi.
      expect((await shared(tester)).single.uploadedAt, isNull);
    });

    testWidgets('on, waiting for Wi-Fi on purpose: no Upload failed', (
      tester,
    ) async {
      await profile(gridPublic: true);
      await openSheet(tester, uploadResult: PhotoUpload.waitingForWifi);
      await addPhoto(tester);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      await submit(tester);
      await tester.pumpAndSettle();

      expect(find.byType(CheckInDoneScreen), findsOneWidget);
      expect(find.byType(UploadFailedScreen), findsNothing);
    });

    testWidgets('off: nothing is shared', (tester) async {
      await profile(gridPublic: true);
      await openSheet(tester);
      await addPhoto(tester);

      await submit(tester);

      expect(await shared(tester), isEmpty);
      expect(analytics.names, isNot(contains(AnalyticsEvent.checkInShared)));
      final saved = (await todays(
        tester,
      )).singleWhere((c) => c.habitId == read);
      expect(saved.photoPath, 'photos/test-0.jpg');
    });

    group('also share to communities', () {
      const gym = Community(
        id: 'c-gym',
        slug: 'gym-rats-ph',
        name: 'Gym rats PH',
        description: 'Lift.',
        topic: 'GYM',
        color: '#3CCF6E',
        joined: true,
      );
      const lakad = Community(
        id: 'c-lakad',
        slug: 'lakad-lang',
        name: 'Lakad lang',
        description: 'Walk.',
        topic: 'WALK',
        color: '#14B8A6',
        joined: true,
      );
      const readers = Community(
        id: 'c-read',
        slug: 'daily-readers',
        name: 'Daily readers',
        description: 'Read.',
        topic: 'READ',
        color: '#FBC433',
      );
      final alsoShare = find.text('ALSO SHARE TO');

      FakeFriendsRepository member() =>
          FakeFriendsRepository(communities: [gym, readers, lakad]);

      testWidgets('shows the joined ones once sharing is on', (tester) async {
        await profile(gridPublic: true);
        await openSheet(tester, friends: member());
        await addPhoto(tester);
        expect(alsoShare, findsNothing);

        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();

        expect(alsoShare, findsOneWidget);
        expect(find.text('Gym rats PH'), findsOneWidget);
        expect(find.text('Lakad lang'), findsOneWidget);
        expect(find.text('Daily readers'), findsNothing);
        expect(
          find.text('Members see it even if they don’t follow you.'),
          findsOneWidget,
        );
        expect(selected('Gym rats PH'), findsNothing);
      });

      testWidgets('queues the picked communities with the photo', (
        tester,
      ) async {
        await profile(gridPublic: true);
        await openSheet(tester, friends: member());
        await addPhoto(tester);
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Gym rats PH'));
        await tester.tap(find.text('Gym rats PH'));
        await tester.pumpAndSettle();
        expect(selected('Gym rats PH'), findsOneWidget);
        // Picked and unpicked again.
        await tester.tap(find.text('Lakad lang'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lakad lang'));
        await tester.pumpAndSettle();
        await submit(tester);

        final row = (await shared(tester)).single;
        expect(communityIdsOf(row.communityIds), ['c-gym']);
        expect(
          analytics.names,
          contains(AnalyticsEvent.checkInSharedToCommunities),
        );
      });

      testWidgets('none picked: followers only', (tester) async {
        await profile(gridPublic: true);
        await openSheet(tester, friends: member());
        await addPhoto(tester);
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        await submit(tester);

        expect(
          communityIdsOf((await shared(tester)).single.communityIds),
          isEmpty,
        );
        expect(
          analytics.names,
          isNot(contains(AnalyticsEvent.checkInSharedToCommunities)),
        );
      });

      testWidgets('offline: no row, sharing with friends still works', (
        tester,
      ) async {
        await profile(gridPublic: true);
        await openSheet(
          tester,
          friends: member()..failWith = const SocketException('offline'),
        );
        await addPhoto(tester);
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();

        expect(alsoShare, findsNothing);
        await submit(tester);
        expect(await shared(tester), hasLength(1));
      });
    });

    testWidgets('removing the photo turns it back off', (tester) async {
      await profile(gridPublic: true);
      await openSheet(tester);
      await addPhoto(tester);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Remove photo'));
      await tester.pumpAndSettle();
      expect(share, findsNothing);
      await addPhoto(tester);

      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      await submit(tester);
      expect(await shared(tester), isEmpty);
    });
  });
}
