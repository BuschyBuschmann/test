// `ExerciseCard` (Design-Brief v3 4, 6, 7.1a, 7.3): die Übungskarte von Heute D.
// Karte `lead`, Radius 28, Innenabstand 20. Oben die `SegmentBar` der Übungen
// des Tages, darunter „Trainingstag 3 · Übung 2 von 3“ (bei Ziel-Training,
// Phasen-Abschluss und Return to Sport mit Symbol Stern, Pokal, Fahne) und
// „ca. 20 Min“, der Name (`cardTitle`), die Meta und unten links der Startknopf;
// Manny steht rechts unten und ragt 12 dp über die Kartenkante. Zwei Kanten
// dahinter (6 dp versetzt, `raised`) zeigen den Stapel. Tipp auf Name und Meta
// (oder die freie Fläche) öffnet das Übungsdetail; Wischen wechselt die Übung,
// ist aber nie der einzige Weg (Aufrufer: „Vorige“ und „Nächste“).
//
// Alles erledigt: „Heute erledigt“, Zeile „Wochenziel · N von 4 Trainings“,
// Manny freudig, kein Startknopf.
import 'package:flutter/widgets.dart';

import '../../../l10n/strings_de.dart';
import '../../../theme/cura_colors.dart';
import '../../../theme/cura_component_metrics.dart';
import '../../../theme/cura_icons.dart';
import '../../../theme/cura_metrics.dart';
import '../../../theme/cura_typography.dart';
import '../../../theme/tokens.dart' show TypeScale;
import '../../components/cura_buttons.dart';
import '../../components/cura_pressable.dart';
import '../../components/manny.dart';
import '../../components/segment_bar.dart';
import '../today_data.dart';

class ExerciseCard extends StatelessWidget {
  const ExerciseCard({
    super.key,
    required this.kicker,
    required this.duration,
    required this.title,
    required this.meta,
    required this.semanticLabel,
    required this.segments,
    required this.segmentsDone,
    required this.onOpenDetail,
    required this.onMannyTap,
    this.symbol,
    this.startLabel,
    this.onStart,
    this.startFocusNode,
    this.finished = false,
    this.onSwipe,
  });

  /// „Trainingstag 3 · Übung 2 von 3“.
  final String kicker;

  /// „ca. 20 Min“.
  final String duration;
  final String title;
  final String meta;

  /// Label des antippbaren Textblocks für den Screenreader.
  final String semanticLabel;
  final int segments;
  final int segmentsDone;
  final VoidCallback onOpenDetail;
  final VoidCallback onMannyTap;
  final UnitSymbol? symbol;

  /// Startknopf; ohne [startLabel] kein Knopf (alles erledigt).
  final String? startLabel;
  final VoidCallback? onStart;
  final FocusNode? startFocusNode;

  /// Alles erledigt: Manny freudig.
  final bool finished;

  /// Wischen: −1 zur vorigen, 1 zur nächsten Übung.
  final ValueChanged<int>? onSwipe;

  static CuraIconData iconOf(UnitSymbol s) => switch (s) {
    UnitSymbol.star => CuraIcons.star,
    UnitSymbol.trophy => CuraIcons.trophy,
    UnitSymbol.flag => CuraIcons.flag,
  };

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final MediaQueryData mq = MediaQuery.of(context);
    final double scale = mq.textScaler.scale(CuraSize.textScaleUnit);
    final bool compact =
        mq.size.width < CuraTodayDim.cardCompactBelowWidth ||
        scale >= CuraTodayDim.buttonAlongFromScale;
    final double mannyW = compact
        ? CuraTodayDim.cardMannyCompactWidth
        : CuraTodayDim.cardMannyWidth;
    final double mannyH =
        mannyW * CuraSize.mannyBodyHeight / CuraSize.mannyBodyWidth;
    final Widget manny = Semantics(
      button: true,
      label: S.mannyOpensChat,
      onTap: onMannyTap,
      excludeSemantics: true,
      child: MannyIllustration(
        key: const ValueKey<String>('today-manny'),
        height: mannyH,
        pose: finished ? MannyPose.feiernd : MannyPose.neutral,
        onTap: onMannyTap,
        excludeSemantics: true,
      ),
    );
    final Widget? button = startLabel == null
        ? null
        : PrimaryButton(
            label: startLabel!,
            onPressed: onStart,
            focusNode: startFocusNode,
          );

