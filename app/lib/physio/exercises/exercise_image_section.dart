// Abschnitt „Bilder“ des Baukastens (Brief E-V3-12, 4.3 und 4.4): die Zeilen
// der Bilder mit Zustand als Wort, das Bild-Panel (Bildbeschreibung, Reihenfolge
// mit Knöpfen, Ersetzen, Entfernen) und „Bild hinzufügen“. Auswahl und
// Aufbereitung kommen über `ExerciseImageTools` (F2-9c1); ohne sie erscheinen
// „Bild hinzufügen“ und „Bild ersetzen“ nicht, alles andere funktioniert. Die
// Bilddateien lädt erst „Speichern“ hoch (der Controller, Schritt 3).
// Offen für F2-9c1: „Hochladen abbrechen“ (der Controller kann Uploads nicht
// abbrechen) und der atomare Tausch `replace_exercise_image`.
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/exercise_image.dart';
import '../../logic/ids.dart';
import '../../logic/physio_error_kind.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_snackbar.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/exercise_image_view.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/image_draft_row.dart';
import '../shell/physio_chrome.dart';
import '../state/exercise_edit_controller.dart';
import 'exercise_image_tools.dart';

class ExerciseImageSection extends StatefulWidget {
  const ExerciseImageSection({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.showIssues,
    required this.onAnnounce,
  });

  final ExerciseEditController controller;
  final FocusNode focusNode;
  final bool showIssues;
  final ValueChanged<String> onAnnounce;

  @override
  State<ExerciseImageSection> createState() => _ExerciseImageSectionState();
}

class _ExerciseImageSectionState extends State<ExerciseImageSection> {
  final FocusNode _addNode = FocusNode(debugLabel: 'Bild hinzufügen');
  final Map<String, FocusNode> _rowNodes = <String, FocusNode>{};
  final List<String> _messages = <String>[];

  ExerciseEditController get c => widget.controller;

  @override
  void dispose() {
    _addNode.dispose();
    for (final FocusNode n in _rowNodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  FocusNode _node(String id) =>
      _rowNodes.putIfAbsent(id, () => FocusNode(debugLabel: id));

  ImageProvider? _imageOf(ImageDraft d, ExerciseImageTools? tools) {
    final Uint8List? bytes = tools?.staging[d.id];
    return bytes == null ? null : MemoryImage(bytes);
  }

  ImageDraftState _stateOf(ImageDraft d) {
    final SaveStep? step = c.imageSteps[d.id];
    if (step == SaveStep.running) return ImageDraftState.running;
    if (step == SaveStep.failed) return ImageDraftState.failed;
    if (d.isStored) return ImageDraftState.stored;
    if (d.replacesId != null) return ImageDraftState.replacing;
    return ImageDraftState.pending;
  }

  String _stateLabel(ImageDraftState s) => switch (s) {
    ImageDraftState.stored => SP.exImageStored,
    ImageDraftState.pending => SP.exImagePending,
    ImageDraftState.running => SP.exImageRunning,
    ImageDraftState.failed => SP.exImageFailed,
    ImageDraftState.cancelled => SP.exImageCancelled,
    ImageDraftState.replacing => SP.exImageReplacing,
  };

  String? _cause(ImageDraft d) {
    final PhysioErrorKind? e = c.imageErrors[d.id];
    return switch (e) {
      PhysioErrorKind.offline => SP.exImageCauseOffline,
      PhysioErrorKind.fileTooLarge => SP.exImageCauseTooLarge,
      _ => null,
    };
  }

  Future<void> _add(ExerciseImageTools tools) async {
    final List<PickedImageFile> files = await tools.picker.pick(multiple: true);
    if (!mounted || files.isEmpty) {
      _addNode.requestFocus();
      return;
    }
    final List<PickedImage> picks = <PickedImage>[
      for (final PickedImageFile f in files)
        PickedImage(name: f.name, check: checkImageBytes(f.bytes)),
    ];
    final ImageSelection sel = selectImages(
      existing: c.form.images.length,
      picks: picks,
    );
    final List<String> notes = <String>[
      for (final ImageRejection r in sel.rejected) _rejectionText(r),
      if (sel.overLimit > 0)
        SP.exFileOverLimit(sel.overLimit, kExerciseMaxImages),
    ];
    String? firstNew;
    final List<String> ids = <String>[];
    for (final int i in sel.accepted) {
      final String id = newUuid();
      tools.staging[id] = files[i].bytes;
      ids.add(id);
    }
    if (ids.isNotEmpty) {
      c.update((f) {
        List<ImageDraft> next = f.images;
        for (final String id in ids) {
          next = addImage(next, id);
        }
        return f.withImages(next);
      });
      firstNew = ids.first;
      widget.onAnnounce(SP.exImagesAdded(ids.length));
    }
    setState(() {
      _messages
        ..clear()
        ..addAll(notes);
    });
    if (notes.isNotEmpty) widget.onAnnounce(notes.join('. '));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      (firstNew == null ? _addNode : _node(firstNew)).requestFocus();
    });
  }

