import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// Builds an Inter style. Inter ships as one variable font, so the weight is
/// set both as [FontWeight] and as the `wght` axis.
TextStyle _inter({
  required double size,
  required double lineHeight,
  required FontWeight weight,
  double letterSpacing = 0,
}) {
  return TextStyle(
    fontFamily: FontFamilies.inter,
    fontSize: size,
    height: lineHeight / size,
    letterSpacing: letterSpacing,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
  );
}

/// Bakas type scale (PROJECT_PLAN.md §3.4, Groove `typography`) mapped onto
/// Material's [TextTheme] so Material widgets pick it up too.
///
/// | Bakas | Material | size / line | spacing |
/// |---|---|---|---|
/// | display | displayLarge | 72 / 76 | -1.5 |
/// | displaySm | displayMedium | 48 / 52 | -1.5 |
/// | h1 | headlineLarge | 48 / 52 | -1 |
/// | h1Sm | headlineMedium | 36 / 40 | -1 |
/// | h2 | headlineSmall | 28 / 32 | -0.5 |
/// | h2Sm | titleLarge | 24 / 28 | -0.5 |
/// | bodyLg | bodyLarge | 16 / 24 | 0 |
/// | body | bodyMedium | 15 / 22 | 0 |
/// | label | labelLarge | 13 / 18 | 0.5 |
/// | labelSm | labelMedium | 12 / 16 | 0.5 |
/// | caption | labelSmall | 11 / 15 | 0.2 |
TextTheme bakasTextTheme(Color ink) {
  final theme = TextTheme(
    displayLarge: _inter(
      size: 72,
      lineHeight: 76,
      letterSpacing: -1.5,
      weight: FontWeight.w700,
    ),
    displayMedium: _inter(
      size: 48,
      lineHeight: 52,
      letterSpacing: -1.5,
      weight: FontWeight.w700,
    ),
    headlineLarge: _inter(
      size: 48,
      lineHeight: 52,
      letterSpacing: -1,
      weight: FontWeight.w700,
    ),
    headlineMedium: _inter(
      size: 36,
      lineHeight: 40,
      letterSpacing: -1,
      weight: FontWeight.w700,
    ),
    headlineSmall: _inter(
      size: 28,
      lineHeight: 32,
      letterSpacing: -0.5,
      weight: FontWeight.w600,
    ),
    titleLarge: _inter(
      size: 24,
      lineHeight: 28,
      letterSpacing: -0.5,
      weight: FontWeight.w600,
    ),
    titleMedium: _inter(size: 16, lineHeight: 24, weight: FontWeight.w600),
    titleSmall: _inter(size: 15, lineHeight: 22, weight: FontWeight.w600),
    bodyLarge: _inter(size: 16, lineHeight: 24, weight: FontWeight.w400),
    bodyMedium: _inter(size: 15, lineHeight: 22, weight: FontWeight.w400),
    bodySmall: _inter(size: 13, lineHeight: 18, weight: FontWeight.w400),
    labelLarge: _inter(
      size: 13,
      lineHeight: 18,
      letterSpacing: 0.5,
      weight: FontWeight.w500,
    ),
    labelMedium: _inter(
      size: 12,
      lineHeight: 16,
      letterSpacing: 0.5,
      weight: FontWeight.w500,
    ),
    labelSmall: _inter(
      size: 11,
      lineHeight: 15,
      letterSpacing: 0.2,
      weight: FontWeight.w400,
    ),
  );
  return theme.apply(bodyColor: ink, displayColor: ink);
}

/// Text styles outside Material's [TextTheme]. Read with `context.bakasText`.
@immutable
class BakasTextStyles extends ThemeExtension<BakasTextStyles> {
  const BakasTextStyles({
    required this.wordmark,
    required this.screenTitle,
    required this.pageTitle,
    required this.nightTitle,
    required this.yearSentence,
    required this.statNumber,
    required this.sheetTitle,
    required this.noteInput,
    required this.nameInput,
    required this.onboardingTitle,
    required this.heroWordmark,
    required this.dayTitle,
    required this.memoryNote,
    required this.doneTitle,
    required this.rescueTitle,
    required this.splashWordmark,
    required this.errorTitle,
    required this.recorderTime,
  });

