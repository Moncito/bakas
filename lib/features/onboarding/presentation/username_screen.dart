import 'dart:async';

import 'package:bakas/core/settings/app_language.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/auth/domain/username.dart';
import 'package:bakas/features/onboarding/presentation/onboarding_progress.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wait after the last keystroke before asking whether a username is free.
const Duration _availabilityDebounce = Duration(milliseconds: 400);

/// Longest display name the `users` table accepts.
const int _displayNameMaxLength = 50;

/// What we know about the typed username.
enum _Availability { unknown, available, taken }

/// Why the last Continue failed.
enum _ClaimError { tooShort, offline, failed }

/// Onboarding step 1 — the prototype's Username: pick a username, a display
/// name and the app language.
///
/// Claiming the username signs the user fully in; the router then moves on
/// to FirstHabit by itself (`authRedirect`).
class UsernameScreen extends ConsumerStatefulWidget {
  const UsernameScreen({super.key});

  @override
  ConsumerState<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends ConsumerState<UsernameScreen> {
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  Timer? _debounce;
  _Availability _availability = _Availability.unknown;
  _ClaimError? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _username.dispose();
    _displayName.dispose();
    super.dispose();
  }

  String get _normalized => Username.normalize(_username.text);

  void _onUsernameChanged(String _) {
    _debounce?.cancel();
    setState(() {
      _availability = _Availability.unknown;
      _error = null;
    });
    if (Username.validate(_normalized) != null) return;
    _debounce = Timer(_availabilityDebounce, _checkAvailability);
  }

  Future<void> _checkAvailability() async {
    final asked = _normalized;
    bool available;
    try {
      available = await ref
          .read(authRepositoryProvider)
          .isUsernameAvailable(asked);
    } on AuthFailure {
      // Offline or unknown: say nothing; Continue will tell.
      return;
    }
    // Ignore answers for text the user has since changed.
    if (!mounted || asked != _normalized) return;
    setState(
      () => _availability = available
          ? _Availability.available
          : _Availability.taken,
    );
  }

  Future<void> _continue() async {
    if (Username.validate(_normalized) != null) {
      setState(() => _error = _ClaimError.tooShort);
      return;
    }
    _debounce?.cancel();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .claimUsername(_normalized, displayName: _displayName.text);
      unawaited(HapticFeedback.lightImpact());
      // The router leaves this screen once the status says signed in.
    } on UsernameTaken {
      _fail(availability: _Availability.taken);
    } on UsernameInvalid {
      _fail(error: _ClaimError.tooShort);
    } on NetworkFailure {
      _fail(error: _ClaimError.offline);
    } on AuthFailure {
      _fail(error: _ClaimError.failed);
    }
  }

  void _fail({_ClaimError? error, _Availability? availability}) {
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _error = error;
      if (availability != null) _availability = availability;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final title = context.bakasText.onboardingTitle;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            OnboardingHeader(
              step: 1,
              onBack: _submitting
                  ? null
                  : () => unawaited(ref.read(authRepositoryProvider).signOut()),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.lg,
                  Spacing.xl,
                  Spacing.lg,
                  Spacing.lg,
                ),
                children: [
                  EmphasizedText(
                    l10n.usernameTitle,
                    emphasis: l10n.usernameTitleEmphasis,
                    style: title,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.usernameBody,
                    style: textTheme.bodyMedium!.copyWith(color: p.inkBody),
                  ),
                  const SizedBox(height: 28),
                  _FieldLabel(l10n.usernameLabel),
                  const SizedBox(height: Spacing.sm),
                  _UsernameField(
                    controller: _username,
                    onChanged: _onUsernameChanged,
                    onSubmitted: (_) => unawaited(_continue()),
                    available: _availability == _Availability.available,
                  ),
                  _UsernameStatus(
                    username: _normalized,
                    availability: _availability,
                    error: _error,
                  ),
                  const SizedBox(height: 28),
                  _FieldLabel(l10n.displayNameLabel),
                  const SizedBox(height: Spacing.sm),
                  _BakasTextField(
                    controller: _displayName,
                    maxLength: _displayNameMaxLength,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    style: textTheme.bodyLarge!,
                  ),
                  const SizedBox(height: 28),
                  const _LanguageRow(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.mlg,
                0,
                Spacing.mlg,
                Spacing.lg,
              ),
              child: BakasButton(
                label: l10n.onboardingContinue,
                loading: _submitting,
                onPressed: _normalized.isEmpty ? null : _continue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation.weight(600)],
      letterSpacing: 0,
    ),
  );
}

/// Lowercases what is typed, as the server stores usernames lowercase.
class _LowercaseFormatter extends TextInputFormatter {
  const _LowercaseFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toLowerCase());
}

