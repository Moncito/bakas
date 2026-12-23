import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/features/community/domain/push_target.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a groove leads to the day of the photo', () {
    final target = pushTarget({'kind': 'groove', 'date': '2026-12-05'})!;
    expect(target.route, AppRoute.day);
    expect(target.pathParameters, {RouteParams.date: '2026-12-05'});
  });

  test('a follow leads to the follower', () {
    final target = pushTarget({'kind': 'follow', 'username': 'bea_s'})!;
    expect(target.route, AppRoute.friendProfile);
    expect(target.pathParameters, {RouteParams.username: 'bea_s'});
  });

  test('anything else leads nowhere', () {
    for (final data in <Map<String, Object?>>[
      {},
      {'kind': 'news'},
      {'kind': 'groove'},
      {'kind': 'groove', 'date': ''},
      {'kind': 'groove', 'date': 'soon'},
      {'kind': 'follow', 'username': '../settings'},
      {'kind': 'follow', 'username': 7},
    ]) {
      expect(pushTarget(data), isNull, reason: '$data');
    }
  });
}