  String _rejectionText(ImageRejection r) => switch (r.problem) {
    ImageProblem.tooLarge || ImageProblem.tooManyPixels => SP.exFileTooLarge(
      r.name,
      kImageMaxInputBytes ~/ kBytesPerMb,
    ),
    ImageProblem.unsupportedFormat ||
    ImageProblem.heic => SP.exFileFormat(r.name),
    ImageProblem.empty ||
    ImageProblem.unreadable => SP.exFileUnreadable(r.name),
  };

  Future<void> _openPanel(ImageDraft draft) {
    final ExerciseImageTools? tools = ExerciseImageTools.maybeOf(context);
    return showFormPanel<void>(
      context: context,
      title: SP.exImageTitle(c.form.images.indexOf(draft) + 1),
      trigger: _node(draft.id),
      bodyBuilder: (BuildContext panel) => _ImagePanel(
        controller: c,
        imageId: draft.id,
        tools: tools,
        onAnnounce: widget.onAnnounce,
        onRemoved: (ImageRemoval removal) {
          _undoRemoval(removal);
        },
      ),
    );
  }

  void _undoRemoval(ImageRemoval removal) {
    PhysioShellScope.maybeOf(context)?.snackbars.show(
      CuraSnackbarMessage(
        text: SP.exImageRemoved,
        actionLabel: SP.undo,
        onAction: () =>
            c.update((f) => f.withImages(restoreImage(f.images, removal))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final ExerciseImageTools? tools = ExerciseImageTools.maybeOf(context);
    final List<ImageDraft> images = c.form.images;
    final bool full = images.length >= kExerciseMaxImages;
    final bool problem =
        widget.showIssues && c.issues.any((i) => i.field == 'images');
    return Focus(
      focusNode: widget.focusNode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            SP.exImagesCount(images.length, kExerciseMaxImages),
            style: t.secondary.copyWith(color: colors.text2),
          ),
          Text(
            SP.exImagesRule(kImageMaxUploadBytes ~/ kBytesPerMb),
            style: t.secondary.copyWith(color: colors.text2),
          ),
          if (images.isNotEmpty)
            Text(
              SP.exImagesFirstHint,
              style: t.secondary.copyWith(color: colors.text2),
            ),
          if (problem) FieldHint(text: SP.exIssueImages(kExerciseMaxImages)),
          const SizedBox(height: CuraSpace.s3),
          for (int i = 0; i < images.length; i++)
            _row(images[i], i, images.length, tools),
          if (_messages.isNotEmpty) ...<Widget>[
            const SizedBox(height: CuraSpace.s2),
            for (final String m in _messages) FieldHint(text: m),
          ],
          const SizedBox(height: CuraSpace.s3),
          if (tools != null && !full && c.canEdit)
            SecondaryButton(
              label: SP.exImageAdd,
              icon: CuraIcons.plus,
              focusNode: _addNode,
              onPressed: () => _add(tools),
            ),
          if (full)
            Text(
              SP.exImageLimitHint(kExerciseMaxImages),
              style: t.secondary.copyWith(color: colors.text2),
            ),
        ],
      ),
    );
  }

  Widget _row(ImageDraft d, int index, int total, ExerciseImageTools? tools) {
    final ImageDraftState s = _stateOf(d);
    final String? cause = s == ImageDraftState.failed ? _cause(d) : null;
    final String stateLabel = cause == null
        ? _stateLabel(s)
        : '${_stateLabel(s)}${SP.valueSeparator}$cause';
    return ImageDraftRow(
      key: ValueKey<String>('image-${d.id}'),
      focusNode: _node(d.id),
      title: index == 0
          ? SP.exImageTitleMain(index + 1)
          : SP.exImageTitle(index + 1),
      state: s,
      stateLabel: stateLabel,
      semanticLabel: SP.exImageRowSemantics(index + 1, total, stateLabel),
      image: _imageOf(d, tools),
      onPressed: c.canEdit || s == ImageDraftState.failed
          ? () => _openPanel(d)
          : null,
      retryLabel: SP.retry,
      onRetry: c.isSaving ? null : () => c.save(),
    );
  }
}

/// Inhalt des Bild-Panels: Bild groß, Bildbeschreibung, Reihenfolge, Ersetzen,
/// Entfernen.
class _ImagePanel extends StatefulWidget {
  const _ImagePanel({
    required this.controller,
    required this.imageId,
    required this.tools,
    required this.onAnnounce,
    required this.onRemoved,
  });

  final ExerciseEditController controller;
  final String imageId;
  final ExerciseImageTools? tools;
  final ValueChanged<String> onAnnounce;
  final ValueChanged<ImageRemoval> onRemoved;

  @override
  State<_ImagePanel> createState() => _ImagePanelState();
}

