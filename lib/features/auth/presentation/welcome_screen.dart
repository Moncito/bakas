import 'package:bakas/core/brand.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/auth/presentation/app_icon_tile.dart';
import 'package:bakas/features/auth/presentation/legal_line.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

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
