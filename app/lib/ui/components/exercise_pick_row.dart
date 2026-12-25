// `ExercisePickRow` (Ergänzung 6, 9.4): eine Übung in der Liste „Übung
// hinzufügen“ (Katalog und Praxis). Zeile mindestens 64 dp: Name `bodyStrong`,
// Zeile 2 `secondary` („Material · Ort“, soweit vorhanden), Beispiele mit dem
// Chip „Beispiel“. Am Handy ist die ganze Zeile das Ziel (ein Tipp fügt
// hinzu); links die Bildkachel 48 dp (Titelbild, sonst Rückfall); am Rechner steht rechts ein Knopf „Hinzufügen“ (`plus`, 48 dp) und
// die Zeile selbst ist keine Schaltfläche.
import 'package:flutter/widgets.dart';

import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import 'cura_buttons.dart';
import 'cura_pressable.dart';
import 'exercise_image_tile.dart';
import 'info_chip.dart';

class ExercisePickRow extends StatelessWidget {
  const ExercisePickRow({
    super.key,
    required this.name,
    required this.semanticLabel,
    this.detail,
    this.exampleLabel,
    this.onPressed,
    this.actionLabel,
    this.actionSemanticLabel,
    this.onAction,
    this.image,
  });

  final String name;

  /// „Material · Ort“; `null` = keine Angabe.
  final String? detail;

  /// Chip „Beispiel“; `null` = kein Beispiel.
  final String? exampleLabel;
  final String semanticLabel;

  /// Handy: Tipp auf die Zeile.
  final VoidCallback? onPressed;

  /// Rechner: Knopf „Hinzufügen“ (`onAction` null = deaktiviert).
  final String? actionLabel;
  final String? actionSemanticLabel;
  final VoidCallback? onAction;

  /// Titelbild der Übung; `null` = Rückfall (Kachel 48 dp, immer da, damit die
  /// Spalte nicht springt).
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final Widget text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(name, style: t.bodyStrong.copyWith(color: c.text1)),
        if (detail != null && detail!.isNotEmpty)
          Text(detail!, style: t.secondary.copyWith(color: c.text2)),
        if (exampleLabel != null)
          Padding(
            padding: const EdgeInsets.only(top: CuraSpace.s1),
            child: InfoChip(icon: CuraIcons.info, label: exampleLabel!),
          ),
      ],
    );
    final Widget row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CuraPhysioDim.patientRowMin),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CuraSpace.s2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            ExerciseImageTile(image: image),
            const SizedBox(width: CuraPhysioDim.exerciseTileGap),
            Expanded(child: text),
            if (actionLabel != null) ...<Widget>[
              const SizedBox(width: CuraSpace.s2),
              SecondaryButton(
                label: actionLabel!,
                semanticLabel: actionSemanticLabel,
                icon: CuraIcons.plus,
                expand: false,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
    if (onPressed == null) {
      return Semantics(
        container: true,
        label: actionLabel == null ? semanticLabel : null,
        excludeSemantics: actionLabel == null,
        child: row,
      );
    }
    return CuraPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      ringRadius: CuraRadius.control,
      builder: (BuildContext context, bool pressed) => DecoratedBox(
        decoration: BoxDecoration(
          color: pressed ? c.raised : null,
          borderRadius: BorderRadius.circular(CuraRadius.control),
        ),
        child: row,
      ),
    );
  }
}
