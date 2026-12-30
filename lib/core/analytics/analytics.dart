import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

/// The events Bakas sends (PROJECT_PLAN §6.4): the sign-up → first check-in
/// funnel and retention. Each carries only its name, the anonymous account
/// id and yes/no, count or fixed-choice properties — never anything the
/// user typed, photographed or felt.
abstract final class AnalyticsEvent {
  static const String signedUp = 'signed_up';
  static const String habitCreated = 'habit_created';
  static const String checkedIn = 'checked_in';

  /// A check-in photo shared with friends (the check-in sheet's switch).
  static const String checkInShared = 'check_in_shared';
  static const String dayOpened = 'day_opened';
  static const String timeDialUsed = 'time_dial_used';
  static const String nightAnswered = 'night_answered';
  static const String reminderTurnedOn = 'reminder_turned_on';

  /// "Friends' activity" notifications turned on.
  static const String friendsActivityTurnedOn = 'friends_activity_turned_on';

  /// "On this day" notifications turned on.
  static const String onThisDayTurnedOn = 'on_this_day_turned_on';
  static const String dataExported = 'data_exported';
  static const String photosImported = 'photos_imported';
  static const String accountDeleted = 'account_deleted';

  /// Followed (`following: true`) or unfollowed (`false`) someone.
  static const String followed = 'followed';

  /// Grooved a friend's post (not sent when taking a groove back).
  static const String grooved = 'grooved';

  /// Hid a post from the feed (just for the viewer).
  static const String postHidden = 'post_hidden';

  /// Reported a post, with its `reason` (a `ReportReason` name).
  static const String postReported = 'post_reported';

  /// Blocked someone.
  static const String userBlocked = 'user_blocked';

  /// Unblocked someone.
  static const String userUnblocked = 'user_unblocked';

  /// Settings › "Low-data mode" turned on (`on: true`) or off (`false`).
  static const String lowDataModeChanged = 'low_data_mode_changed';

  /// The "Upload failed" screen opened, with its `reason` (an
  /// `UploadFailure` name).
  static const String uploadFailedShown = 'upload_failed_shown';

  /// "Retry now" on Upload failed, with whether it `uploaded`.
  static const String uploadRetried = 'upload_retried';

  /// The user joined a community (`community`: its slug).
  static const String communityJoined = 'community_joined';

  /// The user left a community (`community`: its slug).
  static const String communityLeft = 'community_left';

  /// A shared check-in photo also went to communities (`count`).
  static const String checkInSharedToCommunities =
      'check_in_shared_to_communities';
}

/// Usage analytics. [NoAnalytics] when PostHog isn't configured (and in
/// demo mode and tests), so callers never need to check.
abstract interface class Analytics {
  /// Ties later events to [userId] (the account's id; no email or name).
  Future<void> identify(String userId);

  /// Forgets the account on this phone (sign-out, deletion).
  Future<void> reset();

  /// Sends [event] with [properties] (booleans and counts only).
  Future<void> capture(String event, [Map<String, Object> properties]);

  /// Settings › "Share anonymous usage": stops or resumes sending.
  Future<void> setEnabled({required bool enabled});
}

/// Sends nothing.
class NoAnalytics implements Analytics {
  const NoAnalytics();

  @override
  Future<void> identify(String userId) async {}

  @override
  Future<void> reset() async {}

  @override
  Future<void> capture(String event, [Map<String, Object>? properties]) async {}

  @override
  Future<void> setEnabled({required bool enabled}) async {}
}

/// [Analytics] on PostHog. Set up in `main.dart`, opted out until the
/// user's setting has been read.
class PostHogAnalytics implements Analytics {
  const PostHogAnalytics();

  @override
  Future<void> identify(String userId) => Posthog().identify(userId: userId);

  @override
  Future<void> reset() => Posthog().reset();

  @override
  Future<void> capture(String event, [Map<String, Object>? properties]) =>
      Posthog().capture(eventName: event, properties: properties);

  @override
  Future<void> setEnabled({required bool enabled}) =>
      enabled ? Posthog().optIn() : Posthog().optOut();
}

/// The app's analytics. `main.dart` overrides it with [PostHogAnalytics]
/// when a PostHog key is set.
final Provider<Analytics> analyticsProvider = Provider<Analytics>(
  (ref) => const NoAnalytics(),
);

/// Sends an event without waiting for it.
extension TrackX on WidgetRef {
  void track(String event, [Map<String, Object> properties = const {}]) =>
      unawaited(read(analyticsProvider).capture(event, properties));
}

/// Sends [event] once, when this widget first appears (a screen opening).
class TrackOnOpen extends ConsumerStatefulWidget {
  const TrackOnOpen({required this.event, required this.child, super.key});

  final String event;
  final Widget child;

  @override
  ConsumerState<TrackOnOpen> createState() => _TrackOnOpenState();
}

class _TrackOnOpenState extends ConsumerState<TrackOnOpen> {
  @override
  void initState() {
    super.initState();
    ref.track(widget.event);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
