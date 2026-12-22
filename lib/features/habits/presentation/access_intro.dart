import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/promises_card.dart';
import 'package:flutter/material.dart';

/// What the microphone or the phone's location is for, in the layout of the
/// prototype's Permissions, shown before the system prompt (§6.2). Its one
/// button leads to the prompt.
class AccessIntro extends StatelessWidget {
  const AccessIntro({
    required this.title,
    required this.titleEmphasis,
    required this.body,
    required this.promises,
    required this.continueLabel,
    required this.asking,
    required this.onContinue,
    super.key,
  });

  final String title;
  final String titleEmphasis;
  final String body;
  final List<Promise> promises;
  final String continueLabel;

  /// The system prompt is up.
  final bool asking;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.md,
                  Spacing.xxl,
                  Spacing.md,
                  Spacing.md,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: EmphasizedText(
                            title,
                            emphasis: titleEmphasis,
                            style: context.bakasText.screenTitle,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          body,
                          style: Theme.of(context).textTheme.bodyMedium!
                              .copyWith(color: context.palette.inkBody),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Spacing.lg),
                  PromisesCard(promises: promises),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.mlg,
                Spacing.sm,
                Spacing.mlg,
                Spacing.md,
              ),
              child: BakasButton(
                label: continueLabel,
                loading: asking,
                onPressed: asking ? null : onContinue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
