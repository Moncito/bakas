import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/links/links.dart';
import 'package:bakas/core/place/sun.dart';
import 'package:bakas/core/place/weather.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/hex_color.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/community/data/stop_sharing.dart';
import 'package:bakas/features/community/presentation/moderation_sheets.dart';
import 'package:bakas/features/community/presentation/stop_sharing_sheet.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/memories/domain/day_memory.dart';
import 'package:bakas/features/memories/presentation/day_light_background.dart';
import 'package:bakas/features/memories/presentation/day_providers.dart';
import 'package:bakas/features/nightly/data/nightly_providers.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/local_photo.dart';
import 'package:bakas/shared/widgets/voice_note_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Height of the photo carousel (prototype Day).
const double dayPhotoHeight = 236;

/// Step into a day: what was left on it — photos, voice notes, notes, moods,
/// the night's "How was today?" and the habits checked in — and, when a
/// place was added, where it was, its weather and sunset (v1 prototype Day),
/// in the light the day had.
///
/// Not built yet, waiting on a later milestone: sharing a day.
class DayScreen extends ConsumerWidget {
  const DayScreen({required this.date, super.key});

  final LocalDate date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final memory = ref.watch(dayMemoryProvider(date.iso));
    final entry = ref.watch(dayEntryProvider(date.iso)).value;
    final sunset = memory.value == null
        ? null
        : _sunsetOf(date, memory.value!.place);
    final screen = Scaffold(
      backgroundColor: p.memoryBackground,
      body: Stack(
        fit: StackFit.expand,
        children: [
          DayLightBackground(light: memory.value?.light(sunset: sunset)),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TopBar(date: date),
                Expanded(
                  child: switch (memory) {
                    AsyncData(:final value) => _DayBody(
                      date: date,
                      memory: value,
                      sunset: sunset,
                      entry: entry,
                    ),
                    _ => const SizedBox.expand(),
                  },
                ),
                _DayNav(date: date),
              ],
            ),
          ),
        ],
      ),
    );
    return TrackOnOpen(event: AnalyticsEvent.dayOpened, child: screen);
  }
}

/// When the sun set on [date] at [place] (local), or null without a place.
DateTime? _sunsetOf(LocalDate date, DayPlace? place) => place == null
    ? null
    : sunsetOn(
        date,
        latitude: place.latitude,
        longitude: place.longitude,
      )?.toLocal();

class _TopBar extends StatelessWidget {
  const _TopBar({required this.date});

  final LocalDate date;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.md, Spacing.sm, Spacing.md, 0),
      child: Row(
        children: [
          BakasIconButton(
            icon: Icons.chevron_left_rounded,
            semanticLabel: l10n.dayBack,
            onPressed: () => context.canPop()
                ? context.pop()
                : context.goNamed(AppRoute.memories.name),
          ),
          Expanded(
            child: Text(
              DateFormat(
                'EEE · MMM d · y',
                l10n.localeName,
              ).format(date.toDateTime()).toUpperCase(),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.labelMedium!.mono.copyWith(color: p.ink),
            ),
          ),
          // Balances the back button (Share comes with Social).
          const SizedBox(width: ControlSizes.touch),
        ],
      ),
    );
  }
}

class _DayBody extends StatelessWidget {
  const _DayBody({
    required this.date,
    required this.memory,
    this.sunset,
    this.entry,
  });

  final LocalDate date;
  final DayMemory memory;

  /// When the sun set (local), if the place is known.
  final DateTime? sunset;

  /// How the day felt, from the nightly "How was today?", if answered.
  final DayEntryRow? entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final night = entry;
    // The night's mood leads; habit moods follow, each once.
    final moods = [
      ?night?.mood,
      for (final mood in memory.moods)
        if (mood != night?.mood) mood,
    ];
    final weekday = DateFormat(
      'EEEE',
      l10n.localeName,
    ).format(date.toDateTime());

    final place = memory.place;
    final sky = place?.sky;
    final celsius = place?.celsius;
    final sunset = this.sunset;

