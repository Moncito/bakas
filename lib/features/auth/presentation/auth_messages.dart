import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// What to tell the user about a sign-in [failure].
String authFailureMessage(AppLocalizations l10n, AuthFailure failure) =>
    switch (failure) {
      InvalidEmail() => l10n.emailInvalid,
      InvalidCode() => l10n.codeInvalid,
      RateLimited() => l10n.authRateLimited,
      NetworkFailure() => l10n.authOffline,
      UsernameTaken() ||
      UsernameInvalid() ||
      UnknownAuthFailure() => l10n.authFailed,
    };

/// An error line under a sign-in field, announced to screen readers.
class AuthErrorText extends StatelessWidget {
  const AuthErrorText(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Spacing.sm),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: Theme.of(context).textTheme.labelMedium!.copyWith(
          color: context.palette.accentInk,
          letterSpacing: 0,
        ),
      ),
    ),
  );
}
