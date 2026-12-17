import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Community guidelines (PROJECT_PLAN §6.2): what's okay to share, and what
/// happens when something isn't. Opened from Settings › ABOUT. No artboard;
/// it follows Delete account's title and body.
class CommunityGuidelinesScreen extends StatelessWidget {
  const CommunityGuidelinesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final body = textTheme.bodyMedium!.copyWith(color: p.inkBody);
    final sections = [
      (l10n.guidelinesOwnHeading, l10n.guidelinesOwnBody),
      (l10n.guidelinesKindHeading, l10n.guidelinesKindBody),
      (l10n.guidelinesSafeHeading, l10n.guidelinesSafeBody),
      (l10n.guidelinesSpamHeading, l10n.guidelinesSpamBody),
      (l10n.guidelinesPrivacyHeading, l10n.guidelinesPrivacyBody),
      (l10n.guidelinesReportHeading, l10n.guidelinesReportBody),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.sm,
                Spacing.md,
                0,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: BakasIconButton(
                  icon: Icons.chevron_left_rounded,
                  semanticLabel: l10n.guidelinesBack,
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.goNamed(AppRoute.settings.name),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.mlg,
                  Spacing.mlg,
                  Spacing.mlg,
                  Spacing.lg,
                ),
                children: [
                  Semantics(
                    header: true,
                    child: EmphasizedText(
                      l10n.guidelinesTitle,
                      emphasis: l10n.guidelinesTitleEmphasis,
                      style: context.bakasText.screenTitle,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(l10n.guidelinesIntro, style: body),
                  for (final (heading, text) in sections) ...[
                    const SizedBox(height: Spacing.mlg),
                    Semantics(
                      header: true,
                      child: Text(heading, style: textTheme.titleSmall),
                    ),
                    const SizedBox(height: Spacing.xs),
                    Text(text, style: body),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
