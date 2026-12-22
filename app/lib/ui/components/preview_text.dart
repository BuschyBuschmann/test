// `PreviewText` (Brief E-V3-11, 2.4): Vorschau eines längeren Textes in einer
// Kachel. Unter 130 % Schrift endet sie nach [lines] Zeilen mit „…“; ist
// [unlimited] gesetzt (ab 130 %), steht der Text vollständig. Der Text wird
// nur hier gekürzt, nie still durch eine Zeilengrenze des Layouts; das Detail
// zeigt immer den ganzen Text. Gemessen wird mit `TextPainter`, nicht mit
// `maxLines`.
import 'package:flutter/widgets.dart';

class PreviewText extends StatelessWidget {
  const PreviewText({
    super.key,
    required this.text,
    required this.style,
    required this.lines,
    this.unlimited = false,
  });

  final String text;
  final TextStyle style;

  /// Höchstzahl der Zeilen vor dem „…“.
  final int lines;

  /// Der Text steht vollständig (große Schrift).
  final bool unlimited;

  static const String ellipsis = '…';

  static bool _fits(
    String candidate,
    TextStyle style,
    TextDirection dir,
    TextScaler scaler,
    double width,
    int lines,
  ) {
    final TextPainter p = TextPainter(
      text: TextSpan(text: candidate, style: style),
      textDirection: dir,
      textScaler: scaler,
    )..layout(maxWidth: width);
    final int n = p.computeLineMetrics().length;
    p.dispose();
    return n <= lines;
  }

  /// Der gekürzte Text für [width]; ohne Kürzung der Originaltext.
  static String shorten(
    String text,
    TextStyle style,
    TextDirection dir,
    TextScaler scaler,
    double width,
    int lines,
  ) {
    if (_fits(text, style, dir, scaler, width, lines)) return text;
    int low = 0;
    int high = text.length;
    while (low < high) {
      final int mid = (low + high + 1) ~/ 2;
      final String cut = _cut(text, mid);
      if (_fits('$cut$ellipsis', style, dir, scaler, width, lines)) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return '${_cut(text, low)}$ellipsis';
  }

  static String _cut(String text, int end) {
    int e = end;
    // Kein halbes Ersatzzeichenpaar.
    if (e > 0 && e < text.length) {
      final int unit = text.codeUnitAt(e - 1);
      if (unit >= 0xD800 && unit <= 0xDBFF) e--;
    }
    return text.substring(0, e).trimRight();
  }

  @override
  Widget build(BuildContext context) {
    if (unlimited) return Text(text, style: style);
    final TextStyle merged = DefaultTextStyle.of(context).style.merge(style);
    final TextDirection dir = Directionality.of(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => Text(
        shorten(text, merged, dir, scaler, box.maxWidth, lines),
        style: style,
      ),
    );
  }
}
