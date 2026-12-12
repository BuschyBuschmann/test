// `FieldHint`: Hinweis unter einem Eingabefeld, das fehlt oder nicht stimmt
// („Titel fehlt“). Eine Zeile aus Warnsymbol (`error`) und Text (`text1`), ohne
// Kasten (nie nur Farbe: Symbol und Wort); Live-Region, damit der Screenreader
// ihn beim Erscheinen ansagt.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

class FieldHint extends StatelessWidget {
  const FieldHint({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: CuraSpace.s2),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: CuraSpace.s1),
              child: CuraIcon(
                CuraIcons.alertTriangle,
                color: c.error,
                size: CuraDim.inlineStartIcon,
              ),
            ),
            const SizedBox(width: CuraSpace.s2),
            Expanded(
              child: Text(text, style: t.secondary.copyWith(color: c.text1)),
            ),
          ],
        ),
      ),
    );
  }
}
