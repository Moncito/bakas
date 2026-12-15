import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/features/habits/data/freeze_providers.dart';
import 'package:bakas/features/nightly/data/nightly_providers.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_tab_bar.dart';
import 'package:bakas/shared/widgets/tab_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The four tabs with the Bakas tab bar underneath.
///
/// At night it also opens "How was today?" once (PROJECT_PLAN §6.4), the
/// first time the tabs show after 10 PM; by day, StreakBroken once when a
/// streak of 3+ days broke yesterday.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  @override
  void initState() {
    super.initState();
    ref
      ..listenManual(askTonightProvider, (previous, next) {
        if (next.value != true || previous?.value == true) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(context.pushNamed(AppRoute.night.name));
        });
      }, fireImmediately: true)
      ..listenManual(streakToRescueProvider, (previous, next) {
        final habitId = next.value;
        if (habitId == null || previous?.value == habitId) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || ref.read(askTonightProvider).value == true) return;
          unawaited(
            context.pushNamed(
              AppRoute.streakBroken.name,
              pathParameters: {RouteParams.habitId: habitId},
            ),
          );
        });
      }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shell = widget.navigationShell;
    return Scaffold(
      body: shell,
      bottomNavigationBar: BakasTabBar(
        currentIndex: shell.currentIndex,
        // Tapping the open tab again returns to its first screen.
        onTap: (index) => shell.goBranch(
          index,
          initialLocation: index == shell.currentIndex,
        ),
        items: [
          BakasTabItem(glyph: TabGlyph.today, label: l10n.tabToday),
          BakasTabItem(glyph: TabGlyph.memories, label: l10n.tabMemories),
          BakasTabItem(glyph: TabGlyph.friends, label: l10n.tabFriends),
          BakasTabItem(glyph: TabGlyph.you, label: l10n.tabYou),
        ],
      ),
    );
  }
}
