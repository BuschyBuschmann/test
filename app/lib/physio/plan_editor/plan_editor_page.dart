// Plan-Editor (Ergänzung 6, 9; Plan F2-7d1): der Plan eines Patienten als
// Phasen mit Positionen. Der Entwurf lebt im `PlanEditController` (Speicher,
// nie lokal). Die Seite zeigt Phasen und Positionen, nimmt Änderungen über
// Panels bzw. die rechte Spalte an und speichert mit „Speichern“. Ungespeicherte
// Änderungen fragt der Verlassen-Dialog ab und meldet der `PhysioUnsavedGuard`
// der Shell (Abmelden, Zielwechsel).
//
// Aufbau: ab 1024 dp Fensterbreite zwei Spalten (Plan links, Übungen bzw.
// Position rechts), darunter eine Spalte mit Sheet bzw. Seitenpanel.
import 'dart:async';

import 'package:flutter/semantics.dart'
    show CustomSemanticsAction, SemanticsService;
import 'package:flutter/widgets.dart';

import '../../backend/physio_backend.dart' show ExerciseOption;
import '../../l10n/strings_physio_de.dart';
import '../../logic/clock.dart' show LocalDay;
import '../../logic/ids.dart';
import '../../logic/physio_error_kind.dart';
import '../../logic/plan_draft.dart';
import '../../logic/plan_validation.dart';
import '../../theme/cura_colors.dart';
import '../../theme/cura_component_metrics.dart';
import '../../theme/cura_icons.dart';
import '../../theme/cura_metrics.dart';
import '../../theme/cura_typography.dart';
import '../../ui/components/cura_buttons.dart';
import '../../ui/components/cura_dialog.dart';
import '../../ui/components/cura_snackbar.dart';
import '../../ui/components/form_panel.dart';
import '../../ui/components/info_chip.dart';
import '../../ui/components/notice_card.dart';
import '../../ui/components/plan_item_row.dart';
import '../../ui/components/plan_move_handle.dart';
import '../../ui/components/plan_phase_section.dart';
import '../../ui/components/validation_summary.dart';
import '../../ui/routes/cura_dialog_route.dart';
import '../shell/physio_chrome.dart';
import '../shell/placeholder_pages.dart' show PhysioBackRow;
import '../state/physio_scope.dart';
import '../state/physio_session.dart';
import '../state/plan_edit_controller.dart';
import 'plan_catalog.dart';
import 'plan_editor_text.dart';
import 'plan_item_editor.dart';
import 'plan_phase_editor.dart';
import 'plan_pickers.dart';

class PlanEditorPage extends StatefulWidget {
  const PlanEditorPage({
    super.key,
    required this.patientId,
    required this.backLabel,
  });

  final String patientId;

  /// Name der Vorseite für die Rückzeile (Patientenname).
  final String backLabel;

  @override
  State<PlanEditorPage> createState() => _PlanEditorPageState();
}

class _PlanEditorPageState extends State<PlanEditorPage> {
  PlanEditController? _c;
  PhysioUnsavedGuard? _guard;
  bool _dirty() => _c?.isDirty ?? false;

  /// Gemerkte Freischaltungs-Wahl je Position (siehe `releaseModeOf`).
  final Map<String, ReleaseMode> _modes = <String, ReleaseMode>{};
  final Map<String, FocusNode> _gripNodes = <String, FocusNode>{};
  final Map<String, FocusNode> _rowNodes = <String, FocusNode>{};
  final Map<String, FocusNode> _phaseEditNodes = <String, FocusNode>{};
  final Map<String, FocusNode> _phaseAddNodes = <String, FocusNode>{};
  final FocusNode _issueNode = FocusNode(debugLabel: 'Prüfliste');
  final FocusNode _errorNode = FocusNode(debugLabel: 'Fehlerkarte');
  final FocusNode _addPhaseNode = FocusNode(debugLabel: 'Phase hinzufügen');
  final FocusNode _templateNode = FocusNode(debugLabel: 'Vorlage');
  final FocusNode _targetNode = FocusNode(debugLabel: 'Hinzufügen zu');
  final FocusNode _searchNode = FocusNode(debugLabel: 'Übung suchen');

  String? _grabbedId;
  int? _grabOrigin;
  String? _selectedItemId;
  PlanField? _selectedFocus;
  String? _targetPhaseId;
  PlanSaveState _lastSave = PlanSaveState.idle;

