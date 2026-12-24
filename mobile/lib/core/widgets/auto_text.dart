import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';

/// Text people or the AI wrote. Its own language decides the direction, not the app's.
class AutoText extends StatelessWidget {
  const AutoText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text(text, style: style, textDirection: directionOf(text));
}

/// The direction of [text] by its own language, or null when it is empty, which leaves the app's direction.
TextDirection? directionOf(String text) => text.trim().isEmpty
    ? null
    : intl.Bidi.detectRtlDirectionality(text)
    ? TextDirection.rtl
    : TextDirection.ltr;

/// Joins short facts with dots. Each keeps its own order, so Arabic, Latin letters and digits do not mix.
String joinFacts(Iterable<String> facts) => facts.map((f) => '\u2068$f\u2069').join(' · ');
