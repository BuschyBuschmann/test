// `MilestoneRow` (Design-Brief v3 4, 7.1a, 7.5): der Phasen-Abschluss in der
// Tabelle. Pokalfeld 32 dp, Text, rechts der Status. Zustände nach E-V3-7,
// Tabelle 3.6: ausgelassener Abschluss (Feld gestrichelt mit ↷, Titel „Phase N
// ausgelassen“ bzw. „teilweise erledigt“, Status „Abschluss ausgelassen“; Tipp
// öffnet nur den Hinweis). Sonst drei Zustände: erledigt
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
import 'dashed_border.dart';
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

  /// Unverändert angenommen (Aufrufer); der Status steht immer unter dem Titel.
  final bool stacked;

  UnitState get _state => phase.end.state;

  /// Gesperrte Phase (nach der aktiven), deren Einheiten schon erledigt sind
  /// (RTS erledigt, Physio schaltet zurück): ohne Ergebnis, wie ein offener
  /// Abschluss („Kommt in Woche W“); das erledigte Kästchen bleibt sichtbar.
  bool get _lockedDone =>
      phase.tabState == PathTabState.locked && _state == UnitState.done;

  /// Titel nach Tabelle 3.6 (E-V3-7): nennt das Ergebnis der Phase. Ein
  /// erledigter Abschluss in einer nicht vollständig erledigten Phase heißt
  /// „teilweise erledigt“; offen oder heute bleibt „Phasen-Abschluss“.
  String get _title => switch (_state) {
    UnitState.done when _lockedDone => S.unitPhaseEnd,
    UnitState.done =>
      phase.isComplete
          ? S.phaseDone(phase.number)
          : S.phasePartial(phase.number),
    UnitState.skipped =>
      phase.outcome == PhaseOutcome.partial
          ? S.phasePartial(phase.number)
          : S.phaseSkipped(phase.number),
    _ => S.unitPhaseEnd,
  };

  /// Status nach Tabelle 3.6: bei vollständiger Phase „erledigt“, sonst der
  /// Zustand des Abschlusses.
  String get _status => switch (_state) {
    UnitState.done when _lockedDone => S.hintComesInWeek(phase.endAfterWeek),
    UnitState.done => phase.isComplete ? S.statusDone : S.phaseEndDone,
    UnitState.skipped => S.phaseEndSkipped,
    UnitState.today => S.todayWord,
    UnitState.open => S.hintComesInWeek(phase.endAfterWeek),
  };

  /// Screenreader: „Phasen-Abschluss, Phase 1 geschafft“, bei teilweiser
  /// Phase mit dem Zustand des Abschlusses, offen „… kommt in Woche 8“.
  String get semanticLabel {
    switch (_state) {
      case UnitState.done when _lockedDone:
        return S.labelWithValue(
          S.unitPhaseEnd,
          S.hintComesInWeek(phase.endAfterWeek),
        );
      case UnitState.done:
        return S.labelWithValue(
          S.unitPhaseEnd,
          phase.isComplete
              ? S.phaseDone(phase.number)
              : S.labelWithValue(_title, _status),
        );
      case UnitState.skipped:
        return S.labelWithValue(
          S.unitPhaseEnd,
          phase.outcome == PhaseOutcome.partial
              ? S.labelWithValue(_title, _status)
              : _title,
        );
      case UnitState.today:
        return S.labelWithValue(S.unitPhaseEnd, S.todayWord);
      case UnitState.open:
        return S.labelWithValue(
          S.unitPhaseEnd,
          S.hintComesInWeek(phase.endAfterWeek),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final UnitState s = _state;
    // Der Status steht wie in den Wochenzeilen immer unter dem Titel (m5).
    final bool done = s == UnitState.done;
    final bool today = s == UnitState.today;
    final bool skipped = s == UnitState.skipped;
    // Titel früherer Phasen (Ergebnis feststeht) in `text2`, „heute“ `text1`.
    final bool past = done || skipped;
    final Widget field = SizedBox.square(
      dimension: CuraSize.dayBox,
      child: skipped
          ? DashedBorder(
              color: c.control,
              radius: CuraRadius.tile,
              strokeWidth: CuraDim.scheduleStroke,
              child: Center(child: CuraIcon(CuraIcons.skip, color: c.text2)),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: done ? rewardFieldOf(c) : (today ? c.lead : null),
                borderRadius: BorderRadius.circular(CuraRadius.tile),
                border: done || today
                    ? null
                    : Border.all(
                        color: c.control,
                        width: CuraDim.scheduleStroke,
                      ),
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
    final Widget titleText = Text(
      _title,
      style: t.bodyStrong.copyWith(color: past ? c.text2 : c.text1),
    );
    final Widget statusText = Text(
      _status,
      textAlign: TextAlign.start,
      style: (today ? t.bodyStrong : t.secondary).copyWith(
        color: today ? c.text1 : c.text2,
      ),
    );
    final bool current = today;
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[titleText, statusText],
              ),
            ),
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
