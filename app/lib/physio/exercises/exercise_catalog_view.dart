// Katalog-Übung (Brief E-V3-12, 3): nur lesen. Hinweiskarte „Katalog-Übung“,
// darunter Beschreibung, Vorgaben, Material, Ort und „Kopie anlegen“. Es gibt
// kein Formular, kein „Speichern“ und kein Löschen. Die Bilder der Übung zeigt
// F2-9c2 (Bytes laden), hier steht bis dahin kein Bildblock.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/exercise_form.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/notice_card.dart';
import 'exercise_text.dart';

class ExerciseCatalogView extends StatelessWidget {
  const ExerciseCatalogView({
    super.key,
    required this.form,
    required this.onCopy,
  });

  final ExerciseForm form;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final List<String> scope = exerciseScopeParts(
      sets: form.sets,
      reps: form.reps,
      durationSec: form.durationSec,
      weightKg: form.weightKg,
      pauseSec: form.pauseSec,
    );
    Widget block(String title, String text) => Padding(
      padding: const EdgeInsets.only(bottom: CuraSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(title, style: t.bodyStrong.copyWith(color: c.text1)),
          ),
          const SizedBox(height: CuraSpace.s1),
          Text(text, style: t.body.copyWith(color: c.text1)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        NoticeCard(
          kind: NoticeKind.info,
          title: SP.exCatalogTitle,
          message: SP.exCatalogBody,
          action: SecondaryButton(label: SP.exCopyAction, onPressed: onCopy),
        ),
        const SizedBox(height: CuraSpace.s4),
        if (form.description.trim().isNotEmpty)
          block(SP.exDescriptionHeading, form.description.trim()),
        if (form.shortInstruction.trim().isNotEmpty)
          block(SP.exShortLabel, form.shortInstruction.trim()),
        block(
          SP.exSectionValues,
          scope.isEmpty ? SP.exNoValues : scope.join(SP.valueSeparator),
        ),
        if (form.materials.isNotEmpty)
          block(SP.exSectionMaterial, form.materials.join(SP.listJoin)),
        if (form.locations.isNotEmpty)
          block(
            SP.exSectionPlace,
            form.locations.map(SP.locationLabel).join(SP.listJoin),
          ),
      ],
    );
  }
}
