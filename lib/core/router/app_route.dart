/// Every navigable screen in Bakas, named after its design artboard
/// (PROJECT_PLAN.md §2A).
///
/// Screen *states* (EmptyHome, ErrorState, Offline, Skeleton, Night,
/// EmptyMemories, EmptyFeed) are not routes; they render inside their screen.
///
/// Navigate by name so paths can change without touching call sites:
/// `context.goNamed(AppRoute.habitDetail.name, pathParameters: {...})`.
enum AppRoute {
  // Get started
  splash,
  welcome,
  emailEntry,
  emailCode,
  authCallback,
  username,
  firstHabit,
  firstSquare,
  permissions,

  // Daily loop
  home,
  checkIn,
  camera,
  voiceRecord,

  /// What the phone's location is for, before the system prompt; no
  /// artboard of its own (it uses the layout of Permissions).
  placeIntro,
  checkInDone,

  /// A shared photo that didn't upload (prototype ErrorState, "Upload
  /// failed"); a sheet over whatever is open.
  uploadFailed,
  streakBroken,
  night,

  // Habits
  createHabit,
  habitDetail,
  editHabit,

  // Memories
  memories,
  timeDial,
  day,

  // You
  profile,
  editProfile,
  settings,
  deleteAccount,
  communityGuidelines,

  /// Settings › Blocked people; no artboard of its own.
  blockedPeople,

  /// Settings › Photos you've shared; no artboard of its own.
  sharedPhotos,

  // Friends (v1.1)
  feed,
  findFriends,
  friendProfile,

  /// A community's page (prototype CommunityDetail; EmptyCommunity is its
  /// empty state).
  community,
}

/// Path parameter keys shared by the router and call sites.
abstract final class RouteParams {
  /// Habit primary key.
  static const String habitId = 'habitId';

  /// Calendar date in ISO-8601 form, `yyyy-MM-dd`.
  static const String date = 'date';

  /// Public username, without the `@`.
  static const String username = 'username';

  /// A queued shared photo's id (the `shared_photos` outbox row).
  static const String sharedPhotoId = 'sharedPhotoId';

  /// A community's address (`gym-rats-ph`).
  static const String slug = 'slug';
}