  factory BakasTextStyles.forInk(Color ink) => BakasTextStyles(
    wordmark: _inter(
      size: 28,
      lineHeight: 32,
      letterSpacing: -1.5,
      weight: FontWeight.w900,
    ).copyWith(color: ink),
    screenTitle: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 40,
      height: 44 / 40,
      letterSpacing: -0.5,
      color: ink,
    ),
    pageTitle: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 34,
      height: 38 / 34,
      color: ink,
    ),
    nightTitle: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 52,
      height: 54 / 52,
      letterSpacing: -0.5,
      color: ink,
    ),
    yearSentence: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 23,
      height: 29 / 23,
      color: ink,
    ),
    statNumber: TextStyle(
      fontFamily: FontFamilies.mono,
      fontSize: 24,
      height: 30 / 24,
      fontWeight: FontWeight.w700,
      color: ink,
    ),
    sheetTitle: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 32,
      height: 36 / 32,
      color: ink,
    ),
    noteInput: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 19,
      height: 24 / 19,
      color: ink,
    ),
    nameInput: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 26,
      height: 32 / 26,
      color: ink,
    ),
    onboardingTitle: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 44,
      height: 46 / 44,
      letterSpacing: -0.5,
      color: ink,
    ),
    heroWordmark: TextStyle(
      fontFamily: FontFamilies.serif,
      fontStyle: FontStyle.italic,
      fontSize: 72,
      height: 64 / 72,
      letterSpacing: -1.5,
      color: ink,
    ),
    dayTitle: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 38,
      height: 40 / 38,
      letterSpacing: -0.5,
      color: ink,
    ),
    memoryNote: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 20,
      height: 25 / 20,
      color: ink,
    ),
    doneTitle: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 50,
      height: 52 / 50,
      letterSpacing: -0.5,
      color: ink,
    ),
    rescueTitle: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 40,
      height: 44 / 40,
      letterSpacing: -0.5,
      color: ink,
    ),
    splashWordmark: TextStyle(
      fontFamily: FontFamilies.serif,
      fontStyle: FontStyle.italic,
      fontSize: 44,
      height: 52 / 44,
      color: ink,
    ),
    errorTitle: TextStyle(
      fontFamily: FontFamilies.serif,
      fontSize: 30,
      height: 34 / 30,
      color: ink,
    ),
    recorderTime: TextStyle(
      fontFamily: FontFamilies.mono,
      fontWeight: FontWeight.w700,
      fontSize: 44,
      color: ink,
    ),
  );

  /// The "bakas" wordmark (Groove `typography.wordmark`).
  final TextStyle wordmark;

  /// Serif 40 / 44 screen headings — "Magandang gabi, *Sainty*.",
  /// "Memories", "Friends" (prototype).
  final TextStyle screenTitle;

  /// Serif 34 / 38 next to a back button — "Settings" (prototype).
  final TextStyle pageTitle;

  /// Serif 52 / 54 — "How was *today?*" (prototype Night).
  final TextStyle nightTitle;

  /// Serif 23 / 29 — the You tab's year in sentences (prototype Profile).
  final TextStyle yearSentence;

  /// Mono 24 bold numbers in stat tiles (Home: "34 day streak").
  final TextStyle statNumber;

  /// Serif 32 / 36 sheet headings ("Leave today's *bakas*").
  final TextStyle sheetTitle;

  /// Serif 19 / 24 for writing a note ("A line for future you").
  final TextStyle noteInput;

  /// Serif 26 / 32 for a habit's name (CreateHabit / EditHabit).
  final TextStyle nameInput;

  /// Serif 44 / 46 onboarding headings — "What should friends *call you?*"
  /// (prototype Username, FirstHabit, FirstSquare).
  final TextStyle onboardingTitle;

  /// Italic serif 72 / 64 "bakas" on Welcome and Splash (prototype).
  final TextStyle heroWordmark;

  /// Serif 38 / 40 heading of a remembered day — "A rainy *evening*"
  /// (prototype Day).
  final TextStyle dayTitle;

  /// Serif 20 / 25 for a note read back on its day (prototype Day).
  final TextStyle memoryNote;

  /// Serif 50 / 52 — "Today is *lit.*" (prototype CheckInDone).
  final TextStyle doneTitle;

  /// StreakBroken's headline ("Okay lang. Life happens.").
  final TextStyle rescueTitle;

  /// Italic serif 44 "bakas" under the icon on Splash (prototype).
  final TextStyle splashWordmark;

  /// Serif 30 / 34 next to an error icon — "Your photo didn't *upload.*"
  /// (prototype ErrorState).
  final TextStyle errorTitle;

  /// Mono bold 44 "0:07" while recording a voice note (prototype
  /// VoiceRecord).
  final TextStyle recorderTime;

  @override
  BakasTextStyles copyWith({
    TextStyle? wordmark,
    TextStyle? screenTitle,
    TextStyle? pageTitle,
    TextStyle? nightTitle,
    TextStyle? yearSentence,
    TextStyle? statNumber,
    TextStyle? sheetTitle,
    TextStyle? noteInput,
    TextStyle? nameInput,
    TextStyle? onboardingTitle,
    TextStyle? heroWordmark,
    TextStyle? dayTitle,
    TextStyle? memoryNote,
    TextStyle? doneTitle,
    TextStyle? rescueTitle,
    TextStyle? splashWordmark,
    TextStyle? errorTitle,
    TextStyle? recorderTime,
  }) => BakasTextStyles(
    wordmark: wordmark ?? this.wordmark,
    screenTitle: screenTitle ?? this.screenTitle,
    pageTitle: pageTitle ?? this.pageTitle,
    nightTitle: nightTitle ?? this.nightTitle,
    yearSentence: yearSentence ?? this.yearSentence,
    statNumber: statNumber ?? this.statNumber,
    sheetTitle: sheetTitle ?? this.sheetTitle,
    noteInput: noteInput ?? this.noteInput,
    nameInput: nameInput ?? this.nameInput,
    onboardingTitle: onboardingTitle ?? this.onboardingTitle,
    heroWordmark: heroWordmark ?? this.heroWordmark,
    dayTitle: dayTitle ?? this.dayTitle,
    memoryNote: memoryNote ?? this.memoryNote,
    doneTitle: doneTitle ?? this.doneTitle,
    rescueTitle: rescueTitle ?? this.rescueTitle,
    splashWordmark: splashWordmark ?? this.splashWordmark,
    errorTitle: errorTitle ?? this.errorTitle,
    recorderTime: recorderTime ?? this.recorderTime,
  );

  @override
  BakasTextStyles lerp(BakasTextStyles? other, double t) {
    if (other == null) return this;
    return BakasTextStyles(
      wordmark: TextStyle.lerp(wordmark, other.wordmark, t)!,
      screenTitle: TextStyle.lerp(screenTitle, other.screenTitle, t)!,
      pageTitle: TextStyle.lerp(pageTitle, other.pageTitle, t)!,
      nightTitle: TextStyle.lerp(nightTitle, other.nightTitle, t)!,
      yearSentence: TextStyle.lerp(yearSentence, other.yearSentence, t)!,
      statNumber: TextStyle.lerp(statNumber, other.statNumber, t)!,
      sheetTitle: TextStyle.lerp(sheetTitle, other.sheetTitle, t)!,
      noteInput: TextStyle.lerp(noteInput, other.noteInput, t)!,
      nameInput: TextStyle.lerp(nameInput, other.nameInput, t)!,
      onboardingTitle: TextStyle.lerp(
        onboardingTitle,
        other.onboardingTitle,
        t,
      )!,
      heroWordmark: TextStyle.lerp(heroWordmark, other.heroWordmark, t)!,
      dayTitle: TextStyle.lerp(dayTitle, other.dayTitle, t)!,
      memoryNote: TextStyle.lerp(memoryNote, other.memoryNote, t)!,
      doneTitle: TextStyle.lerp(doneTitle, other.doneTitle, t)!,
      rescueTitle: TextStyle.lerp(rescueTitle, other.rescueTitle, t)!,
      splashWordmark: TextStyle.lerp(splashWordmark, other.splashWordmark, t)!,
      errorTitle: TextStyle.lerp(errorTitle, other.errorTitle, t)!,
      recorderTime: TextStyle.lerp(recorderTime, other.recorderTime, t)!,
    );
  }
}

/// Switches any scale style to the memory or timestamp font while keeping its
/// size, line height and color: `textTheme.headlineLarge!.serif`.
extension BakasFontRoles on TextStyle {
  /// Instrument Serif — memory headings and day titles. Single weight.
  TextStyle get serif => copyWith(
    fontFamily: FontFamilies.serif,
    fontWeight: FontWeight.w400,
    fontVariations: const [],
  );

  /// Space Mono — dates, times and streak numbers.
  TextStyle get mono => copyWith(
    fontFamily: FontFamilies.mono,
    fontVariations: const [],
    letterSpacing: 0,
  );
}
