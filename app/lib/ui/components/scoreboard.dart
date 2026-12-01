// `Scoreboard` und `StatCell` (Design-Brief v3 4, 7.2): die Anzeigetafel.
// Fläche `board` (Moos im hellen Thema, `card` im dunklen), Titelzeile mit
// Chips, darunter drei Zellen mit Haarlinien. Die Untere Kante ist gerade
// (Manny steht darüber, Aufrufer). Ab 160 % Schrift stehen die Zellen
// untereinander (Brief 9). Die Tafel liest der Screenreader als **eine**
// Gruppe mit den Sätzen, die der Aufrufer in [semanticLabel] liefert.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../theme/tokens.dart';

/// Ab dieser Textskalierung stehen die Zellen untereinander.
const double kBoardStackFromScale = 1.6;

/// Unter dieser Breite (dp) gelten die Tafelzahlen 44 sp (Brief 9).
const double kBoardCompactBelowWidth = 340;

Color boardTitleColor(CuraColors c) => c.isDark ? c.text1 : c.onLead;
Color boardDividerColor(CuraColors c) =>
    c.isDark ? c.hair : c.onLead.withValues(alpha: CuraDim.boardDividerAlpha);

class StatCell extends StatelessWidget {
  const StatCell({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.caption,
    this.bar,
    this.semanticLabel,
    this.compact = false,
    this.onCard = false,
    this.content,
  });

  /// Eigener Inhalt statt Zahl und Einheit (V3-7: „geschafft“ mit Stern,
  /// „diese Woche“); Label, Zusatz und Leiste bleiben. [value] wird dann nicht
  /// gezeigt.
  final Widget? content;

  /// „Streak“, „Wochenziel“, „Return to Sport“.
  final String label;

  /// Die Zahl (`boardNumber`, Skalierung bis 130 %).
  final String value;

  /// „Tage“, „von 4“, „Wochen“.
  final String? unit;

  /// Zusatz unter der Zahl („eingefroren“).
  final String? caption;

  /// Segmentleiste unter der Zahl.
  final Widget? bar;

  /// Ein Satz für den Screenreader („Streak, 12 Tage“).
  final String? semanticLabel;

  /// Zahl 44 sp statt 56 sp (320 dp breite Geräte).
  final bool compact;

  /// Zelle auf einer `card`-Fläche (Profil, Brief 7.11): Label und Einheit
  /// `text2`, Zahl `leadText` statt der Tafelfarben.
  final bool onCard;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final TextStyle number = compact ? t.boardNumberCompact : t.boardNumber;
    final Color labelInk = onCard ? c.text2 : c.boardText2;
    final Color numberInk = onCard ? c.leadText : c.boardNum;
    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: t.meta.copyWith(color: labelInk)),
        this.content ??
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: textScalerFor(
                      TypeScale.boardNumber,
                      MediaQuery.textScalerOf(context),
                    ),
                  ),
                  child: Text(value, style: number.copyWith(color: numberInk)),
                ),
                if (unit != null) ...<Widget>[
                  const SizedBox(width: CuraSpace.s1),
                  Flexible(
                    child: Text(
                      unit!,
                      style: t.statUnit.copyWith(color: labelInk),
                    ),
                  ),
                ],
              ],
            ),
        if (caption != null)
          Text(caption!, style: t.meta.copyWith(color: labelInk)),
        if (bar != null) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          bar!,
        ],
      ],
    );
    if (semanticLabel == null) return content;
    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: content,
    );
  }
}

class Scoreboard extends StatelessWidget {
  const Scoreboard({
    super.key,
    required this.title,
    required this.cells,
    this.subtitle,
    this.chips,
    this.semanticLabel,
    this.extraBottom = 0,
  });

  /// Zusätzlicher Raum unter den Zellen in der Fläche der Tafel (Heute A:
  /// Manny steht über der Unterkante, Brief 6).
  final double extraBottom;

  final String title;
  final String? subtitle;

  /// Chips rechts neben dem Titel (Freeze).
  final Widget? chips;

  /// Die Zellen (drei auf Heute, `StatCell` mit `compact` je nach Breite).
  final List<Widget> cells;

  /// Alle Sätze der Tafel für den Screenreader (`S.boardLabel`).
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final bool stacked =
        MediaQuery.textScalerOf(context).scale(CuraSpace.s4) / CuraSpace.s4 >=
        kBoardStackFromScale;
    final Color divider = boardDividerColor(c);
    final Widget grid = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < cells.length; i++) ...<Widget>[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: CuraSpace.s3),
                    child: SizedBox(
                      height: CuraSize.hairline,
                      child: ColoredBox(color: divider),
                    ),
                  ),
                cells[i],
              ],
            ],
          )
        : IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < cells.length; i++) ...<Widget>[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CuraSpace.s3,
                      ),
                      child: SizedBox(
                        width: CuraSize.hairline,
                        child: ColoredBox(color: divider),
                      ),
                    ),
                  Expanded(child: cells[i]),
                ],
              ],
            ),
          );
    return ColoredBox(
      color: c.board,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          CuraSpace.pageMargin,
          MediaQuery.paddingOf(context).top + CuraDim.boardPaddingTop,
          CuraSpace.pageMargin,
          CuraSpace.s4 + extraBottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.start,
              spacing: CuraSpace.s3,
              runSpacing: CuraSpace.s2,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: t.titleXL.copyWith(color: boardTitleColor(c)),
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: t.secondary.copyWith(color: c.boardText2),
                      ),
                  ],
                ),
                ?chips,
              ],
            ),
            const SizedBox(height: CuraSpace.s4),
            SizedBox(
              height: CuraSize.hairline,
              child: ColoredBox(color: divider),
            ),
            const SizedBox(height: CuraSpace.s3),
            if (semanticLabel == null)
              grid
            else
              Semantics(
                container: true,
                label: semanticLabel,
                excludeSemantics: true,
                child: grid,
              ),
          ],
        ),
      ),
    );
  }
}
