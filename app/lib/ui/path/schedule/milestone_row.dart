// `MilestoneRow` (Design-Brief v3 4, 7.1a, 7.5): der Phasen-Abschluss in der
// Tabelle. Pokalfeld 32 dp, Text, rechts der Status. Drei Zustände: erledigt
// („Phase 1 geschafft · erledigt“, Pokalfeld `ink`/`raised` mit Kupferpokal),
// heute (Start-Dreieck in `lead` und das Wort „heute“, Zeile wie die aktuelle
// Woche mit Balken) und offen (Rand `control`, „Phasen-Abschluss · Kommt in
// Woche 8“). Steht Manny auf der Zeile, ist sie 72 dp hoch.
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/path_view_model.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/cura_pressable.dart';
import 'day_box.dart' show rewardFieldOf;

class MilestoneRow extends StatelessWidget {
  const MilestoneRow({
    super.key,
    required this.phase,
    required this.onPressed,
    this.manny,
    this.stacked = false,
  });

  final PhaseView phase;
  final VoidCallback onPressed;

  /// Manny rechts in der Zeile (heute dran).
  final Widget? manny;

  /// Große Schrift: der Status steht unter dem Text.
  final bool stacked;

  UnitState get _state => phase.end.state;

  /// Screenreader: „Phasen-Abschluss, geschafft“ bzw. „… kommt in Woche 8“.
  String get semanticLabel => S.labelWithValue(S.unitPhaseEnd, switch (_state) {
    UnitState.done => S.phaseDone(phase.number),
    UnitState.today => S.todayWord,
    _ => S.hintComesInWeek(phase.endAfterWeek),
  });

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final UnitState s = _state;
    // Mit Manny ist rechts kein Platz für den Status: er steht unter dem Text.
    final bool stacked = this.stacked || manny != null;
    final bool done = s == UnitState.done;
    final bool today = s == UnitState.today;
    final Widget field = SizedBox.square(
      dimension: CuraSize.dayBox,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: done ? rewardFieldOf(c) : (today ? c.lead : null),
          borderRadius: BorderRadius.circular(CuraRadius.tile),
          border: done || today
              ? null
              : Border.all(color: c.control, width: CuraDim.scheduleStroke),
        ),
        child: Center(
          child: today
              ? CuraIcon(CuraIcons.play, color: c.onLead, filled: true)
              : CuraIcon(
                  CuraIcons.trophy,
                  color: done ? c.reward : c.control,
                  filled: done,
                ),
        ),
      ),
    );
    final String title = done ? S.phaseDone(phase.number) : S.unitPhaseEnd;
    final String status = done
        ? S.statusDone
        : today
        ? S.todayWord
        : S.hintComesInWeek(phase.endAfterWeek);
    final Widget titleText = Text(
      title,
      style: t.bodyStrong.copyWith(color: done ? c.text2 : c.text1),
    );
    final Widget statusText = Text(
      status,
      textAlign: stacked ? TextAlign.start : TextAlign.end,
      style: (today ? t.bodyStrong : t.secondary).copyWith(
        color: today ? c.text1 : c.text2,
      ),
    );
    final bool current = today;
    // Mit Manny ist rechts kein Platz für den Status: er steht unter dem Text.
    // Die Hit-Area ist 48 dp hoch (Manny: so hoch wie er), 4 dp Rand oben und
    // unten halten 8 dp zu den Nachbarzeilen (UI-V3-66).
    final Widget content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: CuraDim.scheduleInset),
        child: Row(
          children: <Widget>[
            field,
            const SizedBox(width: CuraSpace.s3),
            Expanded(
              child: stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[titleText, statusText],
                    )
                  : titleText,
            ),
            if (!stacked) ...<Widget>[
              const SizedBox(width: CuraSpace.s2),
              Flexible(child: statusText),
            ],
            if (manny != null) ...<Widget>[
              const SizedBox(width: CuraSpace.s2),
              manny!,
            ],
          ],
        ),
      ),
    );
    final Widget target = CuraPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      ringRadius: CuraRadius.control,
      builder: (BuildContext context, bool pressed) => content,
    );
    final Widget padded = Padding(
      padding: const EdgeInsets.symmetric(vertical: CuraSpace.s1),
      child: target,
    );
    if (!current) return padded;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.raised),
      child: Stack(
        children: <Widget>[
          padded,
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: CuraDim.scheduleBar,
            child: ColoredBox(color: c.text1),
          ),
        ],
      ),
    );
  }
}
