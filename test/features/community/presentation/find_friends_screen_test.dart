import 'dart:io';

import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/presentation/find_friends_screen.dart';
import 'package:bakas/shared/widgets/profile_square.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/fake_friends_repository.dart';
import '../../../helpers/pump_app.dart';

const _bea = PublicProfile(
  userId: 'u2',
  username: 'beasantos',
  displayName: 'Bea Santos',
  squareLight: SquareLight.coral,
);
const _ben = PublicProfile(userId: 'u3', username: 'benjie');
const _migo = PublicProfile(
  userId: 'u4',
  username: 'migoreyes',
  displayName: 'Migo Reyes',
);

void main() {
  late GoRouter router;
  late FakeFriendsRepository friends;

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester, friends: friends);
    router = container.read(appRouterProvider)..go('/feed/find');
    await tester.pumpAndSettle();
  }

  /// Types [text] and waits out the debounce.
  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(findFriendsDebounce);
    await tester.pumpAndSettle();
  }

  setUp(() => friends = FakeFriendsRepository(people: [_bea, _ben, _migo]));

  testWidgets('starts with a hint and a focused field', (tester) async {
    await open(tester);

    expect(find.text('Find friends'), findsOneWidget);
    expect(
      find.text('Search by username to find your barkada.'),
      findsOneWidget,
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.autofocus, isTrue);
    expect(field.autocorrect, isFalse);
    expect(field.textInputAction, TextInputAction.search);
  });

  testWidgets('finds people by prefix, with @ and capitals', (tester) async {
    await open(tester);

    await search(tester, '@BE');

    expect(find.text('Bea Santos'), findsOneWidget);
    expect(find.text('@beasantos'), findsOneWidget);
    // No display name: the @username is the name.
    expect(find.text('@benjie'), findsOneWidget);
    expect(find.text('Migo Reyes'), findsNothing);
    expect(find.byType(ProfileSquare), findsNWidgets(2));
    expect(
      tester.widget<ProfileSquare>(find.byType(ProfileSquare).first).light,
      SquareLight.coral,
    );

    await search(tester, '');
    expect(
      find.text('Search by username to find your barkada.'),
      findsOneWidget,
    );
    expect(find.byType(ProfileSquare), findsNothing);
  });

  testWidgets('waits for typing to pause before searching', (tester) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), 'migo');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Migo Reyes'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'migor');
    await tester.pump(const Duration(milliseconds: 200));
    // 300 ms since "migo", but only 200 since "migor".
    expect(find.text('Migo Reyes'), findsNothing);

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.text('Migo Reyes'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('tapping someone opens their profile', (tester) async {
    await open(tester);
    await search(tester, 'bea');

    await tester.tap(find.text('Bea Santos'));
    await tester.pumpAndSettle();

    final state = router.state;
    expect(state.uri.path, '/feed/u/beasantos');
    expect(state.name, AppRoute.friendProfile.name);
    expect(state.pathParameters[RouteParams.username], 'beasantos');
  });

  testWidgets('says when no one has that username', (tester) async {
    await open(tester);

    await search(tester, 'zzz');

    expect(find.text('No one with that username yet.'), findsOneWidget);
  });

  testWidgets('offline', (tester) async {
    friends.failWith = const SocketException('x');
    await open(tester);

    await search(tester, 'bea');

    expect(
      find.text('You’re offline. Searching needs a connection.'),
      findsOneWidget,
    );
    expect(find.text('Bea Santos'), findsNothing);
  });

  testWidgets('another error', (tester) async {
    friends.failWith = Exception('boom');
    await open(tester);

    await search(tester, 'bea');

    expect(find.text('Couldn’t search. Try again.'), findsOneWidget);
  });

  testWidgets('back returns to the Friends tab', (tester) async {
    await open(tester);

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/feed');
  });
}
