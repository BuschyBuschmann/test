// Messung ohne Wortbruch (Brief v3-E4 6.1/8): Ein Text darf nur an Leerzeichen
// umbrechen. Passt das längste Wort nicht in die Breite, muss die Form
// wechseln (Zeilen statt Kacheln, Zellen gestapelt). Gemessen wird mit dem
// echten Schriftgrad und dem Schrift-Skalierer des Kontexts.
import 'package:flutter/widgets.dart';

/// Breite des längsten Worts von [text] in [style] mit [scaler].
double longestWordWidth(String text, TextStyle style, TextScaler scaler) {
  double widest = 0;
  for (final String word in text.split(' ')) {
    if (word.isEmpty) continue;
    final TextPainter painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    if (painter.width > widest) widest = painter.width;
    painter.dispose();
  }
  return widest;
}

/// `true`, wenn jedes Wort von [text] in [maxWidth] ohne Bruch passt.
bool wordsFit(
  BuildContext context,
  String text,
  TextStyle style,
  double maxWidth,
) =>
    longestWordWidth(text, style, MediaQuery.textScalerOf(context)) <= maxWidth;