    String title;
    String emphasis;
    if (memory.partOfDay case final part?) {
      emphasis = partOfDayLabel(l10n, part);
      title = switch (memory.titleSky) {
        final sky? => l10n.dayTitleWeather(skyAdjective(l10n, sky), emphasis),
        null => l10n.dayTitle(weekday, emphasis),
      };
      if (place?.name case final name?) {
        emphasis = l10n.dayTitleIn(name);
        title = '$title $emphasis';
      }
    } else {
      emphasis = l10n.dayEmptyQuiet;
      title = l10n.dayEmptyTitle(weekday);
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.md),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.md,
            Spacing.lg,
            0,
          ),
          child: EmphasizedText(
            title,
            emphasis: emphasis,
            style: context.bakasText.dayTitle,
          ),
        ),
        if (memory.isEmpty && night == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.smd,
              Spacing.lg,
              0,
            ),
            child: Text(
              l10n.dayEmptyBody,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium!.copyWith(color: p.inkBody),
            ),
          ),
        if (moods.isNotEmpty || sunset != null || sky != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.smd,
              Spacing.lg,
              0,
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (sky != null && celsius != null)
                  _Chip(
                    l10n
                        .dayWeather(celsius.round(), skyLabel(l10n, sky))
                        .toUpperCase(),
                  ),
                if (sunset != null)
                  _Chip(
                    l10n
                        .daySunset(
                          DateFormat.jm(l10n.localeName).format(sunset),
                        )
                        .toUpperCase(),
                  ),
                for (final mood in moods)
                  _Chip(
                    l10n.dayMood(moodLabel(l10n, mood)).toUpperCase(),
                  ),
              ],
            ),
          ),
        if (sky != null) const _WeatherCredit(),
        if (memory.photos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.md,
              Spacing.md,
              0,
            ),
            child: _Photos(date: date, photos: memory.photos),
          ),
        for (final (i, voice) in memory.voices.indexed)
          Padding(
            padding: EdgeInsets.fromLTRB(
              Spacing.md,
              i == 0 ? Spacing.smd : Spacing.sm,
              Spacing.md,
              0,
            ),
            child: VoiceNotePlayer(
              note: voice.note,
              habitName: voice.habitName,
            ),
          ),
        if (night?.line case final line?)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.md,
              Spacing.md,
              0,
            ),
            child: _NoteCard(text: line, caption: l10n.dayNightLine),
          ),
        for (final note in memory.notes)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.sm,
              Spacing.md,
              0,
            ),
            child: _NoteCard(
              text: note.text,
              caption: l10n.dayNoteFrom(note.habitName),
            ),
          ),
        if (memory.habits.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.sm,
              Spacing.md,
              0,
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final habit in memory.habits)
                  _HabitChip(
                    name: habit.name,
                    color: colorFromHex(habit.color, fallback: p.accent),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "Weather data by Open-Meteo.com", which its licence (CC BY 4.0) wants
/// linked next to the weather.
class _WeatherCredit extends ConsumerWidget {
  const _WeatherCredit();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
        child: Semantics(
          container: true,
          link: true,
          child: InkWell(
            onTap: () => unawaited(
              ref.read(openLinkProvider)(BakasLinks.openMeteo),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: ControlSizes.touch,
              ),
              child: Align(
                widthFactor: 1,
                heightFactor: 1,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  context.l10n.dayWeatherCredit,
                  style: Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: p.inkBody,
                    letterSpacing: 0,
                    decoration: TextDecoration.underline,
                    decorationColor: p.inkBody,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The weather's name on its chip ("Rain").
String skyLabel(AppLocalizations l10n, Sky sky) => switch (sky) {
  Sky.clear => l10n.skyClear,
  Sky.partlyCloudy => l10n.skyPartlyCloudy,
  Sky.cloudy => l10n.skyCloudy,
  Sky.fog => l10n.skyFog,
  Sky.drizzle => l10n.skyDrizzle,
  Sky.rain => l10n.skyRain,
  Sky.snow => l10n.skySnow,
  Sky.storm => l10n.skyStorm,
};

/// The weather's word in the title ("rainy").
String skyAdjective(AppLocalizations l10n, Sky sky) => switch (sky) {
  Sky.clear => l10n.skyClearAdjective,
  Sky.partlyCloudy => l10n.skyPartlyCloudyAdjective,
  Sky.cloudy => l10n.skyCloudyAdjective,
  Sky.fog => l10n.skyFogAdjective,
  Sky.drizzle => l10n.skyDrizzleAdjective,
  Sky.rain => l10n.skyRainAdjective,
  Sky.snow => l10n.skySnowAdjective,
  Sky.storm => l10n.skyStormAdjective,
};

/// The localized word for a [PartOfDay] ("evening").
String partOfDayLabel(AppLocalizations l10n, PartOfDay part) => switch (part) {
  PartOfDay.morning => l10n.dayPartMorning,
  PartOfDay.afternoon => l10n.dayPartAfternoon,
  PartOfDay.evening => l10n.dayPartEvening,
  PartOfDay.night => l10n.dayPartNight,
};

/// Mono chip on the memory background ("MOOD · GOOD").
class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: p.memoryChip,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelSmall!.mono.copyWith(color: p.ink),
        ),
      ),
    );
  }
}

