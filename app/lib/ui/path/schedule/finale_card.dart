// `FinaleCard` (Design-Brief v3 4, 7.1a, 7.5): Return to Sport als Karte in
// `lead`. Symbolfeld 40 dp (`onLead` mit Fahne in `lead`), Titel `title`,
// Untertitel „Dein Ziel: zurück in deinen Sport.“, rechts die Zahl 28 mit
// „Woche“. Drei Zustände (E-V3-2): offen (Fahne), heute (Start-Dreieck und
// das Wort „heute“), erledigt (Pokal auf `ink` bzw. `raised`, „Return to
// Sport geschafft“). Wiederverwendbar im Ziel-Reiter des Eisbergs (V3-6):
// [manny] steht dann nicht, der Aufrufer setzt den Reiter selbst.
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../logic/path_view_model.dart' show UnitState;
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../components/cura_pressable.dart';
import 'day_box.dart' show rewardFieldOf;

class FinaleCard extends StatelessWidget {
  const FinaleCard({
    super.key,
    required this.state,
    required this.week,
    required this.onPressed,
    this.subtitle,
    this.trophy = false,
  });

  final UnitState state;

  /// Abweichender Untertitel (Reiter „Ziel“ im Eisberg, E-V3-4: „Heute · dein
  /// letztes Training im Plan“, „Nach Phase N“, „Geschafft“). Ohne Angabe
  /// wie im Spielplan.
  final String? subtitle;

  /// Reiter „Ziel“ (V3-6, E-V3-4): Symbolfeld immer mit Kupferpokal auf dem
  /// Belohnungsfeld, ohne Wochenzahl rechts und ohne Wort „heute“ (das steht im
  /// Untertitel).
  final bool trophy;

  /// Woche, in der Return to Sport kommt (Zahl rechts).
  final int week;
  final VoidCallback onPressed;

  /// Screenreader: „Return to Sport, Woche 12, gesperrt“ (Brief 9).
  static String labelFor(UnitState state, int week) {
    final String status = switch (state) {
      UnitState.done => S.statusDone,
      UnitState.today => S.todayWord,
      _ => S.statusLocked,
    };
    return S.labelWithValue(
      S.labelWithValue(S.unitBoss, S.weekTitle(week)),
      status,
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool done = state == UnitState.done;
    final bool today = state == UnitState.today;
    final Widget symbol = SizedBox.square(
      dimension: CuraDim.finaleSymbol,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: done || trophy ? rewardFieldOf(c) : c.onLead,
          borderRadius: BorderRadius.circular(CuraRadius.control),
        ),
        child: Center(
          child: done || trophy
              ? CuraIcon(CuraIcons.trophy, color: c.reward, filled: true)
              : CuraIcon(
                  today ? CuraIcons.play : CuraIcons.flag,
                  color: c.lead,
                  filled: today,
                ),
        ),
      ),
    );
    final String subtitle =
        this.subtitle ??
        (done
            ? S.doneTitle
            : today
            ? S.rtsLastTraining
            : S.hintBossGoal);
    return CuraPressable(
      onPressed: onPressed,
      semanticLabel: labelFor(state, week),
      ringRadius: CuraRadius.card,
      builder: (BuildContext context, bool pressed) {
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CuraSize.touchTarget),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.lead,
              borderRadius: BorderRadius.circular(CuraRadius.card),
              border: c.highContrast
                  ? Border.all(
                      color: c.cardBorder,
                      width: CuraSize.controlBorder,
                    )
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsets.all(CuraSpace.s3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  symbol,
                  const SizedBox(width: CuraSpace.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: CuraSpace.s2,
                          children: <Widget>[
                            Text(
                              S.unitBoss,
                              style: t.title.copyWith(color: c.onLead),
                            ),
                            if (today && !trophy)
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    CuraRadius.tile,
                                  ),
                                  border: Border.all(
                                    color: c.onLead,
                                    width: CuraSize.controlBorder,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: CuraSpace.s2,
                                  ),
                                  child: Text(
                                    S.todayWord,
                                    style: t.bodyStrong.copyWith(
                                      color: c.onLead,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Text(
                          subtitle,
                          style: t.secondary.copyWith(color: c.onLead2),
                        ),
                      ],
                    ),
                  ),
                  if (!trophy) ...<Widget>[
                    const SizedBox(width: CuraSpace.s3),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          S.countLabel(week),
                          style: t.finaleNumber.copyWith(color: c.onLead),
                        ),
                        Text(
                          S.tableWeek,
                          style: t.meta.copyWith(color: c.onLead2),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