class _ImagePanelState extends State<_ImagePanel> {
  late final TextEditingController _alt;
  final FocusNode _altNode = FocusNode(debugLabel: 'Bildbeschreibung');

  ExerciseEditController get c => widget.controller;

  ImageDraft? get _draft {
    for (final ImageDraft d in c.form.images) {
      if (d.id == widget.imageId) return d;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _alt = TextEditingController(text: _draft?.altText ?? '');
  }

  @override
  void dispose() {
    _alt.dispose();
    _altNode.dispose();
    super.dispose();
  }

  void _move(int delta) {
    final List<ImageDraft> before = c.form.images;
    final int from = indexOfImage(before, widget.imageId);
    if (!canMoveImage(before, widget.imageId, delta)) return;
    c.update((f) => f.withImages(moveImage(f.images, widget.imageId, delta)));
    widget.onAnnounce(SP.exImageMoved(from + 1, from + 1 + delta));
  }

  Future<void> _replace(ExerciseImageTools tools) async {
    final List<PickedImageFile> files = await tools.picker.pick(
      multiple: false,
    );
    if (!mounted || files.isEmpty) return;
    final PickedImageFile file = files.first;
    final ImageCheck check = checkImageBytes(file.bytes);
    if (check.problem != null) {
      widget.onAnnounce(SP.exFileFormat(file.name));
      return;
    }
    final String id = newUuid();
    tools.staging[id] = file.bytes;
    c.update((f) => f.withImages(replaceImage(f.images, widget.imageId, id)));
    if (mounted) Navigator.of(context).maybePop();
  }

  void _remove() {
    final ImageRemoval removal = removeImage(c.form.images, widget.imageId);
    c.update((f) => f.withImages(removeImage(f.images, widget.imageId).drafts));
    Navigator.of(context).maybePop();
    widget.onRemoved(removal);
  }

  @override
  Widget build(BuildContext context) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return ListenableBuilder(
      listenable: c,
      builder: (BuildContext context, _) {
        final ImageDraft? d = _draft;
        if (d == null) return const SizedBox.shrink();
        final int index = indexOfImage(c.form.images, d.id);
        final int total = c.form.images.length;
        final Uint8List? bytes = widget.tools?.staging[d.id];
        final bool edit = c.canEdit;
        final String alt = _alt.text;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (bytes != null) ...<Widget>[
              ExerciseImageView(
                image: MemoryImage(bytes),
                maxHeight: CuraPhysioDim.imagePanelMaxHeight,
                semanticLabel: SP.exImagePanelAlt(
                  index + 1,
                  total,
                  d.altText ?? SP.exImageNoAlt,
                ),
              ),
              const SizedBox(height: CuraSpace.s4),
            ],
            CuraTextField(
              label: SP.exImageAltLabel,
              controller: _alt,
              focusNode: _altNode,
              readOnly: !edit,
              startLines: CuraPhysioDim.altStartLines,
              growLines: CuraPhysioDim.altGrowLines,
              keyboardType: TextInputType.multiline,
              onChanged: (String v) {
                setState(() {});
                c.update(
                  (f) => f.withImages(setImageAltText(f.images, d.id, v)),
                );
              },
            ),
            const SizedBox(height: CuraSpace.s2),
            Text(
              SP.exImageAltHelp,
              style: t.secondary.copyWith(color: colors.text2),
            ),
            if (altTextShowsCounter(alt))
              altTextCharsLeft(alt) >= 0
                  ? Text(
                      SP.exCharsLeft(altTextCharsLeft(alt)),
                      style: t.secondary.copyWith(color: colors.text2),
                    )
                  : FieldHint(text: SP.exTooLong(-altTextCharsLeft(alt))),
            const SizedBox(height: CuraSpace.s4),
            if (edit && total > 1) ...<Widget>[
              SecondaryButton(
                label: SP.moveUp,
                icon: CuraIcons.arrowUp,
                semanticLabel: canMoveImage(c.form.images, d.id, -1)
                    ? null
                    : SP.exMoveUpAtStart,
                onPressed: canMoveImage(c.form.images, d.id, -1)
                    ? () => _move(-1)
                    : null,
              ),
              const SizedBox(height: CuraSpace.s2),
              SecondaryButton(
                label: SP.moveDown,
                icon: CuraIcons.arrowDown,
                onPressed: canMoveImage(c.form.images, d.id, 1)
                    ? () => _move(1)
                    : null,
              ),
              const SizedBox(height: CuraSpace.s2),
            ],
            if (edit && widget.tools != null) ...<Widget>[
              SecondaryButton(
                label: SP.exImageReplace,
                onPressed: () => _replace(widget.tools!),
              ),
              const SizedBox(height: CuraSpace.s2),
            ],
            if (edit)
              CuraTextButton(label: SP.exImageRemove, onPressed: _remove),
          ],
        );
      },
    );
  }
}
