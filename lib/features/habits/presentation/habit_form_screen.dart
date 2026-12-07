import 'dart:async';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_card.dart';
import 'package:bakas/shared/widgets/bakas_sheet.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Habit icon until the design adds an icon picker (CreateHabit shows one
/// glyph; EditHabit only the color tile).
const String defaultHabitIcon = 'default';

/// One habit, live (null if it doesn't exist or was deleted).
// Hand-written: riverpod_generator can't reference Drift's `HabitRow`.
final StreamProviderFamily<HabitRow?, String> habitProvider = StreamProvider
    .autoDispose
    .family<HabitRow?, String>(
      (ref, id) => ref.watch(appDatabaseProvider).habitsDao.watchHabit(id),
    );

/// The weekdays offered when "Some days" is first chosen (prototype: M W F).
const Set<int> _defaultSomeDays = {1, 3, 5};

/// Create or edit a habit — the prototype's CreateHabit and EditHabit.
///
/// Without [habitId] it creates ("New habit"); with one it edits ("Edit
/// habit") and adds Archive and Delete under "Taking a break?".
class HabitFormScreen extends ConsumerStatefulWidget {
  const HabitFormScreen({this.habitId, super.key});

  final String? habitId;

  bool get isEditing => habitId != null;

  @override
  ConsumerState<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends ConsumerState<HabitFormScreen> {
  final _name = TextEditingController();
  HabitColor _color = HabitColor.values.first;
  bool _daily = true;
  Set<int> _days = {for (var d = 0; d < 7; d++) d};
  bool _loaded = false;
  bool _saving = false;
  bool _showErrors = false;
  HabitRow? _habit;

  @override
  void initState() {
    super.initState();
    if (!widget.isEditing) {
      _loaded = true;
      return;
    }
    // Fill the form once, when the habit first arrives.
    ref.listenManual(habitProvider(widget.habitId!), (_, next) {
      if (_loaded || next is! AsyncData<HabitRow?>) return;
      _prefill(next.value);
    }, fireImmediately: true);
  }

  void _prefill(HabitRow? habit) => setState(() {
    _loaded = true;
    _habit = habit;
    if (habit == null) return;
    _name.text = habit.name;
    _color = HabitColor.fromHex(habit.color) ?? HabitColor.values.first;
    _daily = habit.frequency == HabitFrequency.daily;
    _days = _daily ? {for (var d = 0; d < 7; d++) d} : {...?habit.customDays};
  });

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _trimmedName => _name.text.trim();

  bool get _valid => _trimmedName.isNotEmpty && (_daily || _days.isNotEmpty);

  void _setDaily(bool daily) => setState(() {
    _daily = daily;
    _days = daily ? {for (var d = 0; d < 7; d++) d} : {..._defaultSomeDays};
  });

  void _toggleDay(int day) => setState(() {
    final days = {..._days};
    days.contains(day) ? days.remove(day) : days.add(day);
    _days = days;
    _daily = days.length == 7;
  });

  Future<void> _save() async {
    if (!_valid) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() => _saving = true);
    final dao = ref.read(appDatabaseProvider).habitsDao;
    final frequency = _daily ? HabitFrequency.daily : HabitFrequency.custom;
    final days = _daily ? null : (_days.toList()..sort());

    if (widget.isEditing) {
      await dao.updateHabit(
        widget.habitId!,
        HabitsCompanion(
          name: Value(_trimmedName),
          color: Value(_color.hex),
          frequency: Value(frequency),
          customDays: Value(days),
        ),
      );
    } else {
      final user = ref.read(signedInUserProvider);
      if (user == null) return;
      await dao.createHabit(
        userId: user.userId,
        name: _trimmedName,
        icon: defaultHabitIcon,
        color: _color.hex,
        frequency: frequency,
        customDays: days,
      );
    }
    unawaited(HapticFeedback.lightImpact());
    if (mounted) context.pop();
  }

