// `ChoiceRow` (Ergänzung 6, 1.1, 7.1, 8.4): Zeile einer Radiogruppe im Sheet
// bzw. Seitenpanel: mindestens 56 dp, links Radio-Feld 24 dp (Rand `control`,
// gewählt Rand 3 dp `text1` mit Punkt), Name `bodyStrong`, darunter optional
// `secondary`, rechts optional ein Zusatz (Chip „Beispiel“, „Aktuell“), ab 130 %
// Schrift oder unter 360 dp Fensterbreite unter dem Text statt daneben. Die
// Auswahl steht nie nur in Farbe: Rand, Punkt und Zustand im Label. Ein Tipp
// wählt; Enter und Leertaste ebenso (`CuraPressable`).
//
// `ChoiceRow.multi` ist die **Mehrfachauswahl** (Filter „Ort“, Patientenauswahl,
// Ort-Kacheln im Baukasten): statt des Radiopunkts ein Haken-Feld 24 dp
// (gewählt `ink` mit Haken, sonst Rand `control`), die Semantik ist `checked`
// **ohne** „exklusive Gruppe“. Ohne `onSelected` ist die Zeile gesperrt und
// gedämpft; der Grund steht als Untertitel.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'choice_card.dart' show CheckField;
import 'cura_pressable.dart';

const String _separator = ', ';

class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onSelected,
    this.subtitle,
    this.trailing,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
    this.flush = false,
  }) : multi = false;

  /// Mehrfachauswahl: Haken-Feld statt Radiopunkt, `checked` ohne Gruppe.
  const ChoiceRow.multi({
    super.key,
    required this.title,
    required this.selected,
    required this.onSelected,
    this.subtitle,
    this.trailing,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
    this.flush = false,
  }) : multi = true;

  final bool multi;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onSelected;

  /// Zusatz rechts (Chip).
  final Widget? trailing;

  /// Screenreader-Label mit „n von m“; ohne Angabe Name und Untertitel.
  final String? semanticLabel;
  final FocusNode? focusNode;
  final bool autofocus;

  /// Ohne seitlichen Innenabstand: Feld und Text fluchten mit den
  /// Überschriften der Seite (Übungs-Baukasten).
  final bool flush;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final String spoken =
        semanticLabel ?? <String>[title, ?subtitle].join(_separator);
    final bool below =
        trailing != null &&
        (MediaQuery.sizeOf(context).width < CuraPhysioDim.choiceStackBelow ||
            MediaQuery.textScalerOf(context).scale(CuraSize.textScaleUnit) >=
                CuraPhysioDim.wideMaxTextScale);
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: multi ? null : true,
      checked: selected,
      enabled: onSelected != null,
      label: spoken,
      onTap: onSelected,
      excludeSemantics: true,
      child: CuraPressable(
        onPressed: onSelected,
        focusNode: focusNode,
        autofocus: autofocus,
        ringRadius: CuraRadius.control,
        builder: (BuildContext context, bool pressed) => DecoratedBox(
          decoration: BoxDecoration(
            color: pressed ? c.raised : null,
            borderRadius: BorderRadius.circular(CuraRadius.control),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CuraPhysioDim.choiceRowHeight,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: flush ? 0 : CuraSpace.s2,
                vertical: CuraSpace.s2,
              ),
              child: Row(
                children: <Widget>[
                  if (multi)
                    selected
                        ? const CheckField()
                        : SizedBox.square(
                            dimension: CuraDim.checkField,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  CuraRadius.tile,
                                ),
                                border: Border.all(
                                  color: onSelected == null
                                      ? c.text3
                                      : c.control,
                                  width: CuraDim.choiceBorder,
                                ),
                              ),
                            ),
                          )
                  else
                    SizedBox.square(
                      dimension: CuraPhysioDim.radioField,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected ? c.text1 : c.control,
                            width: selected
                                ? CuraDim.choiceBorderSelected
                                : CuraDim.choiceBorder,
                          ),
                        ),
                        child: selected
                            ? Center(
                                child: SizedBox.square(
                                  dimension: CuraPhysioDim.radioDot,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: c.text1,
                                    ),
                                  ),
                                ),
                              )
                            : null,
                      ),
                    ),
                  const SizedBox(width: CuraSpace.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: t.bodyStrong.copyWith(
                            color: onSelected == null ? c.text2 : c.text1,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: t.secondary.copyWith(color: c.text2),
                          ),
                        if (below) ...<Widget>[
                          const SizedBox(height: CuraSpace.s1),
                          trailing!,
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null && !below) ...<Widget>[
                    const SizedBox(width: CuraSpace.s2),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
