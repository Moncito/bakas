import 'package:flutter/widgets.dart';

/// [text] with the last occurrence of [emphasis] in italics — the
/// prototype's signature ("Magandang gabi, *Sainty*.", "Leave today's
/// *bakas*"). Both come from ARB, so translations choose what to stress.
class EmphasizedText extends StatelessWidget {
  const EmphasizedText(
    this.text, {
    required this.emphasis,
    this.style,
    super.key,
  });

  final String text;
  final String emphasis;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final start = emphasis.isEmpty ? -1 : text.lastIndexOf(emphasis);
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
    );
  }
}
