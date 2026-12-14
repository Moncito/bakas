import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/auth/presentation/auth_messages.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/bakas_text_field.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Loose shape check before asking the server: something@something.tld.
final RegExp _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// The prototype's EmailEntry: type an email, get a 6-digit code.
/// The same code signs in or creates the account.
class EmailEntryScreen extends ConsumerStatefulWidget {
  const EmailEntryScreen({super.key});

  @override
  ConsumerState<EmailEntryScreen> createState() => _EmailEntryScreenState();
}

class _EmailEntryScreenState extends ConsumerState<EmailEntryScreen> {
  final _email = TextEditingController();
  AuthFailure? _error;
  bool _sending = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  String get _trimmed => _email.text.trim();

  Future<void> _send() async {
    if (_sending) return;
    if (!_emailShape.hasMatch(_trimmed)) {
      setState(() => _error = const InvalidEmail());
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final email = _trimmed;
    try {
      await ref.read(authRepositoryProvider).sendEmailCode(email);
    } on AuthFailure catch (failure) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = failure;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _sending = false);
    unawaited(HapticFeedback.lightImpact());
    unawaited(context.pushNamed(AppRoute.emailCode.name, extra: email));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  semanticLabel: l10n.authBack,
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.goNamed(AppRoute.welcome.name),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.lg,
                  28,
                  Spacing.lg,
                  Spacing.lg,
                ),
                children: [
                  EmphasizedText(
                    l10n.emailTitle,
                    emphasis: l10n.emailTitleEmphasis,
                    style: context.bakasText.onboardingTitle,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.emailBody,
                    style: textTheme.bodyMedium!.copyWith(color: p.inkBody),
                  ),
                  const SizedBox(height: 28),
                  BakasFieldLabel(l10n.emailLabel),
                  const SizedBox(height: Spacing.sm),
                  BakasTextField(
                    controller: _email,
                    semanticLabel: l10n.emailLabel,
                    autofocus: true,
                    autocorrect: false,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.send,
                    enabled: !_sending,
                    onChanged: (_) => setState(() => _error = null),
                    onSubmitted: (_) => unawaited(_send()),
                  ),
                  if (_error case final error?)
                    AuthErrorText(authFailureMessage(l10n, error)),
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
              child: Column(
                children: [
                  BakasButton(
                    label: l10n.emailSendCode,
                    loading: _sending,
                    onPressed: _trimmed.isEmpty ? null : _send,
                  ),
                  const SizedBox(height: Spacing.smd),
                  Text(
                    l10n.emailNewHere,
                    textAlign: TextAlign.center,
                    style: textTheme.labelMedium!.copyWith(
                      color: p.inkBody,
                      letterSpacing: 0,
                      fontWeight: FontWeight.w400,
                      fontVariations: const [FontVariation.weight(400)],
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