/// Every photo of the day, swipeable, with when it was left and its place
/// in the set ("6:42 PM · 1 of 3"). One that friends can see says so, with a
/// ⋯ to stop sharing it.
class _Photos extends ConsumerStatefulWidget {
  const _Photos({required this.date, required this.photos});

  final LocalDate date;
  final List<DayPhoto> photos;

  @override
  ConsumerState<_Photos> createState() => _PhotosState();
}

class _PhotosState extends ConsumerState<_Photos> {
  int _index = 0;

  Future<void> _options(String habitId) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final stopSharing = ref.read(stopSharingProvider);
    if (!await showSharedPhotoActions(context) || !mounted) return;
    if (!await confirmStopSharing(context)) return;
    final result = await stopSharing(habitId: habitId, date: widget.date);
    showMessage(messenger, stopSharingMessage(l10n, result));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final photos = widget.photos;
    final index = _index.clamp(0, photos.length - 1);
    final share = photos[index].share;
    final habitId = photos[index].habitId;
    String time(DateTime t) => DateFormat.jm(l10n.localeName).format(t);

    return SizedBox(
      height: dayPhotoHeight,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card),
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              itemCount: photos.length,
              onPageChanged: (i) {
                unawaited(HapticFeedback.selectionClick());
                setState(() => _index = i);
              },
              itemBuilder: (context, i) => Semantics(
                image: true,
                label: l10n.dayPhotoSemantics(time(photos[i].time)),
                child: LocalPhoto(path: photos[i].path, radius: 0),
              ),
            ),
            Positioned(
              left: Spacing.smd,
              bottom: Spacing.smd,
              child: _PhotoPill(
                l10n.dayPhotoPosition(
                  time(photos[index].time),
                  index + 1,
                  photos.length,
                ),
              ),
            ),
            if (share != null && habitId != null) ...[
              PositionedDirectional(
                start: Spacing.smd,
                top: Spacing.smd,
                end: Spacing.sm + ControlSizes.touch + Spacing.sm,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _PhotoPill(switch (share) {
                    PhotoShare.waiting => l10n.dayPhotoWaiting,
                    PhotoShare.shared => l10n.dayPhotoShared,
                  }),
                ),
              ),
              PositionedDirectional(
                end: Spacing.sm,
                top: Spacing.sm,
                child: _PhotoOptionsButton(
                  onPressed: () => unawaited(_options(habitId)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Mono label over a photo ("6:42 PM · 1 OF 3", "SHARED").
class _PhotoPill extends StatelessWidget {
  const _PhotoPill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: p.ink.withValues(alpha: 0.55),
          shape: const StadiumBorder(),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            label.toUpperCase(),
            style: Theme.of(
              context,
            ).textTheme.labelSmall!.mono.copyWith(color: p.background),
          ),
        ),
      ),
    );
  }
}

