// Vorschau (Brief E-V3-12, 6): „So sieht der Patient die Übung.“ in drei
// Ansichten (Liste, Detail, Session), ohne Manny, ohne Aktionen. Gebaut aus den
// Bausteinen von `lib/ui/components/` (Kachel, Zeile, Chips); die
// Patienten-App-Karten selbst liegen außerhalb der Grenzen des Physio-Bereichs
// (Regel 24). Für den Screenreader ausgeblendet: Sie bildet nur ab, was die
// Felder ohnehin vorlesen. Bilder: Liste Bild 1 (Kachel), Detail alle Bilder
// untereinander, Session Bild 1 im `contain`-Rahmen; die Bytes liefert der
// Aufrufer über [imageOf] (gewählte Dateien, sonst gespeicherte Bilder).
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/exercise_duration.dart';
import '../../logic/exercise_form.dart';
import '../../logic/exercise_image.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_card.dart';
import '../../ui/components/exercise_image_tile.dart';
import '../../ui/components/exercise_image_view.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../ui/components/info_chip.dart';
import '../../ui/components/segmented.dart';
import 'exercise_text.dart';

enum PreviewMode { list, detail, session }

class ExercisePreview extends StatefulWidget {
  const ExercisePreview({
    super.key,
    required this.form,
    this.practice = true,
    this.imageOf,
    this.showTitle = true,
  });

  final ExerciseForm form;
  final bool practice;

  /// Bild des Entwurfs als Provider (Bytes aus Auswahl bzw. gespeichert);
  /// `null` = Rückfall.
  final ImageProvider? Function(ImageDraft draft)? imageOf;

  /// Überschrift „Vorschau“ zeigen (im Panel trägt der Kopf sie schon).
  final bool showTitle;

  @override
  State<ExercisePreview> createState() => _ExercisePreviewState();
}

class _ExercisePreviewState extends State<ExercisePreview> {
  PreviewMode _mode = PreviewMode.list;

  /// Chips Material und Ort (wie im Detail der Patienten-App).
  List<Widget> _chips(ExerciseForm f) => <Widget>[
    if (f.materials.isNotEmpty || f.locations.isNotEmpty) ...<Widget>[
      const SizedBox(height: CuraSpace.s3),
      Wrap(
        spacing: CuraSpace.s2,
        runSpacing: CuraSpace.s2,
        children: <Widget>[
          if (f.materials.isNotEmpty)
            InfoChip(
              icon: CuraIcons.dumbbell,
              label: f.materials.join(SP.listJoin),
            ),
          if (f.locations.isNotEmpty)
            InfoChip(
              icon: CuraIcons.pin,
              label: f.locations.map(SP.locationLabel).join(SP.listJoin),
            ),
        ],
      ),
    ],
  ];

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
    final bool hasScope =
        f.sets != null || f.reps != null || f.durationSec != null;
    final String meta = <String>[
      if (scope.isNotEmpty) scope.join(SP.valueSeparator),
      if (hasScope)
        SP.previewMinutes(
          estimateMinutes(
            sets: f.sets,
            reps: f.reps,
            durationSec: f.durationSec,
            pauseSec: f.pauseSec,
          ),
        ),
      if (f.materials.isNotEmpty) f.materials.join(SP.listJoin),
    ].join(SP.valueSeparator);
    final List<ImageDraft> drafts = f.images;
    ImageProvider? imageAt(int i) =>
        i < drafts.length ? widget.imageOf?.call(drafts[i]) : null;
    final Widget inner = switch (_mode) {
      PreviewMode.list => Row(
        children: <Widget>[
          ExerciseImageTile(image: imageAt(0)),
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
          for (int i = 0; i < drafts.length; i++) ...<Widget>[
            if (imageAt(i) != null)
              ExerciseImageView(
                image: imageAt(i)!,
                semanticLabel: SP.exImageTitle(i + 1),
              )
            else
              const SizedBox(
                height: CuraPhysioDim.imageLoadingHeight,
                child: ExerciseImageBox(),
              ),
            const SizedBox(height: CuraSpace.s3),
          ],
          Text(name, style: t.title.copyWith(color: c.text1)),
          const SizedBox(height: CuraSpace.s2),
          if (meta.isNotEmpty)
            Text(meta, style: t.secondary.copyWith(color: c.text2)),
          const SizedBox(height: CuraSpace.s3),
          Text(f.description.trim(), style: t.body.copyWith(color: c.text1)),
          if (f.shortInstruction.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: CuraSpace.s3),
            Text(
              f.shortInstruction.trim(),
              style: t.body.copyWith(color: c.text1),
            ),
          ],
          ..._chips(f),
        ],
      ),
      PreviewMode.session => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: CuraPhysioDim.previewSessionImageHeight,
            child: ExerciseImageBox(
              image: imageAt(0),
              fit: BoxFit.contain,
              radius: CuraRadius.card,
            ),
          ),
          const SizedBox(height: CuraSpace.s3),
          Text(name, style: t.title.copyWith(color: c.text1)),
          const SizedBox(height: CuraSpace.s2),
          Text(
            f.shortInstruction.trim(),
            style: t.body.copyWith(color: c.text1),
          ),
          ..._chips(f),
        ],
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.showTitle) ...<Widget>[
          Semantics(
            header: true,
            child: Text(
              SP.exPreviewTitle,
              style: t.title.copyWith(color: c.text1),
            ),
          ),
          const SizedBox(height: CuraSpace.s1),
        ],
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
