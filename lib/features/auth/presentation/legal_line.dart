import 'package:bakas/core/links/links.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "By continuing you agree to the Terms and Privacy Policy." under
/// Welcome's sign-in button (v1 prototype), each name a link.
class LegalLine extends ConsumerStatefulWidget {
  const LegalLine({super.key});

  @override
  ConsumerState<LegalLine> createState() => _LegalLineState();
}

class _LegalLineState extends ConsumerState<LegalLine> {
  late final _terms = TapGestureRecognizer()
    ..onTap = () => ref.read(openLinkProvider)(BakasLinks.terms);
  late final _privacy = TapGestureRecognizer()
    ..onTap = () => ref.read(openLinkProvider)(BakasLinks.privacy);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final style = Theme.of(context).textTheme.labelSmall!.copyWith(
      color: p.inkSecondary,
      letterSpacing: 0,
      height: 16 / 11,
    );
    final link = style.copyWith(
      color: p.inkBody,
      decoration: TextDecoration.underline,
      decorationColor: p.inkBody,
    );
    final terms = l10n.legalTerms;
    final privacy = l10n.legalPrivacy;
    final line = l10n.legalAgree(terms, privacy);

    // Split the sentence around the two names, wherever the language puts
    // them.
    final spans = <InlineSpan>[];
    final marks = [
      (terms, _terms, line.indexOf(terms)),
      (privacy, _privacy, line.indexOf(privacy)),
    ]..sort((a, b) => a.$3.compareTo(b.$3));
    var offset = 0;
    for (final (name, recognizer, at) in marks) {
      if (at < offset) continue;
      spans
        ..add(TextSpan(text: line.substring(offset, at)))
        ..add(TextSpan(text: name, style: link, recognizer: recognizer));
      offset = at + name.length;
    }
    spans.add(TextSpan(text: line.substring(offset)));

    return Text.rich(
      TextSpan(style: style, children: spans),
      textAlign: TextAlign.center,
    );
  }
}
