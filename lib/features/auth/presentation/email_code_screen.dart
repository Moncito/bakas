import 'dart:async';

import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/auth/presentation/auth_messages.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Digits in a sign-in code.
const int codeLength = 6;

/// How long before another code can be asked for. Supabase allows one email
/// per address every 60 s by default.
const Duration resendCooldown = Duration(seconds: 60);

const double _boxHeight = 60;
const double _boxRadius = 14;
const double _boxGap = 8;

/// The prototype's EmailCode: type the 6-digit code sent to [email].
///
/// A right code signs in; the router then moves on by itself (Username for
/// new accounts, Today otherwise).
class EmailCodeScreen extends ConsumerStatefulWidget {
  const EmailCodeScreen({required this.email, super.key});

  final String email;

  @override
  ConsumerState<EmailCodeScreen> createState() => _EmailCodeScreenState();
}

class _EmailCodeScreenState extends ConsumerState<EmailCodeScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _ticker;
  late Duration _resendIn;
  AuthFailure? _error;
  bool _verifying = false;
  bool _resent = false;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _ticker?.cancel();
    _resendIn = resendCooldown;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _resendIn -= const Duration(seconds: 1));
      if (_resendIn <= Duration.zero) timer.cancel();
    });
  }

  void _onChanged(String value) {
    setState(() {
      _error = null;
      _resent = false;
    });
    if (value.length == codeLength) unawaited(_verify());
  }

  Future<void> _verify() async {
    if (_verifying || _code.text.length != codeLength) return;
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .verifyEmailCode(email: widget.email, code: _code.text);
      unawaited(HapticFeedback.lightImpact());
      // Signed in: the router leaves this screen by itself.
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
      setState(() {
        _verifying = false;
        _error = failure;
        _code.clear();
      });
      _focus.requestFocus();
    }
  }

  Future<void> _resend() async {
    setState(() {
      _error = null;
      _resent = false;
    });
    try {
      await ref.read(authRepositoryProvider).sendEmailCode(widget.email);
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure);
      return;
    }
    if (!mounted) return;
    setState(() {
      _resent = true;
      _code.clear();
      _startCooldown();
    });
  }

  String get _countdown {
    final seconds = _resendIn.inSeconds.clamp(0, 3600);
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final body = textTheme.bodyMedium!.copyWith(color: p.inkBody);
    final sent = l10n.codeSentTo(widget.email);
    final at = sent.indexOf(widget.email);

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
                  onPressed: _verifying ? null : () => context.pop(),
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
                    l10n.codeTitle,
                    emphasis: l10n.codeTitleEmphasis,
                    style: context.bakasText.onboardingTitle,
                  ),
                  const SizedBox(height: 10),
                  // "We sent a code to **sainty@email.com**. …"
                  Text.rich(
                    at < 0
                        ? TextSpan(text: sent)
                        : TextSpan(
                            children: [
                              TextSpan(text: sent.substring(0, at)),
                              TextSpan(
                                text: widget.email,
                                style: TextStyle(
                                  color: p.ink,
                                  fontWeight: FontWeight.w600,
                                  fontVariations: const [
                                    FontVariation.weight(600),
                                  ],
                                ),
                              ),
                              TextSpan(
                                text: sent.substring(at + widget.email.length),
                              ),
                            ],
                          ),
                    style: body,
                  ),
                  const SizedBox(height: 28),
                  _CodeBoxes(
                    controller: _code,
                    focusNode: _focus,
                    enabled: !_verifying,
                    semanticLabel: l10n.codeSemantics,
                    onChanged: _onChanged,
                  ),
                  if (_error case final error?)
                    AuthErrorText(authFailureMessage(l10n, error)),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_resendIn > Duration.zero)
                        Text(
                          l10n.codeResendIn(_countdown),
                          style: textTheme.labelMedium!.mono.copyWith(
                            color: p.inkBody,
                            letterSpacing: 0,
                          ),
                        )
                      else
                        BakasButton(
                          label: l10n.codeResend,
                          variant: BakasButtonVariant.text,
                          expand: false,
                          onPressed: _verifying ? null : _resend,
                        ),
                      if (_resent)
                        Text(
                          l10n.codeResent,
                          style: textTheme.labelMedium!.copyWith(
                            color: p.successInk,
                            letterSpacing: 0,
                          ),
                        ),
                    ],
                  ),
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
              child: BakasButton(
                label: l10n.codeVerify,
                loading: _verifying,
                onPressed: _code.text.length == codeLength ? _verify : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Six digit boxes over one invisible field, so paste and the keyboard's
/// one-time-code suggestion fill them all at once.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.semanticLabel,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final String semanticLabel;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final digitStyle = context.bakasText.statNumber;
    return Semantics(
      label: semanticLabel,
      textField: true,
      child: SizedBox(
        height: _boxHeight,
        child: Stack(
          children: [
            // The real input: transparent, under the boxes, catching taps.
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  enabled: enabled,
                  autofocus: true,
                  onChanged: onChanged,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  maxLength: codeLength,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    counterText: '',
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            IgnorePointer(
              child: ListenableBuilder(
                listenable: Listenable.merge([controller, focusNode]),
                builder: (context, _) {
                  final text = controller.text;
                  return Row(
                    children: [
                      for (var i = 0; i < codeLength; i++) ...[
                        if (i > 0) const SizedBox(width: _boxGap),
                        Expanded(
                          child: _CodeBox(
                            digit: i < text.length ? text[i] : '',
                            active:
                                focusNode.hasFocus &&
                                i == text.length.clamp(0, codeLength - 1),
                            style: digitStyle,
                            fill: p.surfaceRaised,
                            border: p.border,
                            activeBorder: p.ink,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CodeBox extends StatelessWidget {
  const _CodeBox({
    required this.digit,
    required this.active,
    required this.style,
    required this.fill,
    required this.border,
    required this.activeBorder,
  });

  final String digit;
  final bool active;
  final TextStyle style;
  final Color fill;
  final Color border;
  final Color activeBorder;

  @override
  Widget build(BuildContext context) => Container(
    height: _boxHeight,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(_boxRadius),
      border: Border.all(
        color: active ? activeBorder : border,
        width: active ? 2 : 1,
      ),
    ),
    child: Text(digit, style: style),
  );
}
