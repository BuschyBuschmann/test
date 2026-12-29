// Abschnitt „Bilder“ des Baukastens (Brief E-V3-12, 4.3 und 4.4): die Zeilen
// der Bilder mit Zustand als Wort, das Bild-Panel (Bildbeschreibung, Reihenfolge
// mit Knöpfen, Ersetzen, Entfernen) und „Bild hinzufügen“. Auswahl und
// Aufbereitung kommen über `ExerciseImageTools` (F2-9c1); ohne sie erscheinen
// „Bild hinzufügen“ und „Bild ersetzen“ nicht, alles andere funktioniert. Die
// Bilddateien lädt erst „Speichern“ hoch (der Controller, Schritt 3), mit
// „Hochladen abbrechen“ je Bild; „Bild ersetzen“ tauscht beim Speichern atomar
// (`replace_exercise_image`). Die Ansagen (Live-Region) kommen aus dem
// Controller-Zustand: „Bild n von m wird hochgeladen“, am Ende „Alle Bilder
// hochgeladen“ bzw. „n Bilder konnten nicht hochgeladen werden“.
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
import '../../ui/components/cura_icon_button.dart';
import '../../ui/components/cura_snackbar.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/exercise_image_view.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/image_draft_row.dart';
import '../shell/physio_chrome.dart';
import '../state/exercise_edit_controller.dart';
import 'exercise_image_tools.dart';

const int _pixelsPerMegapixel = 1000 * 1000;

