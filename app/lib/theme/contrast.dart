// WCAG-2.x-Kontrast (relative Luminanz, sRGB) für die Token-Tests und die
// Matrix. Reiner Rechencode auf `Color`.
import 'dart:math' as math;
import 'dart:ui' show Color;

double _linear(double channel) {
  return channel <= 0.04045
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
}

/// Relative Luminanz einer **deckenden** Farbe (Alpha wird ignoriert).
double relativeLuminance(Color c) {
  return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b);
}

/// Kontrastverhältnis zweier deckender Farben (1 … 21).
double contrastRatio(Color a, Color b) {
  final double la = relativeLuminance(a);
  final double lb = relativeLuminance(b);
  final double hi = math.max(la, lb);
  final double lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Alpha-Komposition von `top` über einer deckenden `bottom`-Farbe im
/// sRGB-Raum (wie die Darstellung). Ergebnis ist deckend.
Color compose(Color top, Color bottom) {
  final double a = top.a;
  return Color.from(
    alpha: 1,
    red: top.r * a + bottom.r * (1 - a),
    green: top.g * a + bottom.g * (1 - a),
    blue: top.b * a + bottom.b * (1 - a),
  );
}

/// Kontrast von `fg` über `bg`, wobei `fg` auch halbtransparent sein darf
/// (z. B. `border-control` Weiß 40 %): erst über `bg` komponieren.
double contrastOver(Color fg, Color bg) => contrastRatio(compose(fg, bg), bg);

/// Ungünstigste Untergründe unter einer halbtransparenten Fläche (Brief 3.1:
/// Schwarz, Weiß, Mandarine; 3.2 zusätzlich Grau).
const List<Color> kWorstCaseGrounds = <Color>[
  Color(0xFF000000),
  Color(0xFFFFFFFF),
  Color(0xFFFF7A2E),
  Color(0xFF808080),
];

/// Kleinster Kontrast von [fg] gegen die Fläche [layer] (mit Alpha) über allen
/// [grounds] (Worst Case).
double worstCaseContrast(
  Color fg,
  Color layer, {
  List<Color> grounds = kWorstCaseGrounds,
}) {
  double worst = double.infinity;
  for (final Color g in grounds) {
    final double r = contrastRatio(fg, compose(layer, g));
    if (r < worst) worst = r;
  }
  return worst;
}
