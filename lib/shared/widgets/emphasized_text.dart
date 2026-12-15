import 'package:flutter/widgets.dart';

/// Text this big or bigger is a headline (the serif titles, 28 pt and up).
const double headlineMinSize = 28;

/// How far headlines grow with the phone's text size. They're already
/// large; letting them grow like body text splits words mid-way at the
/// accessibility sizes. Body text still grows fully.
const double headlineMaxScale = 1.3;

/// The text scaler for a headline: the phone's, capped at
/// [headlineMaxScale].
TextScaler headlineTextScaler(BuildContext context) =>
    MediaQuery.textScalerOf(context).clamp(maxScaleFactor: headlineMaxScale);

/// [text] with the last occurrence of [emphasis] in italics — the
/// prototype's signature ("Magandang gabi, *Sainty*.", "Leave today's
/// *bakas*"). Both come from ARB, so translations choose what to stress.
///
/// Headline sizes grow with the phone's text size only up to
/// [headlineMaxScale].
class EmphasizedText extends StatelessWidget {
  const EmphasizedText(
    this.text, {
    required this.emphasis,
    this.style,
    this.textAlign,
    super.key,
  });

  final String text;
  final String emphasis;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final start = emphasis.isEmpty ? -1 : text.lastIndexOf(emphasis);
    final size = (style ?? DefaultTextStyle.of(context).style).fontSize ?? 0;
    return Text.rich(
      TextSpan(
        children: start < 0
            ? [TextSpan(text: text)]
            : [
                TextSpan(text: text.substring(0, start)),
                TextSpan(
                  text: emphasis,
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
                TextSpan(text: text.substring(start + emphasis.length)),
              ],
      ),
      style: style,
      textAlign: textAlign,
      textScaler: size >= headlineMinSize ? headlineTextScaler(context) : null,
    );
  }
}
