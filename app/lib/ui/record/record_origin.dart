// Herkunftszeile der Akte (Plan 9 „Akte“, B3-A4, B3-A9; Design-Brief v3 7.12):
// Einträge des Physios tragen ein Schloss und „Von deinem Physio, nur lesen“,
// eigene Einträge „Von dir“. Geteilt von Termin-Zeile und Krankengeschichte.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

/// Herkunft: [own] = „Von dir“ (Text), sonst Schloss und „Von deinem Physio,
/// nur lesen“. Das Symbol trägt keine eigene Semantik: die Zeile, in der die
/// Herkunft steht, hat ein zusammengesetztes Label.
class RecordOriginLine extends StatelessWidget {
  const RecordOriginLine({super.key, required this.own});

  final bool own;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    if (own) {
      return Text(S.recordFromYou, style: t.secondary.copyWith(color: c.text2));
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: CuraSpace.s1),
          child: CuraIcon(
            CuraIcons.lock,
            color: c.text2,
            size: CuraDim.inlineStartIcon,
          ),
        ),
        const SizedBox(width: CuraSpace.s1),
        Expanded(
          child: Text(
            S.recordReadOnlyFromPhysio,
            style: t.secondary.copyWith(color: c.text2),
          ),
        ),
      ],
    );
  }
}
