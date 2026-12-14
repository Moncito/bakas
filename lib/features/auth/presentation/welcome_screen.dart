import 'package:bakas/core/brand.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/auth/presentation/legal_line.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const double _iconSize = 132;
const double _iconRadius = 30;
const double _iconGridWidth = 82;
const double _iconCellHeight = 22;
const double _iconCellRadius = 6;
const double _iconCellGap = 7;

/// The prototype's Welcome: the app icon, the wordmark and a way in.
///
/// Always dark, like the prototype, whatever the hour. Email is the only way
/// in for now: the prototype's Google and Apple buttons need native sign-in
/// set up first.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.night,
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          final p = context.palette;
          // Always dark: light status bar icons, whatever the app theme.
          return SystemBars(
            child: Scaffold(
              backgroundColor: p.background,
              body: SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) =>
                            SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Spacing.xl,
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Semantics(
                                      label: l10n.welcomeIconSemantics,
                                      image: true,
                                      child: const AppIconTile(),
                                    ),
                                    const SizedBox(height: 36),
                                    Text(
                                      Brand.wordmark,
                                      style: context.bakasText.heroWordmark,
                                      textScaler: headlineTextScaler(context),
                                    ),
                                    const SizedBox(height: Spacing.smd),
                                    Text(
                                      l10n.welcomeTagline,
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyLarge!
                                          .copyWith(color: p.inkBody),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Spacing.mlg,
                        0,
                        Spacing.mlg,
                        Spacing.xl,
                      ),
                      child: Column(
                        children: [
                          BakasButton(
                            label: l10n.welcomeContinueEmail,
                            onPressed: () =>
                                context.pushNamed(AppRoute.emailEntry.name),
                          ),
                          const SizedBox(height: Spacing.smd),
                          const LegalLine(),
                        ],
                      ),
                    ),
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

/// The app icon: a dark tile with a 3 × 3 grid whose center square glows.
/// Welcome shows it; Splash will animate the glow.
class AppIconTile extends StatelessWidget {
  const AppIconTile({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: _iconSize,
      height: _iconSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_iconRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, 0.7],
          colors: [p.border, p.background],
        ),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: SizedBox(
        width: _iconGridWidth,
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: _iconCellGap,
          crossAxisSpacing: _iconCellGap,
          mainAxisExtent: _iconCellHeight,
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < 9; i++)
              DecoratedBox(
                decoration: i == 4
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(_iconCellRadius),
                        gradient: RadialGradient(
                          center: const Alignment(-0.3, -0.44),
                          radius: 1,
                          colors: [p.glow1, p.glow2, p.glow3, p.glow4],
                          stops: const [0, 0.35, 0.7, 1],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: p.gridGlow,
                            blurRadius: 18,
                            spreadRadius: 5,
                          ),
                        ],
                      )
                    : BoxDecoration(
                        borderRadius: BorderRadius.circular(_iconCellRadius),
                        color: p.ink.withValues(alpha: 0.08),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