    final Widget text = CuraPressable(
      onPressed: onOpenDetail,
      semanticLabel: semanticLabel,
      ringRadius: CuraRadius.card,
      builder: (BuildContext context, bool pressed) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (symbol != null) ...<Widget>[
                CuraIcon(iconOf(symbol!), color: c.onLead),
                const SizedBox(width: CuraSpace.s2),
              ],
              Expanded(
                child: Text(
                  kicker,
                  style: t.secondary.copyWith(color: c.onLead2),
                ),
              ),
              const SizedBox(width: CuraSpace.s2),
              Text(duration, style: t.secondary.copyWith(color: c.onLead2)),
            ],
          ),
          const SizedBox(height: CuraSpace.s2),
          MediaQuery(
            data: mq.copyWith(
              textScaler: textScalerFor(TypeScale.cardTitle, mq.textScaler),
            ),
            child: Text(title, style: t.cardTitle.copyWith(color: c.onLead)),
          ),
          const SizedBox(height: CuraSpace.s1),
          Text(meta, style: t.body.copyWith(color: c.onLead2)),
        ],
      ),
    );

    final Widget bottom;
    if (button == null) {
      bottom = Align(alignment: Alignment.centerRight, child: manny);
    } else if (compact) {
      bottom = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(alignment: Alignment.centerRight, child: manny),
          const SizedBox(height: CuraSpace.s2),
          button,
        ],
      );
    } else {
      final double inside = mannyH - CuraTodayDim.cardMannyOverlap;
      bottom = SizedBox(
        height: inside,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned(
              left: 0,
              bottom: 0,
              right: mannyW + CuraSpace.s4 + CuraSpace.s2,
              child: button,
            ),
            Positioned(
              right: 0,
              bottom: -CuraTodayDim.cardMannyOverlap,
              child: manny,
            ),
          ],
        ),
      );
    }

    final Widget card = DecoratedBox(
      decoration: BoxDecoration(
        color: c.lead,
        borderRadius: BorderRadius.circular(CuraRadius.exerciseCard),
      ),
      child: Padding(
        padding: const EdgeInsets.all(CuraTodayDim.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SegmentBar(
              count: segments,
              filled: segmentsDone,
              tone: SegmentBarTone.lead,
            ),
            const SizedBox(height: CuraSpace.s4),
            text,
            const SizedBox(height: CuraSpace.s6),
            bottom,
          ],
        ),
      ),
    );

    final double stack =
        CuraTodayDim.stackEdgeOffset * CuraTodayDim.stackEdgeCount;
    Widget edge(int i) => Positioned(
      top: -CuraTodayDim.stackEdgeOffset * i,
      left: CuraSpace.s2 * i,
      right: CuraSpace.s2 * i,
      height: CuraSpace.s8,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.raised,
            borderRadius: BorderRadius.circular(CuraRadius.exerciseCard),
            border: c.highContrast
                ? Border.all(color: c.control, width: CuraSize.hairline)
                : null,
          ),
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onTap: onOpenDetail,
      onHorizontalDragEnd: onSwipe == null
          ? null
          : (DragEndDetails d) {
              final double v = d.primaryVelocity ?? 0;
              if (v.abs() < CuraTodayDim.swipeMinVelocity) return;
              onSwipe!(v < 0 ? 1 : -1);
            },
      child: Padding(
        padding: EdgeInsets.only(top: stack),
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            for (int i = CuraTodayDim.stackEdgeCount; i >= 1; i--) edge(i),
            card,
          ],
        ),
      ),
    );
  }
}
