// Übung ansehen, anlegen, kopieren und ändern (Brief E-V3-12, 3 bis 5; Plan
// F2-9 „F2-9b3“). Eine Seite für alle Wege:
// - `ExercisePage.open`: Übung der Praxis ändern; eine Katalog-Übung zeigt die
//   Lese-Ansicht mit „Kopie anlegen“ (nie ein Formular),
// - `ExercisePage.create`: neue, leere Übung,
// - `ExercisePage.copy`: Kopie einer Vorlage (ohne Bilder).
// Das Formular (Baukasten) hat die Abschnitte Übung, Bilder, Vorgaben,
// Material, Ort und Zuweisen. „Speichern“ ist immer aktiv; fehlt etwas, zeigt
// die Prüfliste „Die Übung lässt sich noch nicht speichern“ mit Sprung zum
// Feld. Gespeichert wird in drei Schritten (Übung, Zuweisung, Bilder); was
// schon steht, bleibt stehen, „Nochmal versuchen“ wiederholt nur das Offene.
// Löschen gibt es in L8 nicht (Entscheidung). Auswahl und Upload der Bilder
// verdrahtet F2-9c1 über `ExerciseImageTools`.
import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../../l10n/strings_physio_de.dart';
import '../../logic/exercise_assignment.dart';
import '../../logic/exercise_form.dart';
import '../../logic/exercise_image.dart';
import '../../logic/exercise_list.dart';
import '../../logic/physio_error_kind.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/choice_row.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_snackbar.dart';
import '../../ui/components/cura_text_field.dart';
import '../../ui/components/field_hint.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/token_field.dart';
import '../../ui/components/validation_summary.dart';
import '../plan_editor/plan_number_field.dart';
import '../shell/physio_chrome.dart';
import '../shell/physio_routes.dart';
import '../shell/placeholder_pages.dart' show PhysioBackRow;
import '../state/exercise_edit_controller.dart';
import '../state/physio_scope.dart';
import '../state/physio_session.dart';
import 'exercise_assign_section.dart';
import 'exercise_catalog_view.dart';
import 'exercise_image_section.dart';
import 'exercise_preview.dart';

enum ExerciseMode { open, create, copy }

class ExercisePage extends StatefulWidget {
  const ExercisePage.open({super.key, required String this.exerciseId})
    : mode = ExerciseMode.open;

  const ExercisePage.create({super.key})
    : mode = ExerciseMode.create,
      exerciseId = null;

  const ExercisePage.copy({super.key, required String templateId})
    : mode = ExerciseMode.copy,
      exerciseId = templateId;

  final ExerciseMode mode;
  final String? exerciseId;

  @override
  State<ExercisePage> createState() => _ExercisePageState();
}

class _ExercisePageState extends State<ExercisePage> {
  ExerciseEditController? _c;
  PhysioUnsavedGuard? _guard;
  bool _filledOnce = false;
  ExerciseEditState _lastState = ExerciseEditState.initial;
  ExerciseSaveState _lastSave = ExerciseSaveState.idle;

  final TextEditingController _name = TextEditingController();
  final TextEditingController _desc = TextEditingController();
  final TextEditingController _short = TextEditingController();
  final TextEditingController _sets = TextEditingController();
  final TextEditingController _reps = TextEditingController();
  final TextEditingController _duration = TextEditingController();
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _pause = TextEditingController();
  final TextEditingController _material = TextEditingController();

  final FocusNode _nameNode = FocusNode(debugLabel: 'Name');
  final FocusNode _descNode = FocusNode(debugLabel: 'Beschreibung');
  final FocusNode _shortNode = FocusNode(debugLabel: 'Kurzanleitung');
  final FocusNode _setsNode = FocusNode(debugLabel: 'Sätze');
  final FocusNode _repsNode = FocusNode(debugLabel: 'Wiederholungen');
  final FocusNode _durationNode = FocusNode(debugLabel: 'Dauer');
  final FocusNode _weightNode = FocusNode(debugLabel: 'Gewicht');
  final FocusNode _pauseNode = FocusNode(debugLabel: 'Pause');
  final FocusNode _materialNode = FocusNode(debugLabel: 'Material');
  final FocusNode _imagesNode = FocusNode(debugLabel: 'Bilder');
  final FocusNode _assignNode = FocusNode(debugLabel: 'Zuweisen');
  final FocusNode _issueNode = FocusNode(debugLabel: 'Prüfliste');
  final FocusNode _errorNode = FocusNode(debugLabel: 'Fehlerkarte');
  final FocusNode _previewNode = FocusNode(debugLabel: 'Vorschau');

