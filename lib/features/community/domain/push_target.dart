import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/utils/local_date.dart';

/// Where a tapped notification leads.
typedef PushTarget = ({AppRoute route, Map<String, String> pathParameters});

final _username = RegExp(r'^[a-z0-9_]{3,20}$');

/// The screen for a notification's [data] (`messages.ts` in the `push` Edge
/// Function): a groove opens the photo's day, a follow the follower's
/// profile. Null for anything else.
PushTarget? pushTarget(Map<String, Object?> data) {
  switch (data) {
    case {'kind': 'groove', 'date': final String date}:
      try {
        return (
          route: AppRoute.day,
          pathParameters: {RouteParams.date: LocalDate.parse(date).iso},
        );
      } on FormatException {
        return null;
      }
    case {'kind': 'follow', 'username': final String username}
        when _username.hasMatch(username):
      return (
        route: AppRoute.friendProfile,
        pathParameters: {RouteParams.username: username},
      );
    default:
      return null;
  }
}
