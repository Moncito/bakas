import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/habits/grid/habit_grid.dart';
import 'package:bakas/features/profile/data/profile_providers.dart';
import 'package:bakas/features/profile/domain/year_stats.dart';
import 'package:bakas/features/profile/presentation/profile_settings_button.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/profile_square.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Size of the year grid's squares in the header (prototype Profile: 8 px,
/// the usual 3 px apart).
const double _profileCellSize = 8;

/// The You tab (v1 prototype Profile): "your year glowing" — a dark header
/// with the last 30 weeks, the user's square, name, @handle and streak —
/// then the year in sentences.
///
/// Not built yet, waiting on their own decisions: the share card, chapters
/// and pinned days.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = ref.watch(profileYearProvider).value;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Header(year: year),
          if (year != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.mlg,
                Spacing.lg,
                Spacing.lg,
              ),
              child: _YearSentences(stats: year.stats),
            ),
        ],
      ),
    );
  }
}

/// The dark header: label and Settings, the grid, the square and name.
class _Header extends ConsumerWidget {
  const _Header({required this.year});

  final ProfileYear? year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    return Theme(
      data: AppTheme.night,
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          final p = context.palette;
          final textTheme = Theme.of(context).textTheme;
          final year = this.year;
          return SystemBars(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.background,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(Radii.xl + Spacing.sm),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  Spacing.md,
                  MediaQuery.paddingOf(context).top + Spacing.sm,
                  Spacing.md,
                  22,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: Spacing.sm),
                            child: Text(
                              l10n.profileYearLabel('${today.year}'),
                              style: textTheme.labelSmall!.mono.copyWith(
                                color: p.inkSecondary,
                              ),
                            ),
                          ),
                        ),
                        const ProfileSettingsButton(),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (year != null)
                      Center(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          reverse: true,
                          child: HabitGrid(
                            weeks: year.weeks,
                            cellSize: _profileCellSize,
                            semanticLabel: l10n.profileGridSemantics(
                              year.stats.daysLit,
                            ),
                            onDayTap: (day) => context.goNamed(
                              AppRoute.day.name,
                              pathParameters: {RouteParams.date: day.iso},
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    _Identity(streak: year?.currentStreak ?? 0),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The square, the name (opens Edit profile) and "@handle · streak".
class _Identity extends ConsumerWidget {
  const _Identity({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final user = ref.watch(signedInUserProvider);
    final profile = ref.watch(myProfileProvider).value;
    final username = user?.username ?? '';
    final name = profile?.displayName ?? username;
    final light = profile?.squareLight ?? SquareLight.amber;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
      child: Row(
        children: [
          ProfileSquare(light: light),
          const SizedBox(width: 14),
          Expanded(
            child: Semantics(
              button: true,
              hint: l10n.profileEdit,
              child: InkWell(
                onTap: () => context.goNamed(AppRoute.editProfile.name),
                borderRadius: BorderRadius.circular(Radii.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      style: context.bakasText.dayTitle,
                      textScaler: headlineTextScaler(context),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      streak > 0
                          ? l10n.profileHandleStreak(username, streak)
                          : l10n.profileHandle(username),
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium!.mono.copyWith(color: p.inkBody),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "You showed up **128** days this year. Your longest run was *41 days*,
/// back in October." — the count in mono, the run in italics.
class _YearSentences extends ConsumerWidget {
  const _YearSentences({required this.stats});

  final YearStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final style = context.bakasText.yearSentence;
    if (stats.daysLit == 0) {
      return Text(l10n.profileYearEmpty, style: style);
    }

    final today = ref.watch(todayProvider);
    final count = '${stats.daysLit}';
    final run = l10n.profileRunLength(stats.longestRun);
    final first = l10n.profileShowedUp(stats.daysLit);
    final second = stats.runIsOngoing(today)
        ? l10n.profileLongestRunOngoing(run)
        : l10n.profileLongestRun(run, _monthOf(l10n, stats.longestRunEnd!));

    final number = Theme.of(context).textTheme.titleMedium!.mono.copyWith(
      fontSize: 19,
      fontWeight: FontWeight.w700,
      color: style.color,
    );
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          ..._highlight(first, count, number),
          const TextSpan(text: ' '),
          ..._highlight(
            second,
            run,
            const TextStyle(fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }

  String _monthOf(AppLocalizations l10n, LocalDate day) =>
      DateFormat('MMMM', l10n.localeName).format(day.toDateTime());

  /// [text] with the first [part] in [style].
  List<InlineSpan> _highlight(String text, String part, TextStyle style) {
    final at = text.indexOf(part);
    if (at < 0) return [TextSpan(text: text)];
    return [
      TextSpan(text: text.substring(0, at)),
      TextSpan(text: part, style: style),
      TextSpan(text: text.substring(at + part.length)),
    ];
  }
}