  String? _materialNote;
  bool _showIssues = false;

  ExerciseEditController get c => _c!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c == null) {
      final PhysioSession session = PhysioScope.of(context);
      final ExerciseEditController controller = ExerciseEditController(session);
      _c = controller;
      controller.addListener(_onChange);
      switch (widget.mode) {
        case ExerciseMode.create:
          controller.startNew();
          controller.loadTargets();
        case ExerciseMode.open:
          controller.open(widget.exerciseId!).then((_) => _afterOpen());
        case ExerciseMode.copy:
          controller.startCopy(widget.exerciseId!).then((_) => _afterOpen());
      }
      if (session.exercises.records.isEmpty && !session.exercises.isLoading) {
        session.exercises.load();
      }
      if (widget.mode == ExerciseMode.create) _fill();
    }
    final PhysioUnsavedGuard? g = PhysioShellScope.maybeOf(context)?.guard;
    if (!identical(g, _guard)) {
      _guard?.unregister(_dirty);
      _guard = g;
      _guard?.register(_dirty, message: SP.exDiscardBody, isBusy: _busy);
    }
  }

  bool _dirty() => _c?.hasUnsavedInput ?? false;
  bool _busy() => _c?.isSaving ?? false;

  void _afterOpen() {
    if (!mounted) return;
    if (c.state == ExerciseEditState.ready && !c.readOnly) {
      c.loadTargets();
    }
    _fill();
  }

  /// Schreibt den Stand des Formulars in die Textfelder (beim Öffnen, Kopieren
  /// und Neu-Laden).
  void _fill() {
    final ExerciseForm f = c.form;
    _name.text = f.name;
    _desc.text = f.description;
    _short.text = f.shortInstruction;
    _sets.text = f.sets?.toString() ?? '';
    _reps.text = f.reps?.toString() ?? '';
    _duration.text = f.durationSec?.toString() ?? '';
    _weight.text = f.weightKg == null ? '' : SP.weightText(f.weightKg!);
    _pause.text = f.pauseSec?.toString() ?? '';
    _filledOnce = true;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _guard?.unregister(_dirty);
    _c?.removeListener(_onChange);
    _c?.dispose();
    for (final TextEditingController t in <TextEditingController>[
      _name,
      _desc,
      _short,
      _sets,
      _reps,
      _duration,
      _weight,
      _pause,
      _material,
    ]) {
      t.dispose();
    }
    for (final FocusNode n in <FocusNode>[
      _nameNode,
      _descNode,
      _shortNode,
      _setsNode,
      _repsNode,
      _durationNode,
      _weightNode,
      _pauseNode,
      _materialNode,
      _imagesNode,
      _assignNode,
      _issueNode,
      _errorNode,
      _previewNode,
    ]) {
      n.dispose();
    }
    super.dispose();
  }

  // --- Zustandswechsel ------------------------------------------------------

  void _onChange() {
    final ExerciseSaveState now = c.saveState;
    final ExerciseEditState st = c.state;
    if (st != _lastState) {
      _lastState = st;
      if (st == ExerciseEditState.ready && !_filledOnce) _fill();
    }
    if (now == _lastSave) return;
    final ExerciseSaveState before = _lastSave;
    _lastSave = now;
    if (!mounted) return;
    switch (now) {
      case ExerciseSaveState.failed:
      case ExerciseSaveState.conflict:
        _focusAfterFrame(_errorNode);
      case ExerciseSaveState.saved:
        if (before == ExerciseSaveState.saving) _finish();
      case ExerciseSaveState.idle:
      case ExerciseSaveState.saving:
        break;
    }
  }

  void _focusAfterFrame(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && node.canRequestFocus) node.requestFocus();
    });
  }

  void _reveal(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      node.requestFocus();
      final BuildContext? ctx = node.context;
      if (ctx != null) Scrollable.ensureVisible(ctx);
    });
  }

  void _announce(String text) {
    SemanticsService.sendAnnouncement(
      View.of(context),
      text,
      Directionality.of(context),
    );
  }

  /// Alles gespeichert: zurück zur Liste, Hinweis, Liste nachführen.
  void _finish() {
    final PhysioSession session = PhysioScope.of(context);
    final ExerciseRecord? saved = c.savedRecord;
    if (saved != null) session.exercises.applySaved(saved);
    final int n = c.assignedCount;
    PhysioShellScope.maybeOf(context)?.snackbars.show(
      CuraSnackbarMessage(
        text: n > 0 ? SP.exSavedAssigned(n) : SP.exSavedToast,
      ),
    );
    final NavigatorState nav = Navigator.of(context);
    // Der Wächter darf die Rückkehr nicht mehr bremsen.
    _guard?.unregister(_dirty);
    nav.pop();
  }

  Future<void> _onPop(bool didPop) async {
    if (didPop || c.isSaving) return;
    final NavigatorState nav = Navigator.of(context);
    if (await askPhysioDiscard(context, message: SP.exDiscardBody) &&
        mounted &&
        !c.isSaving) {
      nav.pop();
    }
  }

  Future<void> _reload() async {
    if (!await askPhysioDiscard(
      context,
      title: SP.exReloadTitle,
      message: SP.exReloadBody,
      confirmLabel: SP.reload,
    )) {
      return;
    }
    await c.reloadFromServer();
    _fill();
  }

  void _copy() {
    final String? id = c.savedRecord?.id ?? widget.exerciseId;
    if (id == null) return;
    Navigator.of(context).pushReplacement<void, void>(
      physioRoute<void>(
        context,
        PhysioRoutes.newExercise,
        (BuildContext context) => ExercisePage.copy(templateId: id),
      ),
    );
  }

  void _save() {
    setState(() => _showIssues = true);
    c.save().then((bool ok) {
      if (!mounted || ok) return;
      if (c.issues.isNotEmpty || c.assignIssues.isNotEmpty) {
        _focusAfterFrame(_issueNode);
      }
    });
  }

  // --- Eingaben -------------------------------------------------------------

  void _num(String text, ExerciseForm Function(ExerciseForm f, int? v) set) =>
      c.update((ExerciseForm f) => set(f, parsePlanInt(text)));

  FocusNode? _nodeOf(String field) => switch (field) {
    'name' => _nameNode,
    'description' => _descNode,
    'shortInstruction' => _shortNode,
    'sets' => _setsNode,
    'reps' => _repsNode,
    'durationSec' => _durationNode,
    'weightKg' => _weightNode,
    'pauseSec' => _pauseNode,
    'images' || 'altText' => _imagesNode,
    _ => null,
  };

  String _fieldLabel(String field) => switch (field) {
    'name' => SP.exNameLabel,
    'description' => SP.exDescLabel,
    'shortInstruction' => SP.exShortLabel,
    'sets' => SP.setsLabel,
    'reps' => SP.repsLabel,
    'durationSec' => SP.durationLabel,
    'weightKg' => SP.weightLabel,
    'pauseSec' => SP.pauseLabel,
    'images' || 'altText' => SP.exSectionImages,
    _ => '',
  };

  int _maxOf(String field) => switch (field) {
    'name' => kExerciseNameMaxLength,
    'description' => kExerciseDescriptionMaxLength,
    'shortInstruction' => kExerciseShortInstructionMaxLength,
    'altText' => kImageAltMaxLength,
    _ => 0,
  };

  String _issueText(ExerciseIssue i) => switch (i.code) {
    ExerciseIssueCode.missing => SP.exIssueMissing,
    ExerciseIssueCode.tooLong => SP.exIssueTooLong(_maxOf(i.field)),
    ExerciseIssueCode.numberNotPositive => SP.exIssueNumber,
    ExerciseIssueCode.weightOutOfRange => SP.exIssueWeight,
    ExerciseIssueCode.imageLimit => SP.exIssueImages(kExerciseMaxImages),
  };

  String? _issueFor(String field) {
    if (!_showIssues) return null;
    for (final ExerciseIssue i in c.issues) {
      if (i.field == field && i.imageId == null) return _issueText(i);
    }
    return null;
  }

  /// Zähler und Grenze eines Textfeldes (ab 90 %, auch darüber).
  Widget? _counter(String text, int max) {
    if (!exerciseShowsCounter(text, max)) return null;
    final int left = exerciseCharsLeft(text, max);
    return left >= 0
        ? _Note(text: SP.exCharsLeft(left))
        : FieldHint(text: SP.exTooLong(-left));
  }

  // --- Bau ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (BuildContext context, _) => PopScope<Object?>(
        canPop: !c.hasUnsavedInput && !c.isSaving,
        onPopInvokedWithResult: (bool didPop, Object? _) => _onPop(didPop),
        child: PhysioPageFrame(
          docTitle: SP.docTitle(
            widget.mode == ExerciseMode.open
                ? (c.form.name.isEmpty ? SP.navExercises : c.form.name)
                : SP.exNew,
            SP.navExercises,
          ),
          builder: (BuildContext context, double width) =>
              _page(context, width),
        ),
      ),
    );
  }

  String get _title {
    if (c.readOnly) return c.form.name;
    if (widget.mode == ExerciseMode.open) return SP.exEditTitle;
    return SP.exNew;
  }

  Widget _page(BuildContext context, double width) {
    final bool wide = PhysioShellScope.wideOf(context);
    final bool keyboard = PhysioShellScope.keyboardOf(context);
    final bool large = physioLargeText(context);
    final bool ready = c.state == ExerciseEditState.ready;
    final bool editable = ready && !c.readOnly;
    final bool fixedSave = editable && !wide && !keyboard && !large;
    final bool column =
        MediaQuery.sizeOf(context).width >= CuraPhysioDim.tableFromWidth &&
        !large &&
        editable &&
        width >=
            CuraPhysioDim.exerciseFormMax +
                CuraPhysioDim.exerciseColumnGap +
                CuraPhysioDim.exercisePreviewWidthNarrow;
    final double previewWidth =
        MediaQuery.sizeOf(context).width >= CuraPhysioDim.planSideWideMin
        ? CuraPhysioDim.exercisePreviewWidth
        : CuraPhysioDim.exercisePreviewWidthNarrow;
    final Widget main = SingleChildScrollView(
      padding: EdgeInsets.only(
        top: CuraSpace.s4,
        bottom: fixedSave ? CuraSpace.s4 : CuraSpace.s6,
      ),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: CuraPhysioDim.exerciseFormMax,
          ),
          child: _content(context, editable: editable, inline: !fixedSave),
        ),
      ),
    );
    Widget body = main;
    if (column) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: main),
          const SizedBox(width: CuraPhysioDim.exerciseColumnGap),
          SizedBox(
            width: previewWidth,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(
                top: CuraSpace.s4,
                bottom: CuraSpace.s6,
              ),
              child: ExercisePreview(form: c.form, practice: true),
            ),
          ),
        ],
      );
    }
    if (!fixedSave) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(child: body),
        PhysioFixedFooter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: CuraSpace.s3),
            child: _saveButton(),
          ),
        ),
      ],
    );
  }

  Widget _saveButton() => PrimaryButton(
    label: SP.save,
    busy: c.isSaving,
    busyStatus: SP.exSaving,
    onPressed: c.isSaving ? null : _save,
  );

  Widget _content(
    BuildContext context, {
    required bool editable,
    required bool inline,
  }) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final List<Widget> out = <Widget>[
      PhysioBackRow(label: SP.navExercises),
      PhysioHeading(title: _title),
    ];
    switch (c.state) {
      case ExerciseEditState.initial:
      case ExerciseEditState.loading:
        out
          ..add(const SizedBox(height: CuraSpace.s4))
          ..add(const PhysioLoadingView(label: SP.exLoading, rows: 0));
        return _column(out);
      case ExerciseEditState.notFound:
        out
          ..add(const SizedBox(height: CuraSpace.s4))
          ..add(
            NoticeCard(
              kind: NoticeKind.info,
              title: SP.exNotFoundTitle,
              message: SP.exNotFoundBody,
              action: SecondaryButton(
                label: SP.toList,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          );
        return _column(out);
      case ExerciseEditState.error:
        final bool offline = c.loadError == PhysioErrorKind.offline;
        out
          ..add(const SizedBox(height: CuraSpace.s4))
          ..add(
            NoticeCard(
              kind: NoticeKind.error,
              icon: offline ? CuraIcons.wifiOff : null,
              title: offline ? SP.offlineTitle : SP.exLoadFailed,
              message: offline ? SP.listOfflineBody : '',
              action: SecondaryButton(
                label: SP.retry,
                onPressed: () {
                  if (widget.mode == ExerciseMode.copy) {
                    c.startCopy(widget.exerciseId!).then((_) => _afterOpen());
                  } else {
                    c.open(widget.exerciseId!).then((_) => _afterOpen());
                  }
                },
              ),
            ),
          );
        return _column(out);
      case ExerciseEditState.ready:
        break;
    }
    if (c.readOnly) {
      out
        ..add(const SizedBox(height: CuraSpace.s4))
        ..add(ExerciseCatalogView(form: c.form, onCopy: _copy));
      return _column(out);
    }
    final ExerciseForm f = c.form;
    out.add(const SizedBox(height: CuraSpace.s1));
    if (f.isCopy) {
      out.add(_Note(text: SP.exCopyHint(f.copiedFromName!)));
    } else if (f.isEdit) {
      out
        ..add(
          Text(
            SP.exOwnSubtitle,
            style: t.secondary.copyWith(color: colors.text2),
          ),
        )
        ..add(const SizedBox(height: CuraSpace.s1))
        ..add(_Note(text: SP.exChangesApply));
    }
    if (c.hasUnsavedInput) {
      out
        ..add(const SizedBox(height: CuraSpace.s1))
        ..add(
          Text(SP.exUnsaved, style: t.secondary.copyWith(color: colors.text2)),
        );
    }
    out.add(const SizedBox(height: CuraSpace.s4));
    final Widget? summary = _summary();
    if (summary != null) {
      out
        ..add(summary)
        ..add(const SizedBox(height: CuraSpace.s4));
    }
    final Widget? card = _saveCard();
    if (card != null) {
      out
        ..add(card)
        ..add(const SizedBox(height: CuraSpace.s4));
    }
    out
      ..add(_section(SP.exSectionExercise, _exerciseSection()))
      ..add(_section(SP.exSectionImages, _imagesSection()))
      ..add(_section(SP.exSectionValues, _valuesSection()))
      ..add(_section(SP.exSectionMaterial, _materialSection()))
      ..add(_section(SP.exSectionPlace, _placeSection()))
      ..add(_section(SP.exSectionAssign, _assignSection()));
    if (!(MediaQuery.sizeOf(context).width >= CuraPhysioDim.tableFromWidth &&
        !physioLargeText(context))) {
      out
        ..add(
          SecondaryButton(
            label: SP.exPreviewShow,
            focusNode: _previewNode,
            onPressed: _openPreview,
          ),
        )
        ..add(const SizedBox(height: CuraSpace.s4));
    }
    if (inline) out.add(_saveButton());
    return _column(out);
  }

  Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );

  Widget _section(String title, Widget body) {
    final CuraColors colors = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: CuraSpace.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(title, style: t.title.copyWith(color: colors.text1)),
          ),
          const SizedBox(height: CuraSpace.s3),
          body,
        ],
      ),
    );
  }

  Future<void> _openPreview() => showFormPanel<void>(
    context: context,
    title: SP.exPreviewTitle,
    trigger: _previewNode,
    bodyBuilder: (BuildContext context) => ListenableBuilder(
      listenable: c,
      builder: (BuildContext context, _) =>
          ExercisePreview(form: c.form, practice: true),
    ),
  );

  // --- Prüfliste und Karten -------------------------------------------------

  Widget? _summary() {
    if (!_showIssues) return null;
    final List<ValidationEntry> entries = <ValidationEntry>[
      for (final ExerciseIssue i in c.issues)
        ValidationEntry(
          label: SP.exIssueLine(_fieldLabel(i.field), _issueText(i)),
          onPressed: () {
            final FocusNode? n = _nodeOf(i.field);
            if (n != null) _reveal(n);
          },
        ),
      for (final AssignIssue i in c.assignIssues)
        ValidationEntry(
          label: assignIssueLine(i, c.targets),
          onPressed: () => _reveal(_assignNode),
        ),
    ];
    if (entries.isEmpty) return null;
    return ValidationSummary(
      focusNode: _issueNode,
      title: SP.exValidationTitle,
      entries: entries,
    );
  }

  Widget? _saveCard() {
    switch (c.saveState) {
      case ExerciseSaveState.conflict:
        return Focus(
          focusNode: _errorNode,
          child: NoticeCard(
            kind: NoticeKind.error,
            title: SP.exConflictTitle,
            message: SP.exConflictBody,
            action: SecondaryButton(label: SP.reload, onPressed: _reload),
          ),
        );
      case ExerciseSaveState.failed:
        return Focus(focusNode: _errorNode, child: _failedCard());
      case ExerciseSaveState.idle:
      case ExerciseSaveState.saving:
      case ExerciseSaveState.saved:
        return null;
    }
  }

  Widget _failedCard() {
    final Widget retry = SecondaryButton(
      label: SP.retry,
      onPressed: c.isSaving ? null : _save,
    );
    if (c.exerciseStep == SaveStep.failed) {
      final PhysioErrorKind? e = c.exerciseError;
      final bool offline = e == PhysioErrorKind.offline;
      return NoticeCard(
        kind: NoticeKind.error,
        icon: offline ? CuraIcons.wifiOff : null,
        title: offline ? SP.offlineTitle : SP.exSaveFailed,
        message: SP.changesKept,
        action: retry,
      );
    }
    if (c.assignStep == SaveStep.failed) {
      final List<String> lines = assignErrorLines(c);
      final bool whole = c.assignPatientErrors.isEmpty;
      return NoticeCard(
        kind: NoticeKind.error,
        title: SP.exAssignPartialTitle,
        message: whole
            ? SP.exAssignFailedFallback
            : '${SP.exAssignFailedTitle}. ${SP.exAssignFailedBody}\n'
                  '${lines.join('\n')}',
        action: retry,
      );
    }
    final int n = c.imageErrors.length;
    return NoticeCard(
      kind: NoticeKind.error,
      title: SP.exImagesMissingTitle(n == 0 ? 1 : n),
      message: SP.exImagesMissingBody,
      action: retry,
    );
  }

  // --- Abschnitte -----------------------------------------------------------

  Widget _exerciseSection() {
    final ExerciseForm f = c.form;
    final String? nameIssue = _issueFor('name');
    final String? descIssue = _issueFor('description');
    final String? shortIssue = _issueFor('shortInstruction');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CuraTextField(
          label: SP.exRequiredLabel(SP.exNameLabel),
          controller: _name,
          focusNode: _nameNode,
          textInputAction: TextInputAction.next,
          onChanged: (String v) =>
              c.update((ExerciseForm x) => x.copyWith(name: v)),
        ),
        ?(nameIssue == null
            ? _counter(f.name, kExerciseNameMaxLength)
            : FieldHint(text: nameIssue)),
        const SizedBox(height: CuraSpace.s4),
        CuraTextField(
          label: SP.exRequiredLabel(SP.exDescLabel),
          controller: _desc,
          focusNode: _descNode,
          startLines: CuraPhysioDim.descriptionStartLines,
          growLines: CuraPhysioDim.descriptionGrowLines,
          keyboardType: TextInputType.multiline,
          onChanged: (String v) =>
              c.update((ExerciseForm x) => x.copyWith(description: v)),
        ),
        const SizedBox(height: CuraSpace.s2),
        _Note(text: SP.exDescHelp),
        ?(descIssue == null
            ? _counter(f.description, kExerciseDescriptionMaxLength)
            : FieldHint(text: descIssue)),
        const SizedBox(height: CuraSpace.s4),
        CuraTextField(
          label: SP.exShortLabel,
          controller: _short,
          focusNode: _shortNode,
          startLines: CuraPhysioDim.shortStartLines,
          growLines: CuraPhysioDim.shortGrowLines,
          keyboardType: TextInputType.multiline,
          onChanged: (String v) =>
              c.update((ExerciseForm x) => x.copyWith(shortInstruction: v)),
        ),
        const SizedBox(height: CuraSpace.s2),
        _Note(text: SP.exShortHelp),
        ?(shortIssue == null
            ? _counter(f.shortInstruction, kExerciseShortInstructionMaxLength)
            : FieldHint(text: shortIssue)),
      ],
    );
  }

  Widget _imagesSection() => ExerciseImageSection(
    controller: c,
    focusNode: _imagesNode,
    showIssues: _showIssues,
    onAnnounce: _announce,
  );

  Widget _valuesSection() {
    Widget field(
      String label,
      TextEditingController ctl,
      FocusNode node,
      String key,
      ValueChanged<String> onChanged, {
      bool decimal = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: CuraSpace.s3),
      child: PlanNumberField(
        label: label,
        controller: ctl,
        focusNode: node,
        decimal: decimal,
        onChanged: onChanged,
        issueText: _issueFor(key),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Note(text: SP.exValuesHelp),
        const SizedBox(height: CuraSpace.s3),
        field(
          SP.setsLabel,
          _sets,
          _setsNode,
          'sets',
          (String v) =>
              _num(v, (ExerciseForm f, int? n) => f.copyWith(sets: n)),
        ),
        field(
          SP.repsLabel,
          _reps,
          _repsNode,
          'reps',
          (String v) =>
              _num(v, (ExerciseForm f, int? n) => f.copyWith(reps: n)),
        ),
        field(
          SP.durationLabel,
          _duration,
          _durationNode,
          'durationSec',
          (String v) =>
              _num(v, (ExerciseForm f, int? n) => f.copyWith(durationSec: n)),
        ),
        field(
          SP.weightLabel,
          _weight,
          _weightNode,
          'weightKg',
          (String v) => c.update(
            (ExerciseForm f) => f.copyWith(weightKg: parsePlanWeight(v)),
          ),
          decimal: true,
        ),
        field(
          SP.pauseLabel,
          _pause,
          _pauseNode,
          'pauseSec',
          (String v) =>
              _num(v, (ExerciseForm f, int? n) => f.copyWith(pauseSec: n)),
        ),
      ],
    );
  }

  void _addMaterial(String text) {
    final MaterialAddResult r = c.form.addMaterial(text);
    switch (r.outcome) {
      case MaterialAdd.added:
        c.update((ExerciseForm f) => f.addMaterial(text).form);
        _material.clear();
        setState(() => _materialNote = null);
        _announce(SP.exMaterialAdded(r.text!));
      case MaterialAdd.duplicate:
        setState(() => _materialNote = SP.exMaterialDuplicate(r.text!));
        _announce(SP.exMaterialDuplicate(r.text!));
      case MaterialAdd.empty:
        break;
    }
    _materialNode.requestFocus();
  }

  Widget _materialSection() {
    final ExerciseForm f = c.form;
    final PhysioSession session = PhysioScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TokenField(
          label: SP.exMaterialAdd,
          help: SP.exMaterialHelp,
          addLabel: SP.addAction,
          controller: _material,
          focusNode: _materialNode,
          items: f.materials,
          onAdd: _addMaterial,
          onRemove: (String m) {
            c.update((ExerciseForm x) => x.removeMaterial(m));
            _announce(SP.exMaterialRemoved(m));
            _materialNode.requestFocus();
          },
          removeSemantics: SP.exMaterialChipLabel,
          listLabel: SP.exMaterialListLabel,
          suggestionsTitle: SP.exMaterialSuggestions,
          suggestions: session.exercises
              .materialHints(exclude: f.materials)
              .take(CuraPhysioDim.materialSuggestionMax)
              .toList(),
          suggestionSemantics: SP.exMaterialSuggestionAdd,
        ),
        if (_materialNote != null) FieldHint(text: _materialNote!),
      ],
    );
  }

  Widget _placeSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      _Note(text: SP.exPlaceHelp),
      const SizedBox(height: CuraSpace.s3),
      Semantics(
        container: true,
        explicitChildNodes: true,
        label: SP.exPlaceGroup,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final String code in kExerciseLocations)
              Padding(
                padding: const EdgeInsets.only(bottom: CuraSpace.s2),
                child: PlaceTile(
                  label: SP.locationLabel(code),
                  selected: c.form.locations.contains(code),
                  onPressed: () =>
                      c.update((ExerciseForm f) => f.toggleLocation(code)),
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _assignSection() => ExerciseAssignSection(
    controller: c,
    focusNode: _assignNode,
    showIssues: _showIssues,
    onAnnounce: _announce,
  );
}

/// Hilfetext `secondary` in `text2`.
class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final CuraColors c = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: CuraSpace.s1),
      child: Text(text, style: t.secondary.copyWith(color: c.text2)),
    );
  }
}

/// Ort-Kachel: Wahlzeile mit Haken, Mehrfachauswahl.
class PlaceTile extends StatelessWidget {
  const PlaceTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ChoiceRow(
    title: label,
    selected: selected,
    semanticLabel: SP.exPlaceTileLabel(label, selected),
    onSelected: onPressed,
  );
}
