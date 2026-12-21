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
    this.startMeta,
    this.startSemanticLabel,
    this.onStart,
    this.startFocusNode,
    this.finished = false,
    this.onSwipe,
    this.metaTag,
  });

  /// „Trainingstag 3 · Übung 2 von 3“.
  final String kicker;

  /// „ca. 20 Min“.
  final String duration;
  final String title;
  final String meta;

  /// Wort mit Symbol vor der Meta („gekürzt“, Ergänzung 5, 6.2); `null` =
  /// keines. Kein Chip auf der Moosfläche, nur Text.
  final String? metaTag;

  /// Label des antippbaren Textblocks für den Screenreader.
  final String semanticLabel;
  final int segments;
  final int segmentsDone;

  /// Öffnet das Detail; `null` (Backend-Modus bis zum Detail aus dem Plan):
  /// der Textblock ist ein reiner Text, kein Bedienelement.
  final VoidCallback? onOpenDetail;
  final VoidCallback onMannyTap;
  final UnitSymbol? symbol;

  /// Startknopf; ohne [startLabel] kein Knopf (alles erledigt).
  final String? startLabel;

  /// Meta rechts im Knopf („Übung 2 von 3“ bei „Training fortsetzen“).
  final String? startMeta;
  final String? startSemanticLabel;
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
    final bool stackMeta = scale >= CuraTodayDim.buttonAlongFromScale;
    Widget mannyOf(double width) => Semantics(
      button: true,
      label: S.mannyOpensChat,
      onTap: onMannyTap,
      excludeSemantics: true,
      child: MannyIllustration(
        key: const ValueKey<String>('today-manny'),
        height: width * CuraSize.mannyBodyHeight / CuraSize.mannyBodyWidth,
        pose: finished ? MannyPose.feiernd : MannyPose.neutral,
        onTap: onMannyTap,
        excludeSemantics: true,
      ),
    );
    final Widget? button = startLabel == null
        ? null
        : PrimaryButton(
            label: startLabel!,
            meta: startMeta,
            semanticLabel: startSemanticLabel,
            onPressed: onStart,
            focusNode: startFocusNode,
            start: true,
            inlineStart: true,
          );

    Widget textBuilder(BuildContext context, bool pressed) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (stackMeta) ...<Widget>[
          // Ab 130 % Schrift untereinander: zuerst Einheit und Übung, dann
          // die Dauer (m12).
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
            ],
          ),
          Text(
            S.noBreak(duration),
            style: t.secondary.copyWith(color: c.onLead2),
          ),
        ] else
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
              Text(
                S.noBreak(duration),
                style: t.secondary.copyWith(color: c.onLead2),
              ),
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
        if (metaTag == null)
          Text(meta, style: t.body.copyWith(color: c.onLead2))
        else
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: CuraSpace.s2,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CuraIcon(
                    CuraIcons.chevronDown,
                    color: c.onLead2,
                    size: CuraDim.metaTagIcon,
                  ),
                  const SizedBox(width: CuraSpace.s1),
                  // Flexible: bei 200 % auf 320 dp bricht der Text um, statt
                  // über den Rand der Karte zu laufen.
                  Flexible(
                    child: Text(
                      metaTag!,
                      style: t.body.copyWith(color: c.onLead2),
                    ),
                  ),
                ],
              ),
              Text(meta, style: t.body.copyWith(color: c.onLead2)),
            ],
          ),
      ],
    );
    final VoidCallback? openDetail = onOpenDetail;
    final Widget text = openDetail == null
        ? Semantics(
            container: true,
            label: semanticLabel,
            excludeSemantics: true,
            child: textBuilder(context, false),
          )
        : CuraPressable(
            onPressed: openDetail,
            semanticLabel: semanticLabel,
            ringRadius: CuraRadius.card,
            builder: textBuilder,
          );

    // Einzeilig neben Manny, solange die Breite bis zur Manny-Zone reicht
    // (Karte minus Manny minus 8 dp); sonst über die volle Kartenbreite unter
    // Manny. Das gilt auch unter 360 dp und ab 130 % Schrift (R-M4).
    final Widget bottom = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        if (button == null) {
          return Align(
            alignment: Alignment.centerRight,
            child: mannyOf(
              compact
                  ? CuraTodayDim.cardMannyCompactWidth
                  : CuraTodayDim.cardMannyWidth,
            ),
          );
        }
        // Die tippbare Fläche Mannys ist 8 dp breiter als die Figur (links und
        // rechts); bis dahin bleiben 8 dp Abstand.
        const double mannyZone =
            CuraTodayDim.cardMannyWidth +
            2 * CuraSize.mannyHitMargin +
            CuraSpace.s2;
        final double room = box.maxWidth - mannyZone;
        final TextPainter p = TextPainter(
          text: TextSpan(text: startLabel, style: t.button),
          textDirection: Directionality.of(context),
          textScaler: mq.textScaler,
        )..layout();
        double metaWidth = 0;
        if (startMeta != null) {
          final TextPainter m = TextPainter(
            text: TextSpan(text: startMeta, style: t.secondary),
            textDirection: Directionality.of(context),
            textScaler: mq.textScaler,
          )..layout();
          metaWidth = CuraDim.buttonGap + m.width;
          m.dispose();
        }
        final double need =
            2 * CuraSpace.s3 +
            CuraDim.inlineStartIcon +
            CuraSpace.s2 +
            p.width +
            metaWidth +
            1;
        p.dispose();
        if (compact || need > room) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Align(
                alignment: Alignment.centerRight,
                child: mannyOf(CuraTodayDim.cardMannyCompactWidth),
              ),
              const SizedBox(height: CuraSpace.s2),
              button,
            ],
          );
        }
        final double mannyW = CuraTodayDim.cardMannyWidth;
        final double inside =
            mannyW * CuraSize.mannyBodyHeight / CuraSize.mannyBodyWidth -
            CuraTodayDim.cardMannyOverlap;
        return SizedBox(
          height: inside,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(left: 0, bottom: 0, right: mannyZone, child: button),
              Positioned(
                right: 0,
                bottom: -CuraTodayDim.cardMannyOverlap,
                child: mannyOf(mannyW),
              ),
            ],
          ),
        );
      },
    );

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