/// Auf sehr schmalen oder niedrigen Fenstern (Querformat) bleibt „Fertig“ des
/// Bild-Panels nicht fest stehen, sondern läuft mit dem Inhalt (sonst nähme der
/// Fuß dem Inhalt den Platz). Die Breite zählt nur beim Bottom-Sheet, die Höhe
/// auch im Seitenpanel.
bool imagePanelFooterAlong(Size window, {required bool side}) =>
    (!side && window.width < CuraPhysioDim.imagePanelFooterAlongBelow) ||
    window.height < CuraPhysioDim.imagePanelFooterAlongBelowHeight;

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

  /// Zahl der Bilder, die beim Start des Hochladens bearbeitet werden, und
  /// die schon angesagten (Live-Region).
  int _runTotal = 0;
  final Set<String> _announced = <String>{};
  bool _wasSaving = false;

  @override
  void initState() {
    super.initState();
    c.addListener(_onController);
  }

  @override
  void didUpdateWidget(ExerciseImageSection old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onController);
      widget.controller.addListener(_onController);
    }
  }

  void _onController() {
    final Map<String, SaveStep> steps = c.imageSteps;
    final List<String> uploading = <String>[
      for (final ImageDraft d in c.form.images)
        if (!d.isStored) d.id,
    ];
    if (c.isSaving && !_wasSaving) {
      _runTotal = uploading.length;
      _announced.clear();
    }
    for (final String id in uploading) {
      if (steps[id] == SaveStep.running && _announced.add(id)) {
        widget.onAnnounce(SP.exImageProgress(_announced.length, _runTotal));
      }
    }
    if (!c.isSaving && _wasSaving && _announced.isNotEmpty) {
      final int failed = steps.values
          .where((SaveStep v) => v == SaveStep.failed)
          .length;
      widget.onAnnounce(
        failed == 0 ? SP.exImagesAllUploaded : SP.exImagesFailedCount(failed),
      );
    }
    _wasSaving = c.isSaving;
  }

  @override
  void dispose() {
    c.removeListener(_onController);
    _addNode.dispose();
    for (final FocusNode n in _rowNodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  FocusNode _node(String id) =>
      _rowNodes.putIfAbsent(id, () => FocusNode(debugLabel: id));

  ImageProvider? _imageOf(ImageDraft d, ExerciseImageTools? tools) {
    final Uint8List? bytes = tools?.staging[d.id] ?? c.storedImageBytes(d.id);
    return bytes == null ? null : MemoryImage(bytes);
  }

  ImageDraftState _stateOf(ImageDraft d) {
    final SaveStep? step = c.imageSteps[d.id];
    if (step == SaveStep.running) return ImageDraftState.running;
    if (c.imageCancelled(d.id)) return ImageDraftState.cancelled;
    if (step == SaveStep.failed) return ImageDraftState.failed;
    if (step == SaveStep.done) return ImageDraftState.stored;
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
      PhysioErrorKind.imageLimit => SP.exImageCauseLimit,
      _ => null,
    };
  }

  Future<void> _add(ExerciseImageTools tools) async {
    final List<PickedImageFile> files;
    try {
      files = await tools.picker!.pick(multiple: true);
    } on Object {
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..add(SP.exPickFailed);
      });
      widget.onAnnounce(SP.exPickFailed);
      return;
    }
    if (!mounted || files.isEmpty) {
      _addNode.requestFocus();
      return;
    }
    final List<PickedImage> picks = <PickedImage>[
      for (final PickedImageFile f in files)
        PickedImage(name: f.name, check: checkPickedFile(f)),
    ];
    final ImageSelection sel = selectImages(
      existing: c.form.images.length,
      picks: picks,
    );
    final List<String> notes = <String>[
      for (final ImageRejection r in sel.rejected)
        imageRejectionText(r.name, r.problem),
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

  /// Name der Übung für den Untertitel des Bild-Panels; `null` = noch keiner.
  String? _exerciseName() {
    final String name = c.form.name.trim();
    return name.isEmpty ? null : name;
  }

  Future<void> _openPanel(ImageDraft draft) {
    final ExerciseImageTools? tools = ExerciseImageTools.maybeOf(context);
    final bool along = imagePanelFooterAlong(
      MediaQuery.sizeOf(context),
      side: formPanelIsSide(context),
    );
    return showFormPanel<void>(
      context: context,
      title: SP.exImageTitle(c.form.images.indexOf(draft) + 1),
      subtitle: _exerciseName(),
      trigger: _node(draft.id),
      footerDivider: true,
      footerBuilder: along
          ? null
          : (BuildContext panel) => PrimaryButton(
              label: SP.exImageDone,
              onPressed: () => Navigator.of(panel).maybePop(),
            ),
      bodyBuilder: (BuildContext panel) => _ImagePanel(
        footerAlong: along,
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
      // Kein eigener Semantik-Knoten: Er verschmölze Zähler, Regel und Hinweis
      // zu einem Sammelknoten (UI-V3-69).
      includeSemantics: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            SP.exImagesCount(images.length, kExerciseMaxImages),
            style: t.secondary.copyWith(color: colors.text2),
          ),
          Text(
            SP.exImagesRule(kImageMaxInputBytes ~/ kBytesPerMb),
            style: t.secondary.copyWith(color: colors.text2),
          ),
          if (images.isNotEmpty)
            Text(
              SP.exImagesFirstHint,
              style: t.secondary.copyWith(color: colors.text2),
            ),
          if (problem) FieldHint(text: SP.exIssueImages(kExerciseMaxImages)),
          if (c.imagesChangedElsewhere)
            _DismissibleMessage(
              text: SP.exImagesChangedElsewhere,
              onClose: c.dismissImagesChanged,
            ),
          if (c.imageRestoreFailed) FieldHint(text: SP.exImageRestoreFailed),
          const SizedBox(height: CuraSpace.s3),
          for (int i = 0; i < images.length; i++)
            _row(images[i], i, images.length, tools),
          if (_messages.isNotEmpty) ...<Widget>[
            const SizedBox(height: CuraSpace.s2),
            for (int i = 0; i < _messages.length; i++) ...<Widget>[
              // Die Schließen-Ziele sind 48 dp hoch und brauchen 8 dp Abstand.
              if (i > 0) const SizedBox(height: CuraSpace.s2),
              _DismissibleMessage(
                text: _messages[i],
                onClose: () {
                  setState(() => _messages.remove(_messages[i]));
                  _addNode.requestFocus();
                },
              ),
            ],
          ],
          const SizedBox(height: CuraSpace.s3),
          // Bei erreichter Grenze bleibt der Knopf stehen, gesperrt und mit dem
          // Grund im gesprochenen Namen (UI-L8-16), statt zu verschwinden.
          if (tools?.picker != null && c.canEdit)
            SecondaryButton(
              label: SP.exImageAdd,
              semanticLabel: full
                  ? SP.exImageAddLimitSpoken(kExerciseMaxImages)
                  : null,
              icon: CuraIcons.plus,
              focusNode: _addNode,
              onPressed: full ? null : () => _add(tools!),
              onDisabledActivate: () =>
                  widget.onAnnounce(SP.exImageLimitHint(kExerciseMaxImages)),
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
    final String base =
        s == ImageDraftState.failed &&
            c.imageStepKind(d.id) == ImageStepKind.update
        ? SP.exImageChangeFailed
        : _stateLabel(s);
    final String stateLabel = cause == null
        ? base
        : '$base${SP.valueSeparator}$cause';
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
      onPressed: !c.readOnly ? () => _openPanel(d) : null,
      retryLabel: SP.retry,
      onRetry: c.isSaving ? null : () => c.save(),
      cancelLabel: SP.exImageCancel,
      onCancel: c.canCancelImage(d.id) ? () => c.cancelImageUpload(d.id) : null,
    );
  }
}

/// Prüfung einer gewählten Datei (Format an den Bytes, Größe, Pixel). Über der
/// Eingangsgrenze liest die Auswahl nicht ([PickedImageFile.oversize]).
ImageCheck checkPickedFile(PickedImageFile f) {
  if (f.unreadable) return const ImageCheck(problem: ImageProblem.unreadable);
  if (f.oversize) return const ImageCheck(problem: ImageProblem.tooLarge);
  return checkImageBytes(f.bytes);
}

/// Meldung zu einer abgelehnten Datei (Brief 4.3, Wortlaut aus den Texten).
String imageRejectionText(
  String name,
  ImageProblem problem,
) => switch (problem) {
  ImageProblem.tooLarge => SP.exFileTooLarge(
    name,
    kImageMaxInputBytes ~/ kBytesPerMb,
  ),
  ImageProblem.tooManyPixels => SP.exFilePixels(
    name,
    kImageMaxInputPixels ~/ _pixelsPerMegapixel,
  ),
  ImageProblem.unsupportedFormat || ImageProblem.heic => SP.exFileFormat(name),
  ImageProblem.empty || ImageProblem.unreadable => SP.exFileUnreadable(name),
};

/// Inhalt des Bild-Panels: Bild groß, Bildbeschreibung, Reihenfolge, Ersetzen,
/// Entfernen.
class _ImagePanel extends StatefulWidget {
  const _ImagePanel({
    this.footerAlong = false,
    required this.controller,
    required this.imageId,
    required this.tools,
    required this.onAnnounce,
    required this.onRemoved,
  });

  final bool footerAlong;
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

  String? _fileMessage;

  Future<void> _replace(ExerciseImageTools tools) async {
    final List<PickedImageFile> files;
    try {
      files = await tools.picker!.pick(multiple: false);
    } on Object {
      if (!mounted) return;
      setState(() => _fileMessage = SP.exPickFailed);
      widget.onAnnounce(SP.exPickFailed);
      return;
    }
    if (!mounted || files.isEmpty) return;
    final PickedImageFile file = files.first;
    final ImageCheck check = checkPickedFile(file);
    if (check.problem != null) {
      final String text = imageRejectionText(file.name, check.problem!);
      setState(() => _fileMessage = text);
      widget.onAnnounce(text);
      return;
    }
    final String id = newUuid();
    tools.staging[id] = file.bytes;
    final ImageDraft? old = _draft;
    c.update((f) => f.withImages(replaceImage(f.images, widget.imageId, id)));
    // Eine noch nicht gespeicherte Vorgängerdatei braucht niemand mehr.
    if (old != null && !old.isStored) tools.staging.remove(old.id);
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
        final Uint8List? bytes =
            widget.tools?.staging[d.id] ?? c.storedImageBytes(d.id);
        // Gesperrt (lesbar) während des Speicherns; Katalog: nur lesen.
        final bool visible = !c.readOnly;
        final bool edit = c.canEdit;
        final bool running = c.imageStep(d.id) == SaveStep.running;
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
            if (running) ...<Widget>[
              SecondaryButton(
                label: SP.exImageCancel,
                onPressed: c.canCancelImage(d.id)
                    ? () => c.cancelImageUpload(d.id)
                    : null,
              ),
              const SizedBox(height: CuraSpace.s2),
            ],
            if (visible && total > 1) ...<Widget>[
              SecondaryButton(
                label: SP.moveUp,
                icon: CuraIcons.arrowUp,
                semanticLabel: canMoveImage(c.form.images, d.id, -1)
                    ? null
                    : SP.exMoveUpAtStart,
                onPressed: edit && canMoveImage(c.form.images, d.id, -1)
                    ? () => _move(-1)
                    : null,
              ),
              const SizedBox(height: CuraSpace.s2),
              SecondaryButton(
                label: SP.moveDown,
                icon: CuraIcons.arrowDown,
                onPressed: edit && canMoveImage(c.form.images, d.id, 1)
                    ? () => _move(1)
                    : null,
              ),
              const SizedBox(height: CuraSpace.s2),
            ],
            if (visible && widget.tools?.picker != null) ...<Widget>[
              SecondaryButton(
                label: SP.exImageReplace,
                onPressed: edit ? () => _replace(widget.tools!) : null,
              ),
              if (_fileMessage != null)
                _DismissibleMessage(
                  text: _fileMessage!,
                  onClose: () => setState(() => _fileMessage = null),
                ),
              const SizedBox(height: CuraSpace.s2),
            ],
            if (visible)
              SecondaryButton(
                label: SP.exImageRemove,
                onPressed: edit ? _remove : null,
              ),
            if (widget.footerAlong) ...<Widget>[
              const SizedBox(height: CuraSpace.s4),
              Container(
                height: CuraSize.hairline,
                color: colors.highContrast ? colors.text1 : colors.cardBorder,
              ),
              const SizedBox(height: CuraSpace.s4),
              PrimaryButton(
                label: SP.exImageDone,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(height: CuraSpace.s4),
            ],
          ],
        );
      },
    );
  }
}

/// Dateimeldung mit eigenem Schließen-Ziel (48 dp, `close`).
class _DismissibleMessage extends StatelessWidget {
  const _DismissibleMessage({required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Expanded(child: FieldHint(text: text)),
      const SizedBox(width: CuraSpace.s2),
      CuraIconButton(
        icon: CuraIcons.close,
        tooltip: SP.exMessageClose,
        onPressed: onClose,
      ),
    ],
  );
}
