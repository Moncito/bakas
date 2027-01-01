import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/analytics/analytics_consent.dart';
import 'package:bakas/core/notifications/push_messaging.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/settings/low_data_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/presentation/auth_messages.dart';
import 'package:bakas/features/community/data/friends_activity.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/memories/data/on_this_day_notices.dart';
import 'package:bakas/features/profile/presentation/export_data.dart';
import 'package:bakas/features/reminders/data/reminders.dart';
import 'package:bakas/features/reminders/domain/reminder_schedule.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Settings (v1 prototype): low-data mode, importing past photos, the daily
/// reminder, "On this day", friends' activity, "Friends can see my grid",
/// sharing anonymous usage, the ACCOUNT section and ABOUT (community
/// guidelines); PRIVACY also opens Blocked people. The prototype's other
/// rows (night mode, language) arrive with their features.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.sm,
            Spacing.md,
            Spacing.lg,
          ),
          children: [
            Row(
              children: [
                BakasIconButton(
                  icon: Icons.chevron_left_rounded,
                  semanticLabel: l10n.settingsBack,
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.goNamed(AppRoute.profile.name),
                ),
                const SizedBox(width: Spacing.smd),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.settingsTitle,
                      style: context.bakasText.pageTitle,
                      textScaler: headlineTextScaler(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            SettingsGroup(
              title: l10n.settingsData,
              rows: [
                const LowDataModeRow(),
                SettingsRow(
                  label: l10n.settingsImportPhotos,
                  onTap: () => context.pushNamed(AppRoute.permissions.name),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SettingsGroup(
              title: l10n.settingsReminders,
              rows: [
                const DailyReminderRow(),
                const OnThisDayRow(),
                if (ref.watch(pushAvailableProvider).value ?? false)
                  const FriendsActivityRow(),
              ],
            ),
            const SizedBox(height: 14),
            SettingsGroup(
              title: l10n.settingsPrivacy,
              rows: [
                const FriendsSeeGridRow(),
                const ShareUsageRow(),
                SettingsRow(
                  label: l10n.settingsSharedPhotos,
                  onTap: () => context.pushNamed(AppRoute.sharedPhotos.name),
                ),
                SettingsRow(
                  label: l10n.settingsBlockedPeople,
                  onTap: () => context.pushNamed(AppRoute.blockedPeople.name),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SettingsGroup(
              title: l10n.settingsAccount,
              rows: [
                ExportData(
                  builder: (context, {required busy, required onTap}) =>
                      SettingsRow(
                        label: l10n.settingsExport,
                        busy: busy,
                        onTap: onTap,
                      ),
                ),
                SettingsRow(
                  label: l10n.settingsSignOut,
                  onTap: () => ref.read(authRepositoryProvider).signOut(),
                ),
                SettingsRow(
                  label: l10n.settingsDeleteAccount,
                  color: p.accentInk,
                  bold: true,
                  onTap: () => context.goNamed(AppRoute.deleteAccount.name),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SettingsGroup(
              title: l10n.settingsAbout,
              rows: [
                SettingsRow(
                  label: l10n.settingsCommunityGuidelines,
                  onTap: () =>
                      context.pushNamed(AppRoute.communityGuidelines.name),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A titled group of [SettingsRow]s on one raised card (prototype Settings).
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({required this.title, required this.rows, super.key});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.labelSmall!.mono.copyWith(color: p.inkBody),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: p.surfaceRaised,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.group),
            side: BorderSide(color: p.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: p.surface),
                row,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One tappable row in a [SettingsGroup].
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.label,
    required this.onTap,
    this.color,
    this.bold = false,
    this.busy = false,
    super.key,
  });

  final String label;

  /// Null while [busy].
  final VoidCallback? onTap;

  /// Shows a small spinner at the end while its action runs.
  final bool busy;

  /// Label color; ink by default, coral for destructive rows.
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final weight = bold ? 600.0 : 500.0;
    return Semantics(
      button: true,
      container: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ControlSizes.medium),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                      color: color ?? context.palette.ink,
                      fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
                      fontVariations: [FontVariation.weight(weight)],
                    ),
                  ),
                ),
                if (busy)
                  SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.palette.inkSecondary,
                      semanticsLabel: context.l10n.exportPreparing,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Daily reminder · 6:00 AM" with a switch (prototype Settings). Turning it
/// on asks the phone for notifications; tapping the row changes the time.
class DailyReminderRow extends ConsumerStatefulWidget {
  const DailyReminderRow({super.key});

  @override
  ConsumerState<DailyReminderRow> createState() => _DailyReminderRowState();
}

class _DailyReminderRowState extends ConsumerState<DailyReminderRow> {
  bool _denied = false;

  Future<void> _toggle(bool on) async {
    unawaited(HapticFeedback.selectionClick());
    if (!on) {
      setState(() => _denied = false);
      await turnReminderOff(ref);
      return;
    }
    final allowed = await turnReminderOn(ref);
    if (allowed) ref.track(AnalyticsEvent.reminderTurnedOn);
    if (mounted) setState(() => _denied = !allowed);
  }

  Future<void> _pickTime(ReminderTime current) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (picked == null) return;
    await setReminderTime(ref, (hour: picked.hour, minute: picked.minute));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final enabled = ref.watch(reminderEnabledProvider).value ?? false;
    final time = ref.watch(reminderTimeProvider).value ?? defaultReminderTime;
    final timeLabel = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay(hour: time.hour, minute: time.minute));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          hint: l10n.settingsReminderChangeTime,
          child: InkWell(
            onTap: () => _pickTime(time),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: ControlSizes.medium,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.settingsDailyReminder,
                            style: textTheme.bodyMedium!.copyWith(
                              fontWeight: FontWeight.w500,
                              fontVariations: const [
                                FontVariation.weight(500),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            timeLabel,
                            style: textTheme.labelMedium!.copyWith(
                              color: p.inkBody,
                              letterSpacing: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Semantics(
                      label: l10n.settingsDailyReminder,
                      child: Switch(
                        value: enabled,
                        onChanged: _toggle,
                        activeTrackColor: p.success,
                        activeThumbColor: p.switchThumb,
                        inactiveTrackColor: p.handle,
                        inactiveThumbColor: p.switchThumb,
                        trackOutlineColor: const WidgetStatePropertyAll(
                          Colors.transparent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_denied)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, Spacing.smd),
            child: AuthErrorText(l10n.settingsReminderOffDenied),
          ),
      ],
    );
  }
}

/// "Friends' activity": notifications when someone grooves the user's photo
/// or follows them. Turning it on asks the phone for notifications. Not in
/// the prototype (decided Dec 2026); only where push works.
class FriendsActivityRow extends ConsumerWidget {
  const FriendsActivityRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(friendsActivityProvider);
    return _NotificationSwitchRow(
      label: context.l10n.settingsFriendsActivity,
      detail: context.l10n.settingsFriendsActivityDetail,
      enabled: ref.watch(friendsActivityEnabledProvider),
      turnOn: activity.turnOn,
      turnOff: activity.turnOff,
    );
  }
}

/// "On this day": notifications when there's a memory from the same date to
/// step back into (off until turned on).
class OnThisDayRow extends ConsumerWidget {
  const OnThisDayRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notices = ref.watch(onThisDayNoticesProvider);
    return _NotificationSwitchRow(
      label: context.l10n.settingsOnThisDay,
      detail: context.l10n.settingsOnThisDayDetail,
      enabled: ref.watch(onThisDayEnabledProvider),
      turnOn: notices.turnOn,
      turnOff: notices.turnOff,
    );
  }
}

/// A labelled switch for one kind of notification. Turning it on asks the
/// phone first, and says so under the row when it isn't allowed.
class _NotificationSwitchRow extends StatefulWidget {
  const _NotificationSwitchRow({
    required this.label,
    required this.detail,
    required this.enabled,
    required this.turnOn,
    required this.turnOff,
  });

  final String label;
  final String detail;

  /// Null while loading.
  final bool? enabled;

  /// Returns false if the phone doesn't allow notifications.
  final Future<bool> Function() turnOn;
  final Future<void> Function() turnOff;

  @override
  State<_NotificationSwitchRow> createState() => _NotificationSwitchRowState();
}

class _NotificationSwitchRowState extends State<_NotificationSwitchRow> {
  bool _denied = false;

  Future<void> _toggle(bool on) async {
    unawaited(HapticFeedback.selectionClick());
    var denied = false;
    if (on) {
      denied = !await widget.turnOn();
    } else {
      await widget.turnOff();
    }
    if (mounted) setState(() => _denied = denied);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final enabled = widget.enabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.label,
                        style: textTheme.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w500,
                          fontVariations: const [FontVariation.weight(500)],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.detail,
                        style: textTheme.labelMedium!.copyWith(
                          color: p.inkBody,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Spacing.sm),
                Switch(
                  value: enabled ?? false,
                  onChanged: enabled == null ? null : _toggle,
                  activeTrackColor: p.success,
                  activeThumbColor: p.switchThumb,
                  inactiveTrackColor: p.handle,
                  inactiveThumbColor: p.switchThumb,
                  trackOutlineColor: const WidgetStatePropertyAll(
                    Colors.transparent,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_denied)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, Spacing.smd),
            child: AuthErrorText(l10n.settingsReminderOffDenied),
          ),
      ],
    );
  }
}

/// "Friends can see my grid": whether followers see the user's grid (on by
/// default). Notes and mood never leave the phone either way. Disabled
/// until the profile is on this phone (after the first sync or edit).
class FriendsSeeGridRow extends ConsumerWidget {
  const FriendsSeeGridRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final shared = ref.watch(myGridPublicProvider);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.settingsFriendsSeeGrid,
                    style: textTheme.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w500,
                      fontVariations: const [FontVariation.weight(500)],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.settingsFriendsSeeGridDetail,
                    style: textTheme.labelMedium!.copyWith(
                      color: p.inkBody,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Switch(
              value: shared ?? true,
              onChanged: shared == null
                  ? null
                  : (on) {
                      unawaited(HapticFeedback.selectionClick());
                      unawaited(setGridPublic(ref, shared: on));
                    },
              activeTrackColor: p.success,
              activeThumbColor: p.switchThumb,
              inactiveTrackColor: p.handle,
              inactiveThumbColor: p.switchThumb,
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Share anonymous usage": analytics and crash reports, on unless turned
/// off. Never notes, photos, moods or anything typed.
class ShareUsageRow extends ConsumerWidget {
  const ShareUsageRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final enabled = ref.watch(analyticsEnabledProvider).value ?? true;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.settingsShareUsage,
                    style: textTheme.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w500,
                      fontVariations: const [FontVariation.weight(500)],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.settingsShareUsageDetail,
                    style: textTheme.labelMedium!.copyWith(
                      color: p.inkBody,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Switch(
              value: enabled,
              onChanged: (on) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(setAnalyticsEnabled(ref, enabled: on));
              },
              activeTrackColor: p.success,
              activeThumbColor: p.switchThumb,
              inactiveTrackColor: p.handle,
              inactiveThumbColor: p.switchThumb,
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Low-data mode": shared photos upload only on Wi-Fi (on unless turned
/// off; PROJECT_PLAN.md §6.3). Photos are always saved small.
class LowDataModeRow extends ConsumerWidget {
  const LowDataModeRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final enabled = ref.watch(lowDataModeProvider).value ?? true;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.settingsLowDataMode,
                    style: textTheme.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w500,
                      fontVariations: const [FontVariation.weight(500)],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.settingsLowDataModeDetail,
                    style: textTheme.labelMedium!.copyWith(
                      color: p.inkBody,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Switch(
              value: enabled,
              onChanged: (on) {
                unawaited(HapticFeedback.selectionClick());
                unawaited(setLowDataMode(ref, on: on));
                ref.track(AnalyticsEvent.lowDataModeChanged, {'on': on});
              },
              activeTrackColor: p.success,
              activeThumbColor: p.switchThumb,
              inactiveTrackColor: p.handle,
              inactiveThumbColor: p.switchThumb,
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
