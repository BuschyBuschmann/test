// `DayBox` (Design-Brief v3 4, 7.1a): das Kästchen des Spielplans, 32 dp
// sichtbar, Hit-Area 48 dp. Zustände: erledigt (`ink` mit Haken), heute
// (`lead` mit Start-Dreieck, Ring 2 dp `text1` mit 2 dp Abstand), offen (Rand
// 2 dp `control`), ausgelassen (gestrichelt, Symbol ↷). Die Art „Ziel“
// (Ziel-Training) trägt das Stern-Symbol: offen `control`, heute mit kleinem
// Stern, erledigt Kupferstern auf `ink` (hell) bzw. `raised` (dunkel).
// Zustände tragen immer Form oder Symbol, nie nur Farbe.
import 'package:flutter/widgets.dart';

import '../../../logic/path_view_model.dart' show UnitState;
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../components/cura_pressable.dart';
import 'dashed_border.dart';

enum DayBoxKind { day, goal }

/// Fläche eines erledigten Ziel-Trainings, Pokalfeldes bzw. Kupfersymbols:
/// `ink` im hellen, `raised` im dunklen Thema (Kupfer nur dort, Brief 3.1).
Color rewardFieldOf(CuraColors c) => c.isDark ? c.raised : c.ink;

class DayBox extends StatelessWidget {
  const DayBox({
    super.key,
    required this.state,
    this.kind = DayBoxKind.day,
    this.onPressed,
    this.semanticLabel,
    this.semanticHint,
    this.focusNode,
    this.width = CuraSize.touchTarget,
  });

  final UnitState state;
  final DayBoxKind kind;
  final VoidCallback? onPressed;
  final String? semanticLabel;

  /// Hinweis für den Screenreader (Heute: „Doppeltippen zum Abhaken“).
  final String? semanticHint;

  /// Fokusknoten (Heute behält den Fokus nach dem Haken).
  final FocusNode? focusNode;

  /// Breite der Hit-Area (48 dp; im Spielplan unter 360 dp die Säule).
  final double width;

  /// Sichtbares Kästchen ohne Hit-Area und Ring (für Tests und Zeilen).
  static Widget visual(BuildContext context, UnitState state, DayBoxKind kind) {
    final CuraColors c = CuraColors.of(context);
    final BorderRadius r = BorderRadius.circular(CuraRadius.tile);
    final bool goal = kind == DayBoxKind.goal;
    Widget box(Color? fill, Widget? child, {Border? border}) => SizedBox.square(
      dimension: CuraSize.dayBox,
      child: DecoratedBox(
        decoration: BoxDecoration(color: fill, borderRadius: r, border: border),
        child: Center(child: child),
      ),
    );
    switch (state) {
      case UnitState.done:
        return goal
            ? box(
                rewardFieldOf(c),
                CuraIcon(CuraIcons.star, color: c.reward, filled: true),
              )
            : box(c.ink, CuraIcon(CuraIcons.check, color: c.onInk));
      case UnitState.today:
        final Widget inner = box(
          c.lead,
          goal
              ? Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    // Dreieck und Stern wachsen hier nicht mit: Die Box ist fest
                    // 32 dp, sonst überdeckte der Stern das Dreieck (F2-13).
                    CuraIcon(
                      CuraIcons.play,
                      color: c.onLead,
                      filled: true,
                      scaleWithText: false,
                    ),
                    Positioned(
                      top: CuraSpace.s1,
                      right: CuraSpace.s1,
                      child: CuraIcon(
                        CuraIcons.star,
                        color: c.onLead,
                        size: CuraDim.goalStarSmall,
                        scaleWithText: false,
                        filled: true,
                      ),
                    ),
                  ],
                )
              : CuraIcon(CuraIcons.play, color: c.onLead, filled: true),
        );
        return SizedBox.square(
          dimension: CuraDim.scheduleBoxToday,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                CuraRadius.tile + CuraDim.scheduleRingGap,
              ),
              border: Border.all(color: c.text1, width: CuraDim.scheduleStroke),
            ),
            child: Center(child: inner),
          ),
        );
      case UnitState.skipped:
        return SizedBox.square(
          dimension: CuraSize.dayBox,
          child: DashedBorder(
            color: c.control,
            radius: CuraRadius.tile,
            strokeWidth: CuraDim.scheduleStroke,
            child: Center(child: CuraIcon(CuraIcons.skip, color: c.text2)),
          ),
        );
      case UnitState.open:
        return box(
          null,
          goal ? CuraIcon(CuraIcons.star, color: c.control) : null,
          border: Border.all(color: c.control, width: CuraDim.scheduleStroke),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget core = SizedBox(
      width: width,
      height: CuraSize.touchTarget,
      child: Center(child: visual(context, state, kind)),
    );
    return CuraPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      semanticHint: semanticHint,
      focusNode: focusNode,
      ringRadius: CuraRadius.tile,
      builder: (BuildContext context, bool pressed) => core,
    );
  }
}
