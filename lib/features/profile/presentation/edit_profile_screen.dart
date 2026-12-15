import 'dart:async';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/profile/data/profile_providers.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/profile_square.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The longest display name (matches the server's check).
const int displayNameMaxLength = 50;

/// The longest "one line about you" (matches the server's check).
const int bioMaxLength = 160;

/// The localized name of a [SquareLight] ("Amber").
String squareLightName(AppLocalizations l10n, SquareLight light) =>
    switch (light) {
      SquareLight.amber => l10n.editProfileLightAmber,
      SquareLight.coral => l10n.editProfileLightCoral,
      SquareLight.green => l10n.editProfileLightGreen,
      SquareLight.blue => l10n.editProfileLightBlue,
      SquareLight.violet => l10n.editProfileLightViolet,
    };

/// Edit profile (v1 prototype EditProfile): the square's light, the display
/// name and one line about you. Saved on the phone first; sync pushes it.
/// The username shows but can't change yet; the prototype's city row waits
/// for its feature.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _name = TextEditingController();
  final _bio = TextEditingController();
  SquareLight _light = SquareLight.amber;

  /// Whether the fields hold the saved profile yet (saving before would
  /// wipe it).
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(myProfileProvider, (_, next) {
      if (_loaded || !next.hasValue) return;
      final profile = next.value;
      setState(() {
        _loaded = true;
        _name.text = profile?.displayName ?? '';
        _bio.text = profile?.bio ?? '';
        _light = profile?.squareLight ?? SquareLight.amber;
      });
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _close() =>
      context.canPop() ? context.pop() : context.goNamed(AppRoute.profile.name);

  Future<void> _save(String userId) async {
    setState(() => _saving = true);
    unawaited(HapticFeedback.lightImpact());
    await ref
        .read(appDatabaseProvider)
        .profilesDao
        .saveEdit(
          userId: userId,
          displayName: _name.text,
          bio: _bio.text,
          squareLight: _light,
          now: ref.read(clockProvider)(),
        );
    if (mounted) _close();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final user = ref.watch(signedInUserProvider);
    final canSave = user != null && _loaded && !_saving;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.sm,
                Spacing.sm,
                Spacing.sm,
                Spacing.sm,
              ),
              child: Row(
                children: [
                  _BarButton(
                    label: l10n.editProfileCancel,
                    color: p.ink,
                    weight: FontWeight.w500,
                    onPressed: _saving ? null : _close,
                  ),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        l10n.editProfileTitle,
                        textAlign: TextAlign.center,
                        style: textTheme.titleSmall,
                      ),
                    ),
                  ),
                  _BarButton(
                    label: l10n.editProfileSave,
                    color: p.accentInk,
                    weight: FontWeight.w700,
                    onPressed: canSave ? () => _save(user.userId) : null,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.md,
                  Spacing.xs,
                  Spacing.md,
                  Spacing.lg,
                ),
                children: [
                  _SquareCard(
                    light: _light,
                    onPick: (light) {
                      unawaited(HapticFeedback.selectionClick());
                      setState(() => _light = light);
                    },
                  ),
                  const SizedBox(height: Spacing.md),
                  _FieldsCard(
                    rows: [
                      _FieldRow(
                        label: l10n.editProfileDisplayName,
                        child: _PlainField(
                          controller: _name,
                          semanticLabel: l10n.editProfileDisplayName,
                          style: textTheme.bodyLarge!,
                          maxLength: displayNameMaxLength,
                          textCapitalization: TextCapitalization.words,
                        ),
                      ),
                      MergeSemantics(
                        child: _FieldRow(
                          label: l10n.editProfileUsername,
                          child: Text(
                            '@${user?.username ?? ''}',
                            style: textTheme.bodyMedium!.mono,
                          ),
                        ),
                      ),
                      _FieldRow(
                        label: l10n.editProfileBio,
                        child: _PlainField(
                          controller: _bio,
                          semanticLabel: l10n.editProfileBio,
                          style: context.bakasText.noteInput,
                          maxLength: bioMaxLength,
                          textCapitalization: TextCapitalization.sentences,
                          multiline: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Spacing.md),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.sm,
                    ),
                    child: Text(
                      l10n.editProfileFootnote,
                      style: textTheme.labelMedium!.copyWith(
                        color: p.inkBody,
                        height: 18 / 12,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Cancel" / "Save" in the top bar: 15 px text, 44 pt tall.
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.label,
    required this.color,
    required this.weight,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final FontWeight weight;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium!.copyWith(
      fontWeight: weight,
      fontVariations: [FontVariation.weight(weight.value.toDouble())],
    );
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: color,
        disabledForegroundColor: context.palette.inkSecondary,
        minimumSize: const Size.square(ControlSizes.touch),
        padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
        textStyle: style,
      ),
      child: Text(label),
    );
  }
}

/// The dark card with the user's square and its five lights.
class _SquareCard extends StatelessWidget {
  const _SquareCard({required this.light, required this.onPick});

  final SquareLight light;
  final ValueChanged<SquareLight> onPick;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.night,
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          final p = context.palette;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: p.background,
              borderRadius: BorderRadius.circular(Radii.xl),
            ),
            child: Padding(
              padding: const EdgeInsets.all(Spacing.mlg),
              child: Column(
                children: [
                  ProfileSquare(light: light, size: 84, radius: Radii.xl),
                  const SizedBox(height: Spacing.md),
                  Text(
                    l10n.editProfileSquareCaption,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: p.inkBody,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final option in SquareLight.values)
                        _Swatch(
                          light: option,
                          label: squareLightName(l10n, option),
                          selected: option == light,
                          onTap: () => onPick(option),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One light to pick: a 40 pt gradient tile in a 44 pt tap area, ringed
/// in ink when chosen.
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.light,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final SquareLight light;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: ControlSizes.touch,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: squareLightGradient(light),
                borderRadius: BorderRadius.circular(Radii.smd),
                border: selected
                    ? Border.all(color: context.palette.ink, width: 3)
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The raised card holding the fields, a hairline between rows.
class _FieldsCard extends StatelessWidget {
  const _FieldsCard({required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surfaceRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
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
    );
  }
}

/// A small label over its field or value.
class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: 10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
              color: context.palette.inkBody,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 2),
          child,
        ],
      ),
    );
  }
}

/// A borderless text field inside a [_FieldRow].
class _PlainField extends StatelessWidget {
  const _PlainField({
    required this.controller,
    required this.semanticLabel,
    required this.style,
    required this.maxLength,
    required this.textCapitalization,
    this.multiline = false,
  });

  final TextEditingController controller;
  final String semanticLabel;
  final TextStyle style;
  final int maxLength;
  final TextCapitalization textCapitalization;
  final bool multiline;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: ControlSizes.touch),
      child: Semantics(
        label: semanticLabel,
        child: TextField(
          controller: controller,
          style: style,
          maxLength: maxLength,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          minLines: 1,
          maxLines: multiline ? 3 : 1,
          textCapitalization: textCapitalization,
          textInputAction: TextInputAction.done,
          cursorColor: p.accent,
          decoration: const InputDecoration(
            border: InputBorder.none,
            counterText: '',
            isDense: true,
            contentPadding: EdgeInsets.symmetric(vertical: Spacing.xs),
          ),
        ),
      ),
    );
  }
}
