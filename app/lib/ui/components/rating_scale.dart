// `RatingScale` und `StepScale` (Brief v3 4, Ergänzung 4, Abschnitt 6): Kacheln
// mit Rand 2 dp `control`, gewählt Rand 3 dp `text1` plus Haken-Feld. Die
// Bewertung zeigt fünf Linien-Gesichter mit Wort darunter; die Stufenwahl
// (leicht, passend, schwer, Schmerz bzw. die Gründe) zeigt nur Wörter. Unter
// 360 dp Breite oder ab 130 % Schrift stehen die Stufen als Zeilen. Kein Rot,
// kein Grün: die Stufe steht nur in Form und Wort. Screenreader: Radiogruppe
// mit dem Fragetext als Label, je Kachel „gut, 4 von 5, nicht ausgewählt“.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'choice_card.dart' show CheckField;
import 'cura_card.dart' show PressScale;
import 'cura_pressable.dart';
import 'word_fit.dart';

/// Die Stufen stehen als Zeilen (schmal oder große Schrift).
bool scaleAsRows(BuildContext context) =>
    MediaQuery.sizeOf(context).width < CuraCheckupDim.stackBelowWidth ||
    MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
        CuraCheckupDim.stackFromScale;

BoxDecoration _tileDecoration(CuraColors c, bool selected) => BoxDecoration(
  color: c.card,
  borderRadius: BorderRadius.circular(CuraRadius.card),
  border: Border.all(
    color: selected ? c.text1 : c.control,
    width: selected ? CuraDim.choiceBorderSelected : CuraDim.choiceBorder,
  ),
);

/// Anordnung einer Skala: Reihe, 2x2-Raster oder Zeilen.
enum _Layout { row, grid, rows }

Widget _group({
  required String label,
  required List<Widget> tiles,
  required _Layout layout,
}) {
  final bool rows = layout == _Layout.rows;
  return Semantics(
    container: true,
    explicitChildNodes: true,
    role: SemanticsRole.radioGroup,
    label: label,
    child: FocusTraversalGroup(
      child: layout == _Layout.grid
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int r = 0; r < tiles.length; r += 2) ...<Widget>[
                  if (r > 0) const SizedBox(height: CuraSpace.s2),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Expanded(child: tiles[r]),
                        const SizedBox(width: CuraSpace.s2),
                        if (r + 1 < tiles.length)
                          Expanded(child: tiles[r + 1])
                        else
                          const Spacer(),
                      ],
                    ),
                  ),
                ],
              ],
            )
          : rows
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < tiles.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: CuraSpace.s2),
                  tiles[i],
                ],
              ],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < tiles.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: CuraSpace.s2),
                    Expanded(child: tiles[i]),
                  ],
                ],
              ),
            ),
    ),
  );
}

/// Fünf Gesichter, Pflichtfrage „Wie lief’s?“.
class RatingScale extends StatelessWidget {
  const RatingScale({
    super.key,
    required this.value,
    required this.onChanged,
    required this.groupLabel,
  });

  /// 1 bis 5; `null` = noch keine Wahl.
  final int? value;
  final ValueChanged<int> onChanged;

  /// Fragetext als Gruppenlabel für den Screenreader.
  final String groupLabel;

  static const List<String> words = <String>[
    S.rating1,
    S.rating2,
    S.rating3,
    S.rating4,
    S.rating5,
  ];

  /// Die Kacheln brauchen Zeilen, wenn ein Wort in der Kachelbreite brechen
  /// müsste (nur Umbruch an Leerzeichen).
  static bool _tilesFit(BuildContext context, double width) {
    final TextStyle style = CuraTypography.of(context).meta;
    final double tile =
        (width - (words.length - 1) * CuraSpace.s2) / words.length;
    final double inner =
        tile - 2 * CuraDim.choiceBorderSelected - 2 * CuraSpace.s1;
    for (final String w in words) {
      if (!wordsFit(context, w, style, inner)) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) => _scale(
      context,
      scaleAsRows(context) || !_tilesFit(context, box.maxWidth),
    ),
  );

