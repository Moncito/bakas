import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_tab_bar.dart';
import 'package:bakas/shared/widgets/tab_icons.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The four tabs with the Bakas tab bar underneath.
class AppShell extends StatelessWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: BakasTabBar(
        currentIndex: navigationShell.currentIndex,
        // Tapping the open tab again returns to its first screen.
        onTap: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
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
