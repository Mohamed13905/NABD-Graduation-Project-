import 'package:flutter/painting.dart';

/// A clinic's two colours, and the shades made from them. Same mixes as the web app.
class Brand {
  const Brand({required this.primary, required this.secondary});

  /// From the server's `#RRGGBB` values.
  factory Brand.fromHex(String primary, String secondary) => Brand(primary: _parse(primary), secondary: _parse(secondary));

  static const nabd = Brand(primary: Color(0xFF0B8FAC), secondary: Color(0xFF7BC1B7));

  final Color primary;
  final Color secondary;

  /// Soft mint, #D2EBE7 for NABD.
  Color get soft => Color.lerp(secondary, const Color(0xFFFFFFFF), 0.67)!;

  /// The primary colour made darker, for text on [soft].
  Color get deep => Color.lerp(primary, const Color(0xFF000000), 0.38)!;

  static Color _parse(String hex) {
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex)) throw FormatException('Not a colour: $hex');
    return Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
  }

  @override
  bool operator ==(Object other) => other is Brand && other.primary == primary && other.secondary == secondary;

  @override
  int get hashCode => Object.hash(primary, secondary);
}

/// WCAG contrast between two opaque colours, from 1 to 21.
double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

/// White on most colours, and dark text on light ones a clinic may choose.
Color onColor(Color background) => contrast(background, const Color(0xFFFFFFFF)) >= 3 ? const Color(0xFFFFFFFF) : const Color(0xFF16232D);

/// [color], moved toward [toward] only as far as needed to be readable on [on]. A clinic may choose any colours.
Color readable(Color color, {required Color on, required Color toward, required double ratio}) {
  for (var step = 0; step < 10; step++) {
    final mixed = Color.lerp(color, toward, step / 10)!;
    if (contrast(mixed, on) >= ratio) return mixed;
  }
  return toward;
}
