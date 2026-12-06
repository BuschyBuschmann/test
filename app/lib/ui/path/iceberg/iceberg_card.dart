// Karte unten im Eisberg (Design-Brief v3 7.6, E-V3-2, E-V3-4; UI-V3-47):
// schwebt über dem Unterwasserteil und folgt dem Thema (`card`, Haarlinie,
// Schatten nur hell, Rand im Hohen Kontrast).
//
// - Reiter der aktuellen Phase: Titel = Einheit („Trainingstag 3“), Zeile
//   „Woche 5 · Wochenziel 2 von 4“, rechts „Starten“ (Fläche `lead`).
// - Vergangene Phase: „Phase 1 geschafft · 4 Wochen“; kommende Phase:
//   „Phase 3 · kommt in Woche 9“; beide ohne Startknopf, mit „Zur aktuellen
//   Phase“.
// - Reiter „Ziel“: „Return to Sport“ mit „Alle N Phasen geschafft“ und
//   „Starten“, sobald Return to Sport heute dran ist; geschafft:
//   „Return to Sport geschafft“; gesperrt: „Return to Sport kommt in Woche N“
//   mit „Zur aktuellen Phase“.
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/path_view_model.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/cura_buttons.dart';
import '../../components/cura_card.dart' show PressScale;
import '../../components/cura_pressable.dart';

/// Inhalt der Karte für einen Reiter.
class IcebergCardContent {
  const IcebergCardContent({
    required this.title,
    this.line,
    this.start = false,
    this.toCurrent = false,
  });

  final String title;
  final String? line;

  /// Knopf „Starten“.
  final bool start;

  /// Textknopf „Zur aktuellen Phase“.
  final bool toCurrent;

  /// Inhalt für den Reiter [index] (0-basiert; Phasenzahl = „Ziel“).
  factory IcebergCardContent.of(PathViewModel m, int index) {
    if (index >= m.phases.length) {
      final int n = m.phases.length;
      return switch (m.goalState) {
        // TODO(F2-4b1): `S.allPhasesDone(n)` ist falsch, wenn RTS nach einer
        // ausgelassenen Phase kommt; stattdessen `PathViewModel.allPhasesDone`
        // bzw. `phasesDoneCount` auswerten.
        GoalTabState.today => IcebergCardContent(
          title: S.unitBoss,
          line: S.allPhasesDone(n),
          start: true,
        ),
        // TODO(F2-4b1): wie oben (`allPhasesDone`/`phasesDoneCount`).
        GoalTabState.done => IcebergCardContent(
          title: S.bossDone,
          line: S.allPhasesDone(n),
        ),
        GoalTabState.locked => IcebergCardContent(
          title: S.unitBoss,
          line: m.boss == null ? null : S.hintBossComesInWeek(m.boss!.week),
          toCurrent: true,
        ),
      };
    }
    final PhaseView p = m.phases[index];
    switch (p.tabState) {
      // TODO(F2-4b1): Zwischenlösung (F2-3b). `skipped` („ausgelassen“ bzw.
      // „teilweise erledigt“, E-V3-7) zeigt vorerst das bisherige Aussehen von
      // `done`; „Phase N geschafft“ und `S.allPhasesDone` gelten fachlich nur
      // bei `PhaseView.isComplete` bzw. `PathViewModel.allPhasesDone`.
      case PathTabState.done:
      case PathTabState.skipped:
        return IcebergCardContent(
          title: S.phaseDoneWeeks(p.number, p.weekCount),
          toCurrent: true,
        );
      case PathTabState.locked:
        return IcebergCardContent(
          title: S.phaseComesInWeek(p.number, p.firstWeek),
          toCurrent: true,
        );
      case PathTabState.current:
        final UnitView? today = m.today;
        if (today == null) {
          return IcebergCardContent(
            title: S.phaseDoneWeeks(p.number, p.weekCount),
          );
        }
        return IcebergCardContent(
          title: today.name,
          line: S.icebergWeekLine(
            m.weekGoalWeek,
            m.weekGoalDone,
            m.weekGoalTotal,
          ),
          start: true,
        );
    }
  }
}

class IcebergCard extends StatelessWidget {
  const IcebergCard({
    super.key,
    required this.content,
    required this.onStart,
    required this.onToCurrent,
  });

  final IcebergCardContent content;
  final VoidCallback onStart;
  final VoidCallback onToCurrent;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Widget text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          content.title,
          style: (content.line == null ? t.heading : t.title).copyWith(
            color: c.text1,
          ),
        ),
        if (content.line != null)
          Text(content.line!, style: t.secondary.copyWith(color: c.text2)),
      ],
    );
    final Widget? action = content.start
        ? _StartButton(onPressed: onStart)
        : content.toCurrent
        ? CuraTextButton(label: S.toCurrentPhase, onPressed: onToCurrent)
        : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(CuraRadius.card),
        border: Border.all(
          color: c.cardBorder,
          width: c.highContrast ? CuraSize.controlBorder : CuraSize.hairline,
        ),
        boxShadow: c.highContrast
            ? null
            : CuraShadow.floatingLarge(dark: c.isDark),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          CuraSpace.s4,
          CuraSpace.s3,
          CuraSpace.s3,
          CuraSpace.s3,
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: CuraSpace.s3,
          runSpacing: CuraSpace.s2,
          children: <Widget>[text, ?action],
        ),
      ),
    );
  }
}

/// „Starten“ klein (Brief 7.6): 48 dp, Fläche `lead`, Start-Dreieck und Text
/// `onLead`, Radius 10.
class _StartButton extends StatelessWidget {
  const _StartButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return CuraPressable(
      onPressed: onPressed,
      semanticLabel: S.start,
      ringRadius: CuraRadius.control,
      builder: (BuildContext context, bool pressed) => PressScale(
        pressed: pressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CuraDim.icebergStartHeight,
            minWidth: CuraSize.touchTarget,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.lead,
              borderRadius: BorderRadius.circular(CuraRadius.control),
              border: c.highContrast
                  ? Border.all(
                      color: c.cardBorder,
                      width: CuraSize.controlBorder,
                    )
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CuraDim.buttonPaddingH,
                vertical: CuraSpace.s2,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CuraIcon(CuraIcons.play, color: c.onLead, filled: true),
                  const SizedBox(width: CuraSpace.s2),
                  Flexible(
                    child: Text(
                      S.start,
                      style: t.button.copyWith(color: c.onLead),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