  SnackbarController? get _snack =>
      PhysioShellScope.maybeOf(context)?.snackbars;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c == null) {
      final PhysioSession session = PhysioScope.of(context);
      final PlanEditController controller = PlanEditController(
        session,
        widget.patientId,
      );
      _c = controller;
      controller.addListener(_onChange);
      controller.load();
    }
    final PhysioUnsavedGuard? g = PhysioShellScope.maybeOf(context)?.guard;
    if (!identical(g, _guard)) {
      _guard?.unregister(_dirty);
      _guard = g;
      _guard?.register(_dirty, isBusy: _saving);
    }
  }

  @override
  void dispose() {
    _guard?.unregister(_dirty);
    _c?.removeListener(_onChange);
    _c?.dispose();
    for (final FocusNode n in <FocusNode>[
      ..._gripNodes.values,
      ..._rowNodes.values,
      ..._phaseEditNodes.values,
      ..._phaseAddNodes.values,
      _issueNode,
      _errorNode,
      _addPhaseNode,
      _templateNode,
      _targetNode,
      _searchNode,
    ]) {
      n.dispose();
    }
    super.dispose();
  }

  bool _saving() => _c?.isSaving ?? false;

  /// Plan-Spalte breit genug für „Nach oben“ und „Nach unten“ in der Zeile.
  bool _rowMoves = false;

  PlanEditController get c => _c!;

  FocusNode _node(Map<String, FocusNode> map, String id) =>
      map.putIfAbsent(id, () => FocusNode(debugLabel: id));

  // --- Zustandswechsel --------------------------------------------------------

  void _onChange() {
    final PlanSaveState now = c.saveState;
    if (now == _lastSave) return;
    final PlanSaveState before = _lastSave;
    _lastSave = now;
    if (!mounted) return;
    switch (now) {
      case PlanSaveState.invalid:
        _focusAfterFrame(_issueNode);
      case PlanSaveState.failed:
      case PlanSaveState.conflict:
        _focusAfterFrame(_errorNode);
      case PlanSaveState.saved:
        if (before == PlanSaveState.saving) {
          _snack?.show(const CuraSnackbarMessage(text: SP.planSaved));
          PhysioScope.of(context).patients.load();
        }
      case PlanSaveState.idle:
      case PlanSaveState.saving:
      case PlanSaveState.closed:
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

  // --- Verlassen --------------------------------------------------------------

  Future<void> _onPop(bool didPop) async {
    // Während der Server speichert, gibt es nichts zu verwerfen.
    if (didPop || c.isSaving) return;
    final NavigatorState nav = Navigator.of(context);
    if (await askPhysioDiscard(context) && mounted && !c.isSaving) nav.pop();
  }

  // --- Namen und Texte --------------------------------------------------------

  String _nameOf(DraftItem i) =>
      c.exercise(i.exerciseId)?.name ?? SP.unknownExercise;

  int _phaseNumber(PlanDraft d, String? phaseId) =>
      d.phases.indexWhere((DraftPhase p) => p.id == phaseId) + 1;

  String _phaseTitle(DraftPhase p) =>
      p.title.trim().isEmpty ? SP.phaseUntitled : p.title;

  // --- Aktionen: Positionen ---------------------------------------------------

  void _moveBy(DraftItem item, int delta) {
    final PlanDraft? d = c.draft;
    if (d == null) return;
    final List<DraftItem> list = d.itemsOfPhase(item.phaseId);
    final int from = list.indexWhere((DraftItem i) => i.id == item.id);
    final int to = from + delta;
    if (from < 0 || to < 0 || to >= list.length) return;
    if (c.edit((PlanDraft x) => x.moveItem(item.id, to))) {
      _announce(
        SP.moveAnnounce(
          _nameOf(item),
          to + 1,
          list.length,
          _phaseNumber(d, item.phaseId),
        ),
      );
    }
  }

  void _onReorder(DraftPhase phase, int oldIndex, int newIndex) {
    final PlanDraft? d = c.draft;
    if (d == null) return;
    final List<DraftItem> list = d.itemsOfPhase(phase.id);
    if (oldIndex < 0 || oldIndex >= list.length) return;
    final int to = newIndex > oldIndex ? newIndex - 1 : newIndex;
    if (to == oldIndex) return;
    final DraftItem item = list[oldIndex];
    if (c.edit((PlanDraft x) => x.moveItem(item.id, to))) {
      _announce(
        SP.moveAnnounce(
          _nameOf(item),
          to + 1,
          list.length,
          _phaseNumber(d, phase.id),
        ),
      );
    }
  }

  void _toggleGrab(DraftItem item) {
    final PlanDraft? d = c.draft;
    if (d == null || !c.canEdit) return;
    setState(() {
      if (_grabbedId == item.id) {
        _grabbedId = null;
        _grabOrigin = null;
      } else {
        _grabbedId = item.id;
        _grabOrigin = d
            .itemsOfPhase(item.phaseId)
            .indexWhere((DraftItem i) => i.id == item.id);
      }
    });
  }

  void _cancelGrab(DraftItem item) {
    final int? origin = _grabOrigin;
    setState(() {
      _grabbedId = null;
      _grabOrigin = null;
    });
    if (origin != null) c.edit((PlanDraft x) => x.moveItem(item.id, origin));
    _announce(SP.moveCancelled);
  }

  void _blurGrab(DraftItem item) {
    if (_grabbedId != item.id) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _grabbedId == item.id) {
        setState(() {
          _grabbedId = null;
          _grabOrigin = null;
        });
      }
    });
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final bool? ok = await Navigator.of(context).push<bool>(
      CuraDialogRoute<bool>(
        context: context,
        builder: (BuildContext context) => CuraDialog(
          title: title,
          message: message,
          actions: <Widget>[
            PrimaryButton(
              label: confirmLabel,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            CuraTextButton(
              label: SP.cancel,
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

  Future<bool> _removeItem(String id) async {
    final PlanDraft? d = c.draft;
    final DraftItem? item = d?.itemById(id);
    if (d == null || item == null) return false;
    final List<String> variants = <String>[
      for (final DraftItem i in d.items)
        if (i.easierVariantOf == id) _nameOf(i),
    ];
    final String body = variants.isEmpty
        ? SP.removeExerciseBody
        : '${SP.removeExerciseBody} ${SP.removeVariantNote(variants)}';
    if (!await _confirm(
      title: SP.removeExerciseTitle,
      message: body,
      confirmLabel: SP.removeExercise,
    )) {
      return false;
    }
    final int phaseIndex = d.phases.indexWhere(
      (DraftPhase p) => p.id == item.phaseId,
    );
    final bool ok = c.edit((PlanDraft x) => x.removeItem(id));
    if (!ok) return false;
    _modes.remove(id);
    if (_selectedItemId == id) setState(() => _selectedItemId = null);
    _snack?.show(CuraSnackbarMessage(text: SP.exerciseRemoved(_nameOf(item))));
    if (phaseIndex >= 0) {
      _focusAfterFrame(_node(_phaseAddNodes, item.phaseId));
    }
    return true;
  }

  Future<bool> _deletePhase(String id) async {
    final PlanDraft? d = c.draft;
    final DraftPhase? p = d?.phaseById(id);
    if (d == null || p == null) return false;
    if (!await _confirm(
      title: SP.deletePhaseTitle,
      message: SP.deletePhaseBody(d.itemsOfPhase(id).length),
      confirmLabel: SP.deletePhase,
    )) {
      return false;
    }
    // Positionen mit „Mit Phase“ auf diese Phase merken (Datum oder Phase).
    for (final DraftItem i in d.items) {
      if (i.releaseWithPhaseId == id) _modes[i.id] = ReleaseMode.phase;
    }
    final bool ok = c.edit((PlanDraft x) => x.deletePhase(id));
    if (ok) _focusAfterFrame(_addPhaseNode);
    return ok;
  }

  // --- Panels -----------------------------------------------------------------

  bool _twoColumns(BuildContext context) =>
      PhysioShellScope.wideOf(context) &&
      MediaQuery.sizeOf(context).width >= CuraPhysioDim.planTwoColumnMin &&
      !physioLargeText(context);

  Future<void> _openItem(String id, {PlanField? focus}) async {
    final DraftItem? item = c.draft?.itemById(id);
    if (item == null) return;
    if (_twoColumns(context)) {
      setState(() {
        _selectedItemId = id;
        _selectedFocus = focus;
      });
      return;
    }
    final PhysioSession session = PhysioScope.of(context);
    await showFormPanel<void>(
      context: context,
      title: SP.itemPanelTitle,
      subtitle: _nameOf(item),
      trigger: _node(_rowNodes, id),
      bodyBuilder: (BuildContext panel) => PlanItemEditor(
        controller: c,
        itemId: id,
        modes: _modes,
        today: LocalDay.from(session.clock()),
        initialFocus: focus,
        onMoveBy: (int delta) {
          final DraftItem? i = c.draft?.itemById(id);
          if (i != null) _moveBy(i, delta);
        },
        onRemove: () => _removeItem(id),
        onClose: () {
          if (panel.mounted) Navigator.of(panel).pop();
        },
      ),
      footerBuilder: (BuildContext panel) => PrimaryButton(
        label: SP.done,
        onPressed: () => Navigator.of(panel).pop(),
      ),
    );
  }

  Future<void> _openPhase(
    String id, {
    bool isNew = false,
    PhaseField? focus,
  }) async {
    final DraftPhase? p = c.draft?.phaseById(id);
    if (p == null) return;
    await showFormPanel<void>(
      context: context,
      title: SP.editPhase,
      trigger: _node(_phaseEditNodes, id),
      bodyBuilder: (BuildContext panel) => PlanPhaseEditor(
        controller: c,
        phaseId: id,
        autofocusTitle: isNew,
        initialFocus: focus,
        onDelete: () => _deletePhase(id),
        onClose: () {
          if (panel.mounted) Navigator.of(panel).pop();
        },
      ),
      footerBuilder: (BuildContext panel) => PrimaryButton(
        label: SP.done,
        onPressed: () => Navigator.of(panel).pop(),
      ),
    );
  }

  Future<void> _addPhase() async {
    final String id = newUuid();
    if (!c.edit(
      (PlanDraft d) => d.addPhase(title: '', plannedWeeks: 4, id: id),
    )) {
      return;
    }
    _announce(SP.phaseAddedSemantics);
    await _openPhase(id, isNew: true);
  }

  Future<void> _openCatalog(String phaseId) async {
    if (_twoColumns(context)) {
      setState(() {
        _targetPhaseId = phaseId;
        _selectedItemId = null;
      });
      _reveal(_searchNode);
      return;
    }
    await showFormPanel<void>(
      context: context,
      title: SP.addExercise,
      trigger: _node(_phaseAddNodes, phaseId),
      bodyBuilder: (BuildContext panel) => PlanCatalog(
        controller: c,
        searchFocusNode: _searchNode,
        onPick: (ExerciseOption e) {
          Navigator.of(panel).pop();
          _add(phaseId, e);
        },
      ),
    );
  }

  void _add(String phaseId, ExerciseOption e) {
    final String? id = c.addExercise(phaseId, e, id: newUuid());
    if (id == null) return;
    final PlanDraft? d = c.draft;
    final int position = d?.itemsOfPhase(phaseId).length ?? 1;
    _announce(
      SP.exerciseAddedAnnounce(e.name, _phaseNumber(d!, phaseId), position),
    );
    _snack?.show(
      CuraSnackbarMessage(
        text: SP.exerciseAdded(e.name),
        actionLabel: SP.undo,
        onAction: () {
          c.edit((PlanDraft x) => x.removeItem(id));
          _modes.remove(id);
        },
      ),
    );
    _reveal(_node(_rowNodes, id));
  }

  Future<void> _applyTemplate() async {
    final bool? applied = await showTemplatePanel(
      context: context,
      controller: c,
      trigger: _templateNode,
    );
    if (applied == true && mounted) {
      final PlanDraft? d = c.draft;
      if (d != null && d.phases.isNotEmpty) {
        _focusAfterFrame(_node(_phaseEditNodes, d.phases.first.id));
      }
    }
  }

  Future<void> _reload() async {
    if (c.isDirty &&
        !await askPhysioDiscard(
          context,
          title: SP.reloadTitle,
          message: SP.reloadDiscardBody,
          confirmLabel: SP.reload,
        )) {
      return;
    }
    _modes.clear();
    setState(() => _selectedItemId = null);
    await c.reload();
  }

  void _jump(PlanIssue issue) {
    final PlanDraft? d = c.draft;
    if (d == null) return;
    if (issue.scope == PlanIssueScope.phase && issue.id != null) {
      _openPhase(
        issue.id!,
        focus: issue.field == 'plannedWeeks'
            ? PhaseField.weeks
            : PhaseField.title,
      );
      return;
    }
    if (issue.scope == PlanIssueScope.item && issue.id != null) {
      _openItem(issue.id!, focus: _fieldOf(issue.field));
      return;
    }
    if (d.phases.isNotEmpty) _openPhase(d.phases.first.id);
  }

  PlanField? _fieldOf(String? f) => switch (f) {
    'sets' => PlanField.sets,
    'reps' => PlanField.reps,
    'durationSec' => PlanField.duration,
    'weightKg' => PlanField.weight,
    'pauseSec' => PlanField.pause,
    'release' || 'releaseOn' || 'releaseWithPhaseId' => PlanField.releaseDate,
    'easierVariantOf' => PlanField.base,
    'phaseId' => PlanField.phase,
    _ => null,
  };

  // --- Bau --------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (BuildContext context, _) => PopScope<Object?>(
        canPop: !c.isDirty && !c.isSaving,
        onPopInvokedWithResult: (bool didPop, Object? _) => _onPop(didPop),
        child: PhysioPageFrame(
          docTitle: SP.docTitle(SP.rowPlan, widget.backLabel),
          builder: (BuildContext context, double width) =>
              _content(context, width),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, double width) {
    final bool wide = PhysioShellScope.wideOf(context);
    final bool keyboard = PhysioShellScope.keyboardOf(context);
    final bool large = physioLargeText(context);
    final bool two = _twoColumns(context);
    final PlanDraft? d = c.draft;
    final bool ready = c.state == PlanEditState.ready && d != null;
    final bool fixedButton =
        ready && !c.readOnly && !wide && !keyboard && !large;
    final double side =
        MediaQuery.sizeOf(context).width >= CuraPhysioDim.planSideWideMin
        ? CuraPhysioDim.planSideWidth
        : CuraPhysioDim.planSideWidthNarrow;
    final double planWidth = two && ready
        ? width - CuraPhysioDim.planColumnGap - side
        : width;
    _rowMoves = planWidth >= CuraPhysioDim.planRowMovesMin;
    final Widget main = _mainColumn(context, two: two, fixedSave: fixedButton);
    if (two && ready) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: main),
          const SizedBox(width: CuraPhysioDim.planColumnGap),
          SizedBox(
            width: side,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(
                top: CuraSpace.s6,
                bottom: CuraSpace.s6,
              ),
              child: _sideColumn(context),
            ),
          ),
        ],
      );
    }
    if (!fixedButton) return main;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(child: main),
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
    busyStatus: SP.saving,
    onPressed: c.canSave ? c.save : null,
  );

  Widget _mainColumn(
    BuildContext context, {
    required bool two,
    required bool fixedSave,
  }) {
    final bool wide = PhysioShellScope.wideOf(context);
    final PlanDraft? d = c.draft;
    final List<Widget> body = <Widget>[];
    switch (c.state) {
      case PlanEditState.initial:
      case PlanEditState.loading:
        body.add(const PhysioLoadingView(label: SP.planLoading, rows: 3));
      case PlanEditState.error:
        body.add(_loadError());
      case PlanEditState.notFound:
        body.add(
          NoticeCard(
            kind: NoticeKind.error,
            title: SP.patientNotFoundTitle,
            message: SP.patientNotFoundBody,
            action: SecondaryButton(
              label: SP.toList,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        );
      case PlanEditState.ready:
        if (d == null) {
          body.add(
            const NoticeCard(
              kind: NoticeKind.info,
              title: SP.noPlanTitle,
              message: SP.noPlanBody,
            ),
          );
        } else {
          body.addAll(_planBody(context, d, two: two));
        }
    }
    final bool showSave =
        c.state == PlanEditState.ready && d != null && !c.readOnly;
    final String name = _patientName();
    final String? injury = c.data?.injury?.label;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: CuraSpace.s6, bottom: CuraSpace.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PhysioBackRow(label: widget.backLabel),
          const SizedBox(height: CuraSpace.s2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Expanded(child: PhysioHeading(title: SP.rowPlan)),
              if (showSave && wide) ...<Widget>[
                const SizedBox(width: CuraSpace.s3),
                SizedBox(
                  width: CuraPhysioDim.planSaveWidth,
                  child: _saveButton(),
                ),
              ],
            ],
          ),
          if (name.isNotEmpty)
            _Subtitle(
              text: SP.planSubtitle(name, injury),
              dirty: c.isDirty,
              counts: d,
            ),
          const SizedBox(height: CuraSpace.s4),
          ...body,
          if (showSave && !wide && !fixedSave) ...<Widget>[
            const SizedBox(height: CuraSpace.s4),
            _saveButton(),
          ],
        ],
      ),
    );
  }

  String _patientName() {
    final data = c.data;
    if (data == null) return '';
    final String last = data.lastName ?? '';
    return last.isEmpty ? data.firstName : '${data.firstName} $last';
  }

  Widget _loadError() {
    final bool offline = c.loadError == PhysioErrorKind.offline;
    return NoticeCard(
      kind: NoticeKind.error,
      icon: offline ? CuraIcons.wifiOff : null,
      title: offline ? SP.offlineTitle : SP.planLoadFailed,
      message: offline ? SP.listOfflineBody : '',
      action: SecondaryButton(label: SP.retry, onPressed: c.load),
    );
  }

  List<Widget> _planBody(
    BuildContext context,
    PlanDraft d, {
    required bool two,
  }) {
    const SizedBox gap = SizedBox(height: CuraSpace.s3);
    final bool readOnly = c.readOnly;
    final bool edit = c.canEdit;
    final List<Widget> out = <Widget>[];
    if (readOnly) {
      out
        ..add(
          NoticeCard(
            kind: NoticeKind.info,
            icon: CuraIcons.lock,
            title: SP.closedTitle,
            message: SP.closedBody,
          ),
        )
        ..add(gap);
    }
    if (c.isSaving) {
      out.add(
        Semantics(
          liveRegion: true,
          label: SP.planSavingLive,
          child: const SizedBox.shrink(),
        ),
      );
    }
    final Widget? saveCard = _saveCard();
    if (saveCard != null) {
      out
        ..add(saveCard)
        ..add(gap);
    }
    final PlanValidation? v = c.validation;
    if (v != null && !v.isValid && c.saveState == PlanSaveState.invalid) {
      out
        ..add(_summary(d, v))
        ..add(gap);
    }
    for (final DraftNotice n in c.notices) {
      final String text = switch (n) {
        DraftNotice.currentPhaseReset => SP.noticeCurrentReset,
        DraftNotice.releasesCleared => SP.noticeReleasesCleared,
        DraftNotice.variantsDetached => SP.noticeVariantsDetached,
        DraftNotice.itemsRemoved => SP.noticeItemsRemoved,
        DraftNotice.variantRejected => SP.noticeVariantRejected,
      };
      out.add(NoticeCard(kind: NoticeKind.info, message: text));
      out.add(gap);
    }
    if (d.phases.isEmpty) {
      out.add(
        NoticeCard(
          kind: NoticeKind.info,
          title: SP.planEmptyTitle,
          message: readOnly ? '' : SP.planEmptyBody,
          action: readOnly
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SecondaryButton(
                      label: SP.addPhase,
                      icon: CuraIcons.plus,
                      focusNode: _addPhaseNode,
                      onPressed: edit ? _addPhase : null,
                    ),
                    const SizedBox(height: CuraSpace.s2),
                    SecondaryButton(
                      label: SP.applyTemplate,
                      focusNode: _templateNode,
                      onPressed: edit ? _applyTemplate : null,
                    ),
                  ],
                ),
        ),
      );
      return out;
    }
    for (int i = 0; i < d.phases.length; i++) {
      out
        ..add(_phase(context, d, d.phases[i], i, two: two))
        ..add(gap);
    }
    if (!readOnly) {
      out.add(
        SecondaryButton(
          label: SP.addPhase,
          icon: CuraIcons.plus,
          focusNode: _addPhaseNode,
          onPressed: edit ? _addPhase : null,
        ),
      );
    }
    return out;
  }

  Widget? _saveCard() {
    switch (c.saveState) {
      case PlanSaveState.conflict:
        return Focus(
          focusNode: _errorNode,
          child: NoticeCard(
            kind: NoticeKind.error,
            title: SP.conflictTitle,
            message: SP.conflictBody,
            action: SecondaryButton(label: SP.reload, onPressed: _reload),
          ),
        );
      case PlanSaveState.failed:
        final PhysioErrorKind? e = c.saveError;
        final bool offline = e == PhysioErrorKind.offline;
        final String body = switch (e) {
          PhysioErrorKind.timeout => SP.planSaveUnclearBody,
          PhysioErrorKind.sessionExpired => SP.planSaveSessionBody,
          _ => SP.changesKept,
        };
        return Focus(
          focusNode: _errorNode,
          child: NoticeCard(
            kind: NoticeKind.error,
            icon: offline ? CuraIcons.wifiOff : null,
            title: offline ? SP.offlineTitle : SP.planSaveFailed,
            message: body,
            action: SecondaryButton(
              label: SP.retry,
              onPressed: c.canSave ? c.save : null,
            ),
          ),
        );
      case PlanSaveState.idle:
      case PlanSaveState.saving:
      case PlanSaveState.saved:
      case PlanSaveState.invalid:
      case PlanSaveState.closed:
        return null;
    }
  }

  Widget _summary(PlanDraft d, PlanValidation v) {
    final List<ValidationEntry> entries = <ValidationEntry>[];
    for (final PlanIssue i in v.issues) {
      final String where;
      switch (i.scope) {
        case PlanIssueScope.phase:
          where = SP.issueWherePhase(_phaseNumber(d, i.id));
        case PlanIssueScope.item:
          final DraftItem? item = i.id == null ? null : d.itemById(i.id!);
          where = item == null
              ? SP.issueWherePhase(0)
              : SP.issueWhereItem(_nameOf(item), _phaseNumber(d, item.phaseId));
        case PlanIssueScope.plan:
          where = '';
      }
      final String message = issueMessage(i, mode: _modes[i.id]);
      final String field = issueFieldLabel(i);
      entries.add(
        ValidationEntry(
          label: i.scope == PlanIssueScope.plan
              ? message
              : SP.issueLine(where, field, message),
          onPressed: () => _jump(i),
        ),
      );
    }
    return ValidationSummary(
      title: SP.validationTitle,
      entries: entries,
      focusNode: _issueNode,
    );
  }

  Widget _phase(
    BuildContext context,
    PlanDraft d,
    DraftPhase p,
    int index, {
    required bool two,
  }) {
    final List<DraftItem> items = d.itemsOfPhase(p.id);
    final bool readOnly = c.readOnly;
    final bool edit = c.canEdit;
    final bool current = d.currentPhaseId == p.id;
    final String title = _phaseTitle(p);
    return PlanPhaseSection(
      key: ValueKey<String>('phase-${p.id}'),
      number: index + 1,
      title: title,
      meta: SP.phaseMeta(p.plannedWeeks, items.length),
      headingLabel: SP.phaseSemantics(
        index + 1,
        title,
        p.plannedWeeks,
        current,
      ),
      current: current,
      currentLabel: SP.currentPhaseMark,
      emptyText: SP.phaseEmpty,
      onEdit: readOnly ? null : () => _openPhase(p.id),
      editLabel: SP.editPhaseOf(index + 1),
      editFocusNode: _node(_phaseEditNodes, p.id),
      footer: readOnly
          ? null
          : SecondaryButton(
              label: SP.addExercise,
              semanticLabel: SP.addExerciseTo(index + 1),
              icon: CuraIcons.plus,
              focusNode: _node(_phaseAddNodes, p.id),
              onPressed: edit ? () => _openCatalog(p.id) : null,
            ),
      children: <Widget>[
        if (readOnly)
          for (int i = 0; i < items.length; i++)
            _row(context, d, p, items, i, two: two)
        else
          ReorderableList(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            onReorder: (int a, int b) => _onReorder(p, a, b),
            itemBuilder: (BuildContext context, int i) => KeyedSubtree(
              key: ValueKey<String>('item-${items[i].id}'),
              child: _row(context, d, p, items, i, two: two),
            ),
          ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    PlanDraft d,
    DraftPhase phase,
    List<DraftItem> items,
    int index, {
    required bool two,
  }) {
    final DraftItem item = items[index];
    final bool edit = c.canEdit;
    final bool readOnly = c.readOnly;
    final String name = _nameOf(item);
    final int total = items.length;
    final List<String> spoken = <String>[name, ...planValueParts(item)];
    final List<Widget> chips = <Widget>[];
    final ReleaseMode mode = releaseModeOf(item, _modes[item.id]);
    if (item.release.name != 'active' || item.releaseOn != null) {
      if (item.releaseOn != null) {
        final LocalDay day = item.releaseOn!;
        final String text = SP.releaseFrom(
          SP.dateShort(
            day.year,
            day.month,
            day.day,
            LocalDay.from(PhysioScope.of(context).clock()).year,
          ),
        );
        chips.add(InfoChip(icon: CuraIcons.calendar, label: text));
        spoken.add(text);
      } else if (item.releaseWithPhaseId != null) {
        final String text = SP.releaseWithChip(
          _phaseNumber(d, item.releaseWithPhaseId),
        );
        chips.add(InfoChip(icon: CuraIcons.calendar, label: text));
        spoken.add(text);
      }
    }
    final DraftItem? base = item.easierVariantOf == null
        ? null
        : d.itemById(item.easierVariantOf!);
    if (base != null) {
      final String text = SP.variantOfChip(_nameOf(base));
      chips.add(InfoChip(label: text));
      spoken.add(text);
    }
    for (final DraftItem v in d.items) {
      if (v.easierVariantOf == item.id) {
        final String text = SP.hasVariantChip(_nameOf(v));
        chips.add(InfoChip(label: text));
        spoken.add(text);
      }
    }
    String? issueText;
    final PlanValidation? v = c.validation;
    if (v != null) {
      final List<String> parts = <String>[
        for (final PlanIssue i in v.forId(item.id))
          SP.rowIssue(
            issueFieldLabel(i),
            issueMessage(i, mode: _modes[item.id] ?? mode),
          ),
      ];
      if (parts.isNotEmpty) issueText = parts.join(SP.valueSeparator);
    }
    if (issueText != null) spoken.add(issueText);
    spoken.add(SP.positionOf(index + 1, total));
    final bool grabbed = _grabbedId == item.id;
    final CustomSemanticsAction up = CustomSemanticsAction(label: SP.moveUp);
    final CustomSemanticsAction down = CustomSemanticsAction(
      label: SP.moveDown,
    );
    final Map<CustomSemanticsAction, VoidCallback> actions =
        <CustomSemanticsAction, VoidCallback>{
          if (edit && index > 0) up: () => _moveBy(item, -1),
          if (edit && index < total - 1) down: () => _moveBy(item, 1),
        };
    final bool buttons = edit && _rowMoves;
    final Widget? handle = readOnly
        ? null
        : ReorderableDragStartListener(
            index: index,
            enabled: edit,
            child: PlanMoveHandle(
              label: SP.moveHandleLabel(name, index + 1, total),
              hint: SP.moveHandleHint,
              grabbedLabel: SP.moveGrabbed,
              focusNode: _node(_gripNodes, item.id),
              grabbed: grabbed,
              onToggleGrab: () => _toggleGrab(item),
              onMoveBy: (int delta) => _moveBy(item, delta),
              onCancel: () => _cancelGrab(item),
              onBlur: () => _blurGrab(item),
              customActions: actions,
            ),
          );
    return PlanItemRow(
      name: name,
      valuesLine: planValuesLine(item),
      semanticLabel: SP.rowSemantics(spoken),
      onOpen: () => _openItem(item.id),
      focusNode: _node(_rowNodes, item.id),
      handle: handle,
      chips: chips,
      issueText: issueText,
      selected: two && _selectedItemId == item.id,
      grabbed: grabbed,
      indent: base != null && index > 0 && items[index - 1].id == base.id,
      showMoveButtons: buttons,
      onMoveUp: edit && index > 0 ? () => _moveBy(item, -1) : null,
      onMoveDown: edit && index < total - 1 ? () => _moveBy(item, 1) : null,
      moveUpLabel: SP.moveUp,
      moveDownLabel: SP.moveDown,
      customActions: actions,
    );
  }

  // --- Rechte Spalte (ab 1024 dp) ---------------------------------------------

  Widget _sideColumn(BuildContext context) {
    final PlanDraft d = c.draft!;
    final String? selected = _selectedItemId;
    if (selected != null && d.itemById(selected) != null) {
      final CuraColors col = CuraColors.of(context);
      final CuraTypography t = CuraTypography.of(context);
      final DraftItem item = d.itemById(selected)!;
      final PhysioSession session = PhysioScope.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              SP.itemPanelTitle,
              style: t.title.copyWith(color: col.text1),
            ),
          ),
          Text(_nameOf(item), style: t.secondary.copyWith(color: col.text2)),
          const SizedBox(height: CuraSpace.s2),
          CuraTextButton(
            label: SP.backToCatalog,
            icon: CuraIcons.arrowLeft,
            flushStart: true,
            onPressed: _closeSideItem,
          ),
          const SizedBox(height: CuraSpace.s2),
          PlanItemEditor(
            key: ValueKey<String>('edit-$selected'),
            controller: c,
            itemId: selected,
            modes: _modes,
            today: LocalDay.from(session.clock()),
            initialFocus: _selectedFocus,
            onMoveBy: (int delta) => _moveBy(item, delta),
            onRemove: () => _removeItem(selected),
            onClose: _closeSideItem,
          ),
        ],
      );
    }
    final String? target = _targetOf(d);
    final DraftPhase? phase = target == null ? null : d.phaseById(target);
    return PlanCatalog(
      controller: c,
      wide: true,
      canAdd: phase != null,
      searchFocusNode: _searchNode,
      targetFocusNode: _targetNode,
      targetValue: phase == null
          ? null
          : SP.phaseValue(_phaseNumber(d, phase.id), phase.title),
      onTargetTap: () async {
        final String? id = await pickPhase(
          context: context,
          title: SP.addTo,
          phases: d.phases,
          selectedId: target,
          trigger: _targetNode,
        );
        if (id != null && mounted) setState(() => _targetPhaseId = id);
      },
      onPick: (ExerciseOption e) {
        if (target != null) _add(target, e);
      },
    );
  }

  void _closeSideItem() {
    final String? id = _selectedItemId;
    setState(() => _selectedItemId = null);
    if (id != null && _rowNodes[id] != null) _focusAfterFrame(_rowNodes[id]!);
  }

  /// Ziel-Phase für „Hinzufügen“: die zuletzt gewählte, sonst die aktuelle,
  /// sonst die letzte.
  String? _targetOf(PlanDraft d) {
    if (d.phases.isEmpty) return null;
    if (_targetPhaseId != null && d.phaseById(_targetPhaseId!) != null) {
      return _targetPhaseId;
    }
    return d.currentPhaseId ?? d.phases.last.id;
  }
}

