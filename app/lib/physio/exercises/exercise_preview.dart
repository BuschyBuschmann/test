// Vorschau (Brief E-V3-12, 6): „So sieht der Patient die Übung.“ in drei
// Ansichten (Liste, Detail, Session), ohne Manny, ohne Aktionen. Gebaut aus den
// Bausteinen von `lib/ui/components/` (Kachel, Zeile, Chips); die
// Patienten-App-Karten selbst liegen außerhalb der Grenzen des Physio-Bereichs
// (Regel 24). Für den Screenreader ausgeblendet: Sie bildet nur ab, was die
// Felder ohnehin vorlesen. Bilder zeigt sie, sobald F2-9c1 die Bytes
// bereitstellt; bis dahin der Rückfall.
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/exercise_form.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_card.dart';
import '../../ui/components/exercise_image_tile.dart';
import '../../ui/components/segmented.dart';
import 'exercise_text.dart';

enum PreviewMode { list, detail, session }

class ExercisePreview extends StatefulWidget {
  const ExercisePreview({super.key, required this.form, this.practice = true});

  final ExerciseForm form;
  final bool practice;

  @override
  State<ExercisePreview> createState() => _ExercisePreviewState();
}

class _ExercisePreviewState extends State<ExercisePreview> {
  PreviewMode _mode = PreviewMode.list;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final ExerciseForm f = widget.form;
    final String name = f.name.trim().isEmpty
        ? SP.exPreviewName
        : f.name.trim();
    final List<String> scope = exerciseScopeParts(
      sets: f.sets,
      reps: f.reps,
      durationSec: f.durationSec,
      weightKg: f.weightKg,
      pauseSec: f.pauseSec,
    );
    final String meta = <String>[
      if (scope.isNotEmpty) scope.join(SP.valueSeparator),
      if (f.materials.isNotEmpty) f.materials.join(SP.listJoin),
    ].join(SP.valueSeparator);
    final Widget inner = switch (_mode) {
      PreviewMode.list => Row(
        children: <Widget>[
          const ExerciseImageTile(),
          const SizedBox(width: CuraSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name, style: t.bodyStrong.copyWith(color: c.text1)),
                Text(
                  meta.isEmpty ? SP.exNoDefaults : meta,
                  style: t.secondary.copyWith(color: c.text2),
                ),
              ],
            ),
          ),
        ],
      ),
      PreviewMode.detail => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(name, style: t.title.copyWith(color: c.text1)),
          const SizedBox(height: CuraSpace.s2),
          if (meta.isNotEmpty)
            Text(meta, style: t.secondary.copyWith(color: c.text2)),
          const SizedBox(height: CuraSpace.s3),
          Text(f.description.trim(), style: t.body.copyWith(color: c.text1)),
        ],
      ),
      PreviewMode.session => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(name, style: t.title.copyWith(color: c.text1)),
          const SizedBox(height: CuraSpace.s2),
          Text(
            f.shortInstruction.trim(),
            style: t.body.copyWith(color: c.text1),
          ),
        ],
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            SP.exPreviewTitle,
            style: t.title.copyWith(color: c.text1),
          ),
        ),
        const SizedBox(height: CuraSpace.s1),
        Text(SP.exPreviewHint, style: t.secondary.copyWith(color: c.text2)),
        const SizedBox(height: CuraSpace.s3),
        Segmented<PreviewMode>(
          groupLabel: SP.exPreviewMode,
          value: _mode,
          onChanged: (PreviewMode m) => setState(() => _mode = m),
          options: const <SegmentedOption<PreviewMode>>[
            SegmentedOption<PreviewMode>(
              value: PreviewMode.list,
              label: SP.exPreviewList,
            ),
            SegmentedOption<PreviewMode>(
              value: PreviewMode.detail,
              label: SP.exPreviewDetail,
            ),
            SegmentedOption<PreviewMode>(
              value: PreviewMode.session,
              label: SP.exPreviewSession,
            ),
          ],
        ),
        const SizedBox(height: CuraSpace.s3),
        ExcludeSemantics(child: CuraCard(child: inner)),
      ],
    );
  }
}