  Widget _scale(BuildContext context, bool rows) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final int? v = value;
    Widget tile(int i) {
      final bool selected = v == i + 1;
      final Color ink = c.highContrast || selected ? c.text1 : c.text2;
      final Widget face = CuraIcon(
        CuraIcons.faces[i],
        color: ink,
        size: CuraCheckupDim.faceSize,
        stroke: c.highContrast
            ? CuraCheckupDim.faceStrokeHc
            : CuraIconSize.stroke,
      );
      final Widget word = Text(
        words[i],
        textAlign: rows ? TextAlign.start : TextAlign.center,
        style: (rows ? t.bodyStrong : t.meta).copyWith(
          color: rows ? c.text1 : c.text2,
        ),
      );
      return Semantics(
        container: true,
        inMutuallyExclusiveGroup: true,
        checked: selected,
        label: S.ratingLabel(words[i], i + 1, selected),
        onTap: () => onChanged(i + 1),
        excludeSemantics: true,
        child: CuraPressable(
          onPressed: () => onChanged(i + 1),
          ringRadius: CuraRadius.card,
          builder: (BuildContext context, bool pressed) => PressScale(
            pressed: pressed,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: rows
                    ? CuraCheckupDim.rowMinHeight
                    : CuraCheckupDim.tileMinHeight,
                minWidth: rows ? 0 : CuraCheckupDim.tileMinWidth,
              ),
              child: DecoratedBox(
                decoration: _tileDecoration(c, selected),
                child: Padding(
                  // Kacheln: seitlich 4 dp, damit „schlecht“ ohne Wortbruch
                  // in die Fünftelbreite passt; Zeilen: 8 dp ringsum.
                  padding: rows
                      ? const EdgeInsets.all(CuraSpace.s2)
                      : const EdgeInsets.symmetric(
                          horizontal: CuraSpace.s1,
                          vertical: CuraSpace.s2,
                        ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      rows
                          ? Row(
                              children: <Widget>[
                                face,
                                const SizedBox(width: CuraSpace.s3),
                                Expanded(child: word),
                                if (selected)
                                  const SizedBox.square(
                                    dimension: CuraDim.checkFieldSmall,
                                  ),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                face,
                                const SizedBox(height: CuraSpace.s1),
                                word,
                              ],
                            ),
                      if (selected)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: const CheckField(
                            size: CuraDim.checkFieldSmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _group(
          label: groupLabel,
          layout: rows ? _Layout.rows : _Layout.row,
          tiles: <Widget>[for (int i = 0; i < words.length; i++) tile(i)],
        ),
        const SizedBox(height: CuraSpace.s2),
        Visibility(
          visible: v != null,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: ExcludeSemantics(
            child: Text(
              S.selectedValue(v == null ? words.first : words[v - 1]),
              style: t.secondary.copyWith(color: c.text2),
            ),
          ),
        ),
      ],
    );
  }
}

/// Wahl aus wenigen Wörtern (Vierfachwahl je Übung, Gründe): Kacheln 48 dp
/// hoch, in einer Reihe oder als Zeilen.
class StepScale extends StatelessWidget {
  const StepScale({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
    required this.groupLabel,
    this.alwaysRows = false,
  });

  final List<String> labels;

  /// Gewählter Index; `null` = keine Angabe.
  final int? selected;
  final ValueChanged<int> onSelected;
  final String groupLabel;

  /// Gründe stehen immer als Zeilen.
  final bool alwaysRows;

  /// Wort plus Haken müssen in die Zelle passen (gewählte Variante
  /// eingerechnet): zuerst eine Reihe (Viertel), dann ein 2x2-Raster (Hälfte),
  /// sonst Zeilen.
  bool _fits(BuildContext context, double cell) {
    final TextStyle style = CuraTypography.of(context).bodyStrong;
    final double inner =
        cell -
        2 * CuraDim.choiceBorderSelected -
        2 * CuraSpace.s2 -
        CuraDim.checkGlyph -
        CuraSpace.s1;
    for (final String l in labels) {
      if (!wordsFit(context, l, style, inner)) return false;
    }
    return true;
  }

  _Layout _layoutFor(BuildContext context, double width) {
    if (alwaysRows || scaleAsRows(context)) return _Layout.rows;
    final int n = labels.length;
    if (_fits(context, (width - (n - 1) * CuraSpace.s2) / n)) {
      return _Layout.row;
    }
    if (n >= 4 && _fits(context, (width - CuraSpace.s2) / 2)) {
      return _Layout.grid;
    }
    return _Layout.rows;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) =>
        _scale(context, _layoutFor(context, box.maxWidth)),
  );

  Widget _scale(BuildContext context, _Layout layout) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    Widget tile(int i) {
      final bool on = selected == i;
      return Semantics(
        container: true,
        inMutuallyExclusiveGroup: true,
        checked: on,
        label: S.stepLabel(labels[i], i + 1, labels.length, on),
        onTap: () => onSelected(i),
        excludeSemantics: true,
        child: CuraPressable(
          onPressed: () => onSelected(i),
          ringRadius: CuraRadius.card,
          builder: (BuildContext context, bool pressed) => PressScale(
            pressed: pressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CuraCheckupDim.stepHeight,
              ),
              child: DecoratedBox(
                decoration: _tileDecoration(c, on),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CuraSpace.s2,
                    vertical: CuraSpace.s2,
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (on) ...<Widget>[
                          CuraIcon(
                            CuraIcons.check,
                            color: c.text1,
                            size: CuraDim.checkGlyph,
                          ),
                          const SizedBox(width: CuraSpace.s1),
                        ],
                        Flexible(
                          child: Text(
                            labels[i],
                            textAlign: TextAlign.center,
                            style: t.bodyStrong.copyWith(color: c.text1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return _group(
      label: groupLabel,
      layout: layout,
      tiles: <Widget>[for (int i = 0; i < labels.length; i++) tile(i)],
    );
  }
}