/// „Name · Verletzung“ mit „Nicht gespeichert“ und der Zählzeile.
class _Subtitle extends StatelessWidget {
  const _Subtitle({
    required this.text,
    required this.dirty,
    required this.counts,
  });

  final String text;
  final bool dirty;
  final PlanDraft? counts;

  @override
  Widget build(BuildContext context) {
    final CuraColors col = CuraColors.of(context);
    final CuraTypography t = CuraTypography.of(context);
    final PlanDraft? d = counts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(text, style: t.body.copyWith(color: col.text2)),
        if (d != null) ...<Widget>[
          const SizedBox(height: CuraSpace.s1),
          Semantics(
            container: true,
            label: SP.planCountsLabel(d.phases.length, d.items.length),
            excludeSemantics: true,
            child: Text.rich(
              TextSpan(
                style: t.secondary.copyWith(color: col.text2),
                children: <InlineSpan>[
                  TextSpan(
                    text: d.phases.length.toString(),
                    style: t.statUnit.copyWith(color: col.text1),
                  ),
                  TextSpan(text: SP.phasesUnit(d.phases.length)),
                  const TextSpan(text: SP.subtitleSeparator),
                  TextSpan(
                    text: d.items.length.toString(),
                    style: t.statUnit.copyWith(color: col.text1),
                  ),
                  TextSpan(text: SP.exercisesUnit(d.items.length)),
                ],
              ),
            ),
          ),
        ],
        if (dirty) ...<Widget>[
          const SizedBox(height: CuraSpace.s2),
          InfoChip(icon: CuraIcons.edit, label: SP.planUnsaved),
        ],
      ],
    );
  }
}
