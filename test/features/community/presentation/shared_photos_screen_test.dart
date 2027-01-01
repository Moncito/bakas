import 'dart:io';

import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/stop_sharing.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/presentation/shared_photos_screen.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_friends_repository.dart';
import '../../../helpers/fake_stop_sharing.dart';
import '../../../helpers/pump_app.dart';

SharedPost _post(String id, String habit, String day) => SharedPost(
  id: id,
  habitId: 'h-$id',
  habitName: habit,
  date: LocalDate.parse(day),
);

void main() {
  late List<StopSharingCall> stopped;
  setUp(() => stopped = []);

  Future<void> open(
    WidgetTester tester,
    FakeFriendsRepository friends, {
    StopSharingResult result = StopSharingResult.done,
    String location = '/profile/settings/shared-photos',
    Locale? locale,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      friends: friends,
      locale: locale,
      overrides: [fakeStopSharing(stopped, result)],
    );
    container.read(appRouterProvider).go(location);
    await tester.pumpAndSettle();
  }

  FakeFriendsRepository two() => FakeFriendsRepository(
    shared: [
      _post('p1', 'Morning run', '2026-12-05'),
      _post('p2', 'Read', '2026-11-30'),
    ],
  );

  testWidgets('Settings › PRIVACY opens the list, the latest first', (
    tester,
  ) async {
    await open(tester, two(), location: '/profile/settings');

    await tester.tap(find.text('Photos you’ve shared'));
    await tester.pumpAndSettle();

    expect(find.byType(SharedPhotosScreen), findsOneWidget);
    expect(find.text('Dec 5, 2026'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Morning run')).dy,
      lessThan(tester.getTopLeft(find.text('Read')).dy),
    );

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('Stop asks first; Cancel keeps it', (tester) async {
    await open(tester, two());

    await tester.tap(find.text('Stop').first);
    await tester.pumpAndSettle();
    expect(
      find.text('Stop sharing this photo?', findRichText: true),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(stopped, isEmpty);
    expect(find.text('Morning run'), findsOneWidget);
  });

  testWidgets('confirmed: the row goes and the photo is taken back', (
    tester,
  ) async {
    await open(tester, two());

    await tester.tap(
      find.bySemanticsLabel('Stop sharing Morning run, Dec 5, 2026'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stop sharing'));
    await tester.pumpAndSettle();

    expect(stopped, [
      (
        habitId: 'h-p1',
        date: LocalDate.parse('2026-12-05'),
        onServer: true,
      ),
    ]);
    expect(find.text('Morning run'), findsNothing);
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Photo no longer shared.'), findsOneWidget);
  });

  testWidgets('offline meanwhile: says it finishes later', (tester) async {
    await open(tester, two(), result: StopSharingResult.whenOnline);

    await tester.tap(find.text('Stop').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stop sharing'));
    await tester.pumpAndSettle();

    expect(find.text('Will stop sharing when you’re online.'), findsOneWidget);
    expect(find.text('Morning run'), findsNothing);
  });

  testWidgets('nothing shared: one line', (tester) async {
    await open(tester, FakeFriendsRepository());

    expect(find.text('You’re not sharing any photos.'), findsOneWidget);
  });

  testWidgets('offline, then Try again', (tester) async {
    final friends = two()..failWith = const SocketException('x');
    await open(tester, friends);
    expect(
      find.text(
        'You’re offline. Seeing what you’ve shared needs a connection.',
      ),
      findsOneWidget,
    );

    friends.failWith = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Morning run'), findsOneWidget);
  });

  testWidgets('another error: a short message', (tester) async {
    await open(tester, two()..failWith = Exception('x'));

    expect(
      find.text('Couldn’t load the photos you’ve shared.'),
      findsOneWidget,
    );
  });

  testWidgets('in Filipino', (tester) async {
    await open(
      tester,
      FakeFriendsRepository(),
      locale: const Locale('fil'),
    );

    expect(find.text('Mga na-share mong litrato'), findsOneWidget);
    expect(find.text('Wala kang naka-share na litrato.'), findsOneWidget);
  });
}