  Future<void> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    required Future<void> Function() action,
  }) async {
    final l10n = context.l10n;
    final confirmed = await showBakasSheet<bool>(
      context: context,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EmphasizedText(
            title,
            emphasis: _trimmedName,
            style: sheetContext.bakasText.sheetTitle,
          ),
          const SizedBox(height: Spacing.smd),
          Text(
            body,
            style: Theme.of(sheetContext).textTheme.bodyMedium!.copyWith(
              color: sheetContext.palette.inkBody,
            ),
          ),
          const SizedBox(height: Spacing.mlg),
          BakasButton(
            label: confirmLabel,
            size: BakasButtonSize.medium,
            onPressed: () => Navigator.pop(sheetContext, true),
          ),
          const SizedBox(height: Spacing.xs),
          Center(
            child: BakasButton(
              label: l10n.habitKeep,
              variant: BakasButtonVariant.text,
              onPressed: () => Navigator.pop(sheetContext, false),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await action();
    if (mounted) context.goNamed(AppRoute.home.name);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final label = textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation.weight(600)],
      letterSpacing: 0,
    );
    final error = textTheme.labelMedium!.copyWith(
      color: p.accentInk,
      letterSpacing: 0,
    );

    return Scaffold(
      body: SafeArea(
        child: !_loaded
            ? const SizedBox.expand()
            : Column(
                children: [
                  _TopBar(
                    title: widget.isEditing
                        ? l10n.habitEditTitle
                        : l10n.habitNewTitle,
                    onSave: _saving ? null : _save,
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        Spacing.md,
                        Spacing.mlg,
                        Spacing.md,
                        Spacing.lg,
                      ),
                      children: [
                        _NameCard(
                          controller: _name,
                          color: _color.color,
                          onChanged: (_) => setState(() {}),
                        ),
                        if (_showErrors && _trimmedName.isEmpty) ...[
                          const SizedBox(height: Spacing.xs),
                          Padding(
                            padding: const EdgeInsets.only(left: Spacing.sm),
                            child: Text(l10n.habitNameRequired, style: error),
                          ),
                        ],
                        const SizedBox(height: Spacing.mlg),
                        Text(l10n.habitColorLabel, style: label),
                        const SizedBox(height: 10),
                        _ColorPicker(
                          selected: _color,
                          onPick: (c) => setState(() => _color = c),
                        ),
                        const SizedBox(height: Spacing.mlg),
                        Text(l10n.habitHowOften, style: label),
                        const SizedBox(height: 10),
                        _FrequencyToggle(daily: _daily, onChanged: _setDaily),
                        const SizedBox(height: Spacing.sm),
                        _DayPicker(days: _days, onToggle: _toggleDay),
                        if (_showErrors && !_daily && _days.isEmpty) ...[
                          const SizedBox(height: Spacing.xs),
                          Padding(
                            padding: const EdgeInsets.only(left: Spacing.sm),
                            child: Text(l10n.habitDaysRequired, style: error),
                          ),
                        ],
                        if (widget.isEditing && _habit != null) ...[
                          const SizedBox(height: Spacing.lg),
                          _BreakSection(
                            onArchive: () => _confirm(
                              title: l10n.habitArchiveTitle(_trimmedName),
                              body: l10n.habitArchiveBody,
                              confirmLabel: l10n.habitArchive,
                              action: () => ref
                                  .read(appDatabaseProvider)
                                  .habitsDao
                                  .archiveHabit(widget.habitId!),
                            ),
                            onDelete: () => _confirm(
                              title: l10n.habitDeleteTitle(_trimmedName),
                              body: l10n.habitDeleteBody,
                              confirmLabel: l10n.habitDeleteConfirm,
                              action: () => ref
                                  .read(appDatabaseProvider)
                                  .habitsDao
                                  .deleteHabitAndCheckIns(widget.habitId!),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!widget.isEditing)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Spacing.mlg,
                        0,
                        Spacing.mlg,
                        Spacing.md,
                      ),
                      child: BakasButton(
                        label: l10n.habitCreateCta,
                        loading: _saving,
                        onPressed: _save,
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Cancel · title · Save (coral) — the prototype's top bar.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.onSave});

  final String title;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
      child: Row(
        children: [
          BakasButton(
            label: l10n.habitCancel,
            variant: BakasButtonVariant.text,
            onPressed: () => context.pop(),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          BakasButton(
            label: l10n.habitSave,
            variant: BakasButtonVariant.text,
            emphasized: true,
            onPressed: onSave,
          ),
        ],
      ),
    );
  }
}

/// The glowing color tile and the serif name field.
class _NameCard extends StatelessWidget {
  const _NameCard({
    required this.controller,
    required this.color,
    required this.onChanged,
  });

  final TextEditingController controller;
  final Color color;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final nameStyle = context.bakasText.nameInput;
    return BakasCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.5),
                  blurRadius: 14,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.habitNameLabel,
                  style: Theme.of(context).textTheme.labelMedium!.copyWith(
                    color: p.inkBody,
                    letterSpacing: 0,
                  ),
                ),
                TextField(
                  controller: controller,
                  onChanged: onChanged,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.sentences,
                  style: nameStyle,
                  decoration: InputDecoration(
                    hintText: l10n.habitNameHint,
                    hintStyle: nameStyle.copyWith(color: p.inkTertiary),
                    border: InputBorder.none,
                    counterText: '',
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorPicker extends StatelessWidget {
  const _ColorPicker({required this.selected, required this.onPick});

  final HabitColor selected;
  final ValueChanged<HabitColor> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    return Row(
      children: [
        for (final (i, option) in HabitColor.values.indexed) ...[
          if (i > 0) const SizedBox(width: Spacing.sm),
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              selected: option == selected,
              label: colorName(l10n, option),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => onPick(option),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 36,
                  decoration: BoxDecoration(
                    color: option.color,
                    borderRadius: BorderRadius.circular(Radii.smd),
                    border: Border.all(
                      color: option == selected ? p.ink : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The localized name of a [HabitColor] (for screen readers).
String colorName(AppLocalizations l10n, HabitColor color) => switch (color) {
  HabitColor.coral => l10n.colorCoral,
  HabitColor.orange => l10n.colorOrange,
  HabitColor.yellow => l10n.colorYellow,
  HabitColor.green => l10n.colorGreen,
  HabitColor.blue => l10n.colorBlue,
  HabitColor.purple => l10n.colorPurple,
  HabitColor.pink => l10n.colorPink,
  HabitColor.teal => l10n.colorTeal,
};

/// "Every day" / "Some days" segmented control.
class _FrequencyToggle extends StatelessWidget {
  const _FrequencyToggle({required this.daily, required this.onChanged});

  final bool daily;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    Widget segment(String label, {required bool value}) {
      final on = daily == value;
      return Expanded(
        child: Semantics(
          container: true,
          button: true,
          selected: on,
          child: GestureDetector(
            onTap: () => onChanged(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? p.surfaceRaised : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleSmall!.copyWith(
                  color: on ? p.ink : p.inkBody,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(Spacing.xs),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          segment(l10n.habitEveryDay, value: true),
          segment(l10n.habitSomeDays, value: false),
        ],
      ),
    );
  }
}

/// S M T W T F S toggles, labelled in the user's locale.
class _DayPicker extends StatelessWidget {
  const _DayPicker({required this.days, required this.onToggle});

  final Set<int> days;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final symbols = DateFormat('', context.l10n.localeName).dateSymbols;
    return Row(
      children: [
        for (var day = 0; day < 7; day++) ...[
          if (day > 0) const SizedBox(width: 6),
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              selected: days.contains(day),
              label: symbols.STANDALONEWEEKDAYS[day],
              excludeSemantics: true,
              child: Material(
                color: days.contains(day) ? p.ink : p.surfaceRaised,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.smd),
                  side: BorderSide(color: p.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onToggle(day),
                  child: SizedBox(
                    height: ControlSizes.touch,
                    child: Center(
                      child: Text(
                        symbols.STANDALONENARROWWEEKDAYS[day],
                        style: Theme.of(context).textTheme.labelMedium!.mono
                            .copyWith(
                              fontWeight: FontWeight.w700,
                              color: days.contains(day)
                                  ? p.background
                                  : p.inkBody,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// "TAKING A BREAK?" — Archive and Delete (EditHabit).
class _BreakSection extends StatelessWidget {
  const _BreakSection({required this.onArchive, required this.onDelete});

  final VoidCallback onArchive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final rowTitle = textTheme.bodyMedium!.copyWith(
      fontWeight: FontWeight.w500,
      fontVariations: const [FontVariation.weight(500)],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: Spacing.sm, bottom: 6),
          child: Text(
            l10n.habitBreakHeading,
            style: textTheme.labelSmall!.mono.copyWith(color: p.inkBody),
          ),
        ),
        BakasCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: onArchive,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.md,
                    vertical: Spacing.smd,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.habitArchive, style: rowTitle),
                      const SizedBox(height: 2),
                      Text(
                        l10n.habitArchiveDetail,
                        style: textTheme.labelMedium!.copyWith(
                          color: p.inkBody,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, thickness: 1, color: p.surface),
              InkWell(
                onTap: onDelete,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: ControlSizes.medium,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.md,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l10n.habitDelete,
                        style: rowTitle.copyWith(
                          color: p.accentInk,
                          fontWeight: FontWeight.w600,
                          fontVariations: const [FontVariation.weight(600)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
