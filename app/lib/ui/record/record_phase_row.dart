// `RecordPhaseRow` (Plan 9 „Akte“, B3-A2; Design-Brief v3 7.12): eine Phase im
// Plan-Überblick der Karte „Verletzung und Plan“. Titel, „N Wochen · N
// Übungen“, die aktuelle Phase trägt das Symbol ▶ **und** den Text „aktuell“
// (nie nur Farbe oder Symbol). Keine Übungen selbst, kein Fortschritt.
//
// Der Baustein kennt keine Sitzung: er bekommt die [PlanPhaseLine]. Screenreader:
// ein Knoten mit dem vollständigen Label („Phase, Aufbau, 4 Wochen, 6 Übungen,
// aktuell“).
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../logic/record_view.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';

class RecordPhaseRow extends StatelessWidget {
  const RecordPhaseRow({super.key, required this.line});

  final PlanPhaseLine line;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: S.recordPhaseLabel(
        title: line.title,
        weeks: line.weeks,
        exercises: line.exerciseCount,
        current: line.isCurrent,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Titel und Marke „aktuell“ in einer Zeile (alle Phasen gleich
            // hoch); bei großer Schrift darf die Marke darunter umbrechen.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.start,
              spacing: CuraSpace.s2,
              children: <Widget>[
                Text(line.title, style: t.bodyStrong.copyWith(color: c.text1)),
                if (line.isCurrent)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: CuraSpace.s1),
                        child: CuraIcon(
                          CuraIcons.play,
                          color: c.leadText,
                          size: CuraDim.inlineStartIcon,
                          filled: true,
                        ),
                      ),
                      const SizedBox(width: CuraSpace.s1),
                      Text(
                        S.recordCurrent,
                        style: t.bodyStrong.copyWith(color: c.text1),
                      ),
                    ],
                  ),
              ],
            ),
            Text(
              S.labelWithMeta(
                S.recordWeeks(line.weeks),
                S.recordExercises(line.exerciseCount),
              ),
              style: t.secondary.copyWith(color: c.text2),
            ),
          ],
        ),
      ),
    );
  }
}
