// `ValueLine` (Brief E-V3-11, 1): Wertzeile der Patientenübersicht. Das Wort
// steht links (`secondary`, `text2`), der Wert rechts (`secondary` 500,
// `text1`). Beide brechen um, nichts wird abgeschnitten. Passen Wort und Wert
// nicht in eine Zeile (große Schrift, schmale Kachel), stehen sie untereinander.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

class ValueLine extends StatelessWidget {
  const ValueLine({super.key, required this.word, required this.value});

  /// „Befinden“.
  final String word;

  /// „gut“.
  final String value;

  static double _width(BuildContext context, String text, TextStyle style) {
    final TextPainter p = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final double w = p.width.ceilToDouble() + 1;
    p.dispose();
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle wordStyle = t.secondary.copyWith(color: c.text2);
    final TextStyle valueStyle = t.secondary.copyWith(
      color: c.text1,
      fontWeight: FontWeight.w500,
    );
    return Semantics(
      container: true,
      label: S.labelWithValue(word, value),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final bool stacked =
              _width(context, word, wordStyle) +
                  _width(context, value, valueStyle) +
                  CuraSpace.s3 >
              box.maxWidth;
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(word, style: wordStyle),
                Text(value, style: valueStyle),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: Text(word, style: wordStyle)),
              const SizedBox(width: CuraSpace.s3),
              Text(value, style: valueStyle, textAlign: TextAlign.end),
            ],
          );
        },
      ),
    );
  }
}
