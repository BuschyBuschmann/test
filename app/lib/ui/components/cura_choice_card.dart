// `CuraChoiceCard` (Design-Brief v3 4, UI-V3-16): Wahlkarte für Ansichten und
// Manny-Look. Rand 2 dp `control`, gewählt 3 dp `text1` plus Haken-Feld 24 dp
// (`ink`) oben rechts plus die Zeile „Ausgewählt“; der Zustand hängt nie an
// der Farbe. Radio-Gruppe: „Anzeigetafel, ausgewählt, 1 von 2“.
//
// Übergang: Die Plan-Bezeichnung ist `ChoiceCard`; solange `choice_card.dart`
// (v2) besteht, trägt die neue Karte den Namen `CuraChoiceCard`
// (Konvention/Regel 6: genau eine Definition je Name). V3-8 benennt um.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_de.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_card.dart';
import 'cura_pressable.dart';

/// Haken-Feld (`ink`/`onInk`) der gewählten Karte und der Gesichter-Kachel.
class CheckField extends StatelessWidget {
  const CheckField({super.key, this.size = CuraDim.checkField});

  final double size;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.ink,
          borderRadius: BorderRadius.circular(CuraRadius.tile),
        ),
        child: Center(
          child: CuraIcon(
            CuraIcons.check,
            color: c.onInk,
            size: CuraDim.checkGlyph,
          ),
        ),
      ),
    );
  }
}

class CuraChoiceCard extends StatelessWidget {
  const CuraChoiceCard({
    super.key,
    required this.title,
    required this.selected,
    required this.onSelected,
    required this.index,
    required this.total,
    this.detail,
    this.preview,
  });

  final String title;

  /// Zweite Zeile (Beschreibung); die Zeile „Ausgewählt“ steht darunter.
  final String? detail;
  final bool selected;
  final VoidCallback onSelected;

  /// Position in der Gruppe (1-basiert) und Größe der Gruppe.
  final int index;
  final int total;

  /// Mini-Vorschau oder Manny-Bild oben auf der Karte.
  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final double inset = preview != null
        ? CuraSpace.s3 + CuraDim.choiceInset
        : CuraSpace.s3;
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: S.choiceCardLabel(
        detail == null ? title : S.labelWithValue(title, detail!),
        selected,
        index,
        total,
      ),
      onTap: onSelected,
      excludeSemantics: true,
      child: CuraPressable(
        onPressed: onSelected,
        ringRadius: CuraRadius.card,
        builder: (BuildContext context, bool pressed) => PressScale(
          pressed: pressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CuraSize.choiceCardMinHeight,
            ),
            child: Stack(
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(CuraRadius.card),
                    border: Border.all(
                      color: selected ? c.text1 : c.control,
                      width: selected
                          ? CuraDim.choiceBorderSelected
                          : CuraDim.choiceBorder,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(CuraSpace.s3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (preview != null) ...<Widget>[
                          preview!,
                          const SizedBox(height: CuraSpace.s3),
                        ],
                        Text(title, style: t.heading.copyWith(color: c.text1)),
                        if (detail != null)
                          Text(
                            detail!,
                            style: t.secondary.copyWith(color: c.text2),
                          ),
                        Visibility(
                          visible: selected,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: Text(
                            S.selected,
                            style: t.secondary.copyWith(color: c.text2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (selected)
                  Positioned(
                    top: inset,
                    right: inset,
                    child: const CheckField(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
