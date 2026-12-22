// `OverviewTile` (Brief E-V3-11, 1, 2.4): Kachel der Patientenübersicht. Eine
// `CuraCard` (Radius 12) in einem `CuraPressable`: die **ganze Kachel ist ein
// Ziel**, genau ein Knopf mit zusammengesetztem Label, ohne weitere Knöpfe im
// Inhalt. Titel `secondary` 500, optional Kernwert (`physioValue`), Zeilen,
// Chevron 20 dp oben rechts. Hover und Fokus: Fläche `raised` bzw. Ring; Druck
// 0,98. Kein Symbol vor dem Titel, keine Farbe als Wertung.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_card.dart';
import 'cura_pressable.dart';

class OverviewTile extends StatefulWidget {
  const OverviewTile({
    super.key,
    required this.title,
    required this.semanticLabel,
    required this.onPressed,
    required this.children,
    this.core,
    this.coreSuffix,
    this.corePrefix,
    this.showChevron = true,
    this.padding = CuraOverviewDim.tilePadding,
    this.focusNode,
    this.fillBuilder,
    this.afterFill = const <Widget>[],
  });

  /// Titel der Kachel („Schmerz, letzte 30 Tage“).
  final String title;

  /// Zusammengesetztes Label für den Screenreader.
  final String semanticLabel;

  /// Öffnet das Detail (bei einer fehlerhaften Kachel: lädt sie neu).
  final VoidCallback? onPressed;

  /// Kernwert in Condensed („3“), danach [coreSuffix] („ von 10 heute“).
  final String? core;
  final String? coreSuffix;

  /// Wort vor dem Kernwert („Phase “ vor „2“).
  final String? corePrefix;

  /// Zeilen unter Titel und Kernwert.
  final List<Widget> children;

  /// Chevron oben rechts (fehlt bei der Fehler-Kachel).
  final bool showChevron;

  /// Innenabstand (16, von 1024 bis 1199 dp 12).
  final double padding;
  final FocusNode? focusNode;

  /// Fläche, die den Rest der Reihenhöhe füllt (Schmerzgrafik). `bounded` ist
  /// wahr, wenn die Kachel eine feste Höhe hat (Kachel in der Reihe, zweiter
  /// Durchgang); sonst misst die Reihe ihre Mindesthöhe.
  final Widget Function(BuildContext context, bool bounded)? fillBuilder;

  /// Zeilen unter [fillBuilder] (Datumsachse der Grafik).
  final List<Widget> afterFill;

  @override
  State<OverviewTile> createState() => _OverviewTileState();
}

class _OverviewTileState extends State<OverviewTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: CuraPressable(
        onPressed: widget.onPressed,
        semanticLabel: widget.semanticLabel,
        focusNode: widget.focusNode,
        ringRadius: CuraRadius.card,
        builder: (BuildContext context, bool pressed) => PressScale(
          pressed: pressed,
          // Der Fokusring legt die Kachel in einen `Stack` mit lockeren
          // Grenzen: Die Höhe der Reihe bleibt so auch im Fokus erhalten.
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) =>
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: box.hasBoundedHeight ? box.maxHeight : 0,
                  ),
                  child: CuraCard(
                    tone: pressed || _hover
                        ? CuraCardTone.raised
                        : CuraCardTone.card,
                    padding: EdgeInsets.all(widget.padding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: box.hasBoundedHeight
                          ? MainAxisSize.max
                          : MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                widget.title,
                                style: t.secondary.copyWith(
                                  color: c.text2,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (widget.showChevron) ...<Widget>[
                              const SizedBox(width: CuraSpace.s2),
                              CuraIcon(
                                CuraIcons.chevronRight,
                                color: c.text2,
                                size: CuraOverviewDim.chevron,
                              ),
                            ],
                          ],
                        ),
                        if (widget.core != null) ...<Widget>[
                          const SizedBox(height: CuraSpace.s1),
                          Text.rich(
                            TextSpan(
                              children: <InlineSpan>[
                                if (widget.corePrefix != null)
                                  TextSpan(
                                    text: widget.corePrefix,
                                    style: t.body.copyWith(color: c.text1),
                                  ),
                                TextSpan(
                                  text: widget.core,
                                  style: t.physioValue.copyWith(color: c.text1),
                                ),
                                if (widget.coreSuffix != null)
                                  TextSpan(
                                    text: widget.coreSuffix,
                                    style: t.body.copyWith(color: c.text1),
                                  ),
                              ],
                            ),
                          ),
                        ],
                        for (final Widget w in widget.children) ...<Widget>[
                          const SizedBox(height: CuraSpace.s1),
                          w,
                        ],
                        if (widget.fillBuilder != null) ...<Widget>[
                          const SizedBox(height: CuraSpace.s2),
                          if (box.hasBoundedHeight)
                            Expanded(child: widget.fillBuilder!(context, true))
                          else
                            widget.fillBuilder!(context, false),
                          for (final Widget w in widget.afterFill) ...<Widget>[
                            const SizedBox(height: CuraSpace.s1),
                            w,
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
          ),
        ),
      ),
    );
  }
}

/// Platzhalter beim ersten Laden: statische Fläche in `raised` am endgültigen
/// Platz mit Mindesthöhe (kein Springen des Rasters), ohne Semantik.
class OverviewTilePlaceholder extends StatelessWidget {
  const OverviewTilePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return ExcludeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: CuraOverviewDim.placeholderMinHeight,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.raised,
            borderRadius: BorderRadius.circular(CuraRadius.card),
          ),
          child: const SizedBox(width: double.infinity),
        ),
      ),
    );
  }
}