/// A shared photo's ⋯.
class _PhotoOptionsButton extends StatelessWidget {
  const _PhotoOptionsButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      button: true,
      label: context.l10n.dayPhotoOptions,
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        color: p.ink.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: ControlSizes.touch,
            child: Icon(
              Icons.more_horiz_rounded,
              size: 20,
              color: p.background,
            ),
          ),
        ),
      ),
    );
  }
}

/// A note read back: the words in serif, and the habit it was left for.
class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.text, required this.caption});

  final String text;

  /// Where it came from ("Note · Morning run", "Before sleep").
  final String caption;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, Spacing.smd, 14, Spacing.smd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('“$text”', style: context.bakasText.memoryNote),
            const SizedBox(height: 6),
            Text(
              caption,
              style: Theme.of(context).textTheme.labelMedium!.copyWith(
                color: p.inkBody,
                letterSpacing: 0,
                fontWeight: FontWeight.w400,
                fontVariations: const [FontVariation.weight(400)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A habit checked in that day: its color dot and name.
class _HabitChip extends StatelessWidget {
  const _HabitChip({required this.name, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: p.background,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.smd,
          vertical: 7,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: Spacing.sm,
              child: DecoratedBox(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              name,
              style: Theme.of(
                context,
              ).textTheme.labelMedium!.copyWith(letterSpacing: 0),
            ),
          ],
        ),
      ),
    );
  }
}

/// ← previous day · Open time-dial · next day →. There is no next day
/// after today.
class _DayNav extends ConsumerWidget {
  const _DayNav({required this.date});

  final LocalDate date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final today = ref.watch(todayProvider);
    final previous = date.addDays(-1);
    final next = date.addDays(1);
    final hasNext = next.iso.compareTo(today.iso) <= 0;

    void open(LocalDate day) {
      unawaited(HapticFeedback.selectionClick());
      context.goNamed(
        AppRoute.day.name,
        pathParameters: {RouteParams.date: day.iso},
      );
    }

    String label(LocalDate day) => DateFormat(
      'MMM d',
      l10n.localeName,
    ).format(day.toDateTime()).toUpperCase();

    final previousButton = _DayButton(
      label: label(previous),
      semanticLabel: l10n.dayPrevious(label(previous)),
      icon: Icons.arrow_back_rounded,
      onPressed: () => open(previous),
    );
    final nextButton = Visibility(
      visible: hasNext,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: _DayButton(
        label: label(next),
        semanticLabel: l10n.dayNext(label(next)),
        icon: Icons.arrow_forward_rounded,
        iconAfter: true,
        onPressed: hasNext ? () => open(next) : null,
      ),
    );
    final timeDialButton = TextButton(
      onPressed: () => context.goNamed(AppRoute.timeDial.name),
      style: TextButton.styleFrom(
        foregroundColor: context.palette.ink,
        minimumSize: const Size(0, ControlSizes.touch),
        textStyle: Theme.of(context).textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w600,
          fontVariations: const [FontVariation.weight(600)],
          letterSpacing: 0,
        ),
      ),
      child: Text(l10n.dayOpenTimeDial, textAlign: TextAlign.center),
    );
    // Large text: the day buttons on one line, the time-dial under them,
    // so nothing gets squeezed.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.md,
        Spacing.sm,
        Spacing.md,
        Spacing.md,
      ),
      child: largeText
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [previousButton, nextButton],
                ),
                timeDialButton,
              ],
            )
          : Row(
              children: [
                previousButton,
                Expanded(child: Center(child: timeDialButton)),
                nextButton,
              ],
            ),
    );
  }
}

/// A pill with a date and an arrow ("← DEC 9").
class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.label,
    required this.semanticLabel,
    required this.icon,
    required this.onPressed,
    this.iconAfter = false,
  });

  final String label;
  final String semanticLabel;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool iconAfter;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final arrow = Icon(icon, size: 14, color: p.ink);
    final text = Text(
      label,
      style: Theme.of(
        context,
      ).textTheme.labelMedium!.mono.copyWith(color: p.ink, letterSpacing: 0),
    );
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: p.background,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: ControlSizes.touch,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: iconAfter
                    ? [text, const SizedBox(width: 6), arrow]
                    : [arrow, const SizedBox(width: 6), text],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