/// "@ sainty ✓" — mono, lowercase letters, digits and underscores only.
class _UsernameField extends StatelessWidget {
  const _UsernameField({
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
    required this.available,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final bool available;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = Theme.of(context).textTheme.bodyLarge!.mono;
    return _BakasTextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: style,
      maxLength: Username.maxLength,
      autocorrect: false,
      textInputAction: TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9_]')),
        const _LowercaseFormatter(),
      ],
      prefix: Text('@', style: style.copyWith(color: p.inkSecondary)),
      suffix: available
          ? Icon(Icons.check_rounded, size: 20, color: p.success)
          : null,
    );
  }
}

/// The line under the username field: available, taken or an error.
class _UsernameStatus extends StatelessWidget {
  const _UsernameStatus({
    required this.username,
    required this.availability,
    required this.error,
  });

  final String username;
  final _Availability availability;
  final _ClaimError? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final (String? text, Color color) = switch ((error, availability)) {
      (_ClaimError.tooShort, _) => (l10n.usernameTooShort, p.accentInk),
      (_ClaimError.offline, _) => (l10n.usernameOffline, p.accentInk),
      (_ClaimError.failed, _) => (l10n.usernameFailed, p.accentInk),
      (null, _Availability.taken) => (
        l10n.usernameTaken(username),
        p.accentInk,
      ),
      (null, _Availability.available) => (
        l10n.usernameAvailable(username),
        p.successInk,
      ),
      (null, _Availability.unknown) => (null, p.inkSecondary),
    };
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.sm),
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelMedium!.copyWith(
            color: color,
            letterSpacing: 0,
          ),
        ),
      ),
    );
  }
}

/// A 56 px rounded field: 1 px hairline, 2 px ink while focused.
class _BakasTextField extends StatefulWidget {
  const _BakasTextField({
    required this.controller,
    required this.style,
    required this.maxLength,
    this.onChanged,
    this.onSubmitted,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.autocorrect = true,
    this.inputFormatters,
    this.prefix,
    this.suffix,
  });

  final TextEditingController controller;
  final TextStyle style;
  final int maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final bool autocorrect;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? prefix;
  final Widget? suffix;

  @override
  State<_BakasTextField> createState() => _BakasTextFieldState();
}

class _BakasTextFieldState extends State<_BakasTextField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final focused = _focus.hasFocus;
    return GestureDetector(
      onTap: _focus.requestFocus,
      child: Container(
        height: ControlSizes.large,
        padding: EdgeInsets.symmetric(
          // Keep the text still when the border thickens.
          horizontal: Spacing.md - (focused ? 1 : 0),
        ),
        decoration: BoxDecoration(
          color: p.surfaceRaised,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(
            color: focused ? p.ink : p.border,
            width: focused ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            if (widget.prefix case final prefix?) ...[
              prefix,
              const SizedBox(width: 2),
            ],
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                style: widget.style,
                maxLength: widget.maxLength,
                textCapitalization: widget.textCapitalization,
                textInputAction: widget.textInputAction,
                autocorrect: widget.autocorrect,
                enableSuggestions: widget.autocorrect,
                inputFormatters: widget.inputFormatters,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            ?widget.suffix,
          ],
        ),
      ),
    );
  }
}

/// "Language · English · Filipino" with the EN / FIL toggle. Switching
/// saves the choice and the app changes language at once.
class _LanguageRow extends ConsumerWidget {
  const _LanguageRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final current = AppLanguage.fromLocale(Localizations.localeOf(context));

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.languageLabel, style: textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  l10n.languageOptions,
                  style: textTheme.labelMedium!.copyWith(
                    color: p.inkBody,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: p.background,
              borderRadius: BorderRadius.circular(Radii.smd),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final language in AppLanguage.values)
                  _LanguageOption(
                    label: switch (language) {
                      AppLanguage.en => l10n.languageEn,
                      AppLanguage.fil => l10n.languageFil,
                    },
                    semanticLabel: switch (language) {
                      AppLanguage.en => l10n.languageEnName,
                      AppLanguage.fil => l10n.languageFilName,
                    },
                    selected: language == current,
                    onTap: () {
                      unawaited(HapticFeedback.selectionClick());
                      unawaited(setAppLanguage(ref, language));
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.label,
    required this.semanticLabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final weight = selected ? FontWeight.w600 : FontWeight.w500;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? p.ink : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge!.copyWith(
              color: selected ? p.background : p.ink,
              fontWeight: weight,
              fontVariations: [FontVariation.weight(weight.value.toDouble())],
              letterSpacing: 0,
            ),
          ),
        ),
      ),
    );
  }
}
