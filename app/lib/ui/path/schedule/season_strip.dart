// `SeasonStrip` (Design-Brief v3 4, 7.5): die Saison auf der Tafel. 12
// Wochenfelder (32 dp hoch, Radius 4) in den Phasen mit 12 dp Abstand,
// Phasenlabel darunter, am Ende ein Finalfeld mit Fahne (Rahmen 2 dp).
// Erledigt gefüllt, aktuell mit Rahmen 2 dp und Teilfüllung (Anteil der
// Woche), offen leer. Die Woche steht auch als Text im Titel; der Streifen ist
// für den Screenreader ausgeblendet. Die Zahl der Felder folgt dem Pfad (im
// Phasenpfad können Phasen mehr oder weniger als vier Wochen haben).
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/path_view_model.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';

class SeasonStrip extends StatelessWidget {
  const SeasonStrip({super.key, required this.phases, required this.finale});

  final List<PhaseView> phases;

  /// Zustand der Einheit Return to Sport (`null` ohne Pfad).
  final UnitState? finale;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Color empty = c.isDark ? c.raised : c.leadStrong;
    Widget field(WeekView w) {
      final UnitState s = w.nodeState;
      final bool done = s == UnitState.done;
      final bool current = w.hasToday;
      final double part = w.doneCount / kWeekGoalTotal;
      return Expanded(
        child: SizedBox(
          height: CuraDim.seasonField,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: done ? c.boardNum : empty,
              borderRadius: BorderRadius.circular(CuraDim.seasonFieldRadius),
              border: current
                  ? Border.all(color: c.boardNum, width: CuraDim.scheduleStroke)
                  : null,
            ),
            child: current && part > 0
                ? Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: part,
                      widthFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: c.boardNum),
                      ),
                    ),
                  )
                : null,
          ),
        ),
      );
    }

    final List<Widget> groups = <Widget>[];
    for (int i = 0; i < phases.length; i++) {
      final PhaseView p = phases[i];
      if (i > 0) groups.add(const SizedBox(width: CuraDim.seasonPhaseGap));
      groups.add(
        Expanded(
          flex: math.max(p.weekCount, 1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  for (int k = 0; k < p.weeks.length; k++) ...<Widget>[
                    if (k > 0) const SizedBox(width: CuraSpace.s1),
                    field(p.weeks[k]),
                  ],
                ],
              ),
              const SizedBox(height: CuraSpace.s2),
              Text(
                S.icebergPhaseTab(p.number),
                style: t.meta.copyWith(color: c.boardText2),
              ),
            ],
          ),
        ),
      );
    }
    final bool finaleOn = finale == UnitState.done || finale == UnitState.today;
    return ExcludeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ...groups,
          const SizedBox(width: CuraDim.seasonPhaseGap),
          SizedBox.square(
            dimension: CuraDim.seasonField,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: finaleOn ? c.boardNum : null,
                borderRadius: BorderRadius.circular(CuraDim.seasonFieldRadius),
                border: Border.all(
                  color: c.boardNum,
                  width: CuraDim.scheduleStroke,
                ),
              ),
              child: Center(
                child: CuraIcon(
                  CuraIcons.flag,
                  color: finaleOn ? c.board : c.boardNum,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
