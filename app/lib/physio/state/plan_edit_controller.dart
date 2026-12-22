// Plan-Editor (Plan F2-7, P-3; Brief E-V3-10, 9). Der Entwurf
// (`lib/logic/plan_draft.dart`) liegt nur im Arbeitsspeicher (E14, A14): er
// übersteht einen Sitzungsablauf (die Anmeldung erscheint über der Seite) und
// wird erst bei Abmelden, Kontowechsel oder ausdrücklichem „Neu laden“
// verworfen. Ein Entwurf mit Änderungen wird nie still überschrieben.
//
// Speichern (L6-A11): Prüfung wie der Server (`validatePlanDraft`), dann
// `save_plan` mit der Version des Ladens. Während des Speicherns sind
// Änderungen und ein zweites Speichern wirkungslos. `conflict`: der Entwurf
// bleibt, „Neu laden“ verwirft ihn (E13). Ging nur die Antwort eines
// erfolgreichen Speicherns verloren (Zeitüberschreitung), liefert die
// Wiederholung `conflict`; stimmt der Plan am Server dann genau mit dem
// gesendeten überein, gilt er als gespeichert (nichts geht verloren, nichts
// wird doppelt gemeldet). `plan_closed`: nur noch lesen.
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../backend/physio_backend.dart';
import '../../logic/framework.dart' show Plan;
import '../../logic/json_support.dart';
import '../../logic/physio_error_kind.dart';
import '../../logic/plan_draft.dart';
import '../../logic/plan_validation.dart';
import 'new_patient_controller.dart' show TemplatesState;
import 'physio_errors.dart';
import 'physio_session.dart';

enum PlanEditState { initial, loading, ready, notFound, error }

enum PlanSaveState {
  idle,
  saving,

  /// Gerade gespeichert (bis zur nächsten Änderung).
  saved,

  /// Prüfung vor dem Senden fehlgeschlagen; Fehler in [PlanEditController.validation].
  invalid,

  /// Versionskonflikt (E13).
  conflict,

  /// Plan abgeschlossen (nur lesen).
  closed,

  /// Netz, Server, Sitzung, Ablehnung; [PlanEditController.saveError].
  failed,
}

class PlanEditController extends ChangeNotifier implements SessionBound {
  PlanEditController(this._session, this.patientId) {
    _session.register(this);
  }

  final PhysioSession _session;
  final String patientId;

  PlanEditState _state = PlanEditState.initial;
  PhysioErrorKind? _loadError;
  PlanEditData? _data;
  PlanDraft? _draft;

  /// Zuletzt geladener bzw. gespeicherter Stand.
  PlanDraft? _base;
  int? _version;
  bool _closed = false;
  int _loadRequest = 0;

  PlanSaveState _saveState = PlanSaveState.idle;
  PhysioErrorKind? _saveError;
  PlanValidation? _validation;
  int _saveRequest = 0;
  Set<DraftNotice> _notices = const <DraftNotice>{};

  TemplatesState _templatesState = TemplatesState.initial;
  List<PlanTemplateOption> _templates = const <PlanTemplateOption>[];
  int _templatesRequest = 0;

  bool _disposed = false;

  PlanEditState get state => _state;
  PhysioErrorKind? get loadError => _loadError;
  PlanEditData? get data => _data;
  PlanDraft? get draft => _draft;

  /// Version des zuletzt geladenen bzw. gespeicherten Stands.
  int? get version => _version;

  /// Nur lesen: keine aktive Verletzung, kein Plan oder abgeschlossen (A12).
  bool get readOnly => (_data?.readOnly ?? true) || _closed;

  /// Ungespeicherte Änderungen; nur lesend gibt es keine (UI-L6-41, -55).
  bool get isDirty => !readOnly && (_draft?.isDirty ?? false);
  bool get isSaving => _saveState == PlanSaveState.saving;
  PlanSaveState get saveState => _saveState;
  PhysioErrorKind? get saveError => _saveError;

  /// Ergebnis der letzten Prüfung (nach einem gescheiterten „Speichern“
  /// aktuell gehalten, damit die Fehler am Feld verschwinden).
  PlanValidation? get validation => _validation;

  /// Folgen der letzten Änderung (z. B. „Varianten gelöst“).
  Set<DraftNotice> get notices => _notices;

  bool get canEdit =>
      _state == PlanEditState.ready && _draft != null && !readOnly && !isSaving;

  /// „Speichern“ aktiv (Brief 9.1: nur mit Änderungen).
  bool get canSave => canEdit && isDirty;

  TemplatesState get templatesState => _templatesState;
  List<PlanTemplateOption> get templates => _templates;

  ExerciseOption? exercise(String id) {
    for (final ExerciseOption e
        in _data?.exercises ?? const <ExerciseOption>[]) {
      if (e.id == id) return e;
    }
    return null;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Laden
  // -------------------------------------------------------------------------

  /// Lädt den Plan. Liegt schon ein Entwurf mit Änderungen vor, bleibt er und
  /// es wird nichts geladen, außer [discardDraft] ist gesetzt („Neu laden“
  /// nach Rückfrage).
  Future<void> load({bool discardDraft = false}) async {
    if (isSaving) return;
    if (isDirty && !discardDraft) return;
    final int request = ++_loadRequest;
    _state = PlanEditState.loading;
    _loadError = null;
    _changed();
    try {
      final PlanEditData? d = await _session.run(
        (b) => b.loadPlanForEdit(patientId),
      );
      if (request != _loadRequest) return;
      _apply(d);
    } on Object catch (e) {
      if (request != _loadRequest) return;
      _loadError = physioErrorOf(e);
      _state = _loadError == PhysioErrorKind.notAllowed
          ? PlanEditState.notFound
          : PlanEditState.error;
    }
    _changed();
  }

  /// „Neu laden“ nach Konflikt (verwirft den Entwurf; die Rückfrage stellt die
  /// Oberfläche vorher).
  Future<void> reload() => load(discardDraft: true);

  void _apply(PlanEditData? d) {
    _saveRequest++;
    _saveState = PlanSaveState.idle;
    _saveError = null;
    _validation = null;
    _notices = const <DraftNotice>{};
    _closed = false;
    if (d == null) {
      _data = null;
      _draft = null;
      _base = null;
      _version = null;
      _state = PlanEditState.notFound;
      return;
    }
    _data = d;
    _version = d.plan?.version;
    _draft = d.plan == null ? null : PlanDraft.fromPlan(d.plan!);
    _base = _draft;
    _state = PlanEditState.ready;
  }

  // -------------------------------------------------------------------------
  // Bearbeiten
  // -------------------------------------------------------------------------

  /// Wendet eine Operation des Entwurfs an; `false`, wenn nicht bearbeitet
  /// werden darf (lesend, Speichern läuft, nichts geladen).
  bool edit(DraftEdit Function(PlanDraft draft) operation) {
    final PlanDraft? d = _draft;
    if (!canEdit || d == null) return false;
    final DraftEdit result = operation(d);
    _draft = result.draft;
    _notices = result.notices;
    if (_validation != null) _validation = validatePlanDraft(result.draft);
    if (_saveState == PlanSaveState.saved ||
        (_saveState == PlanSaveState.invalid && _validation!.isValid)) {
      _saveState = PlanSaveState.idle;
    }
    _changed();
    return true;
  }

  /// Fügt eine Übung mit ihren Vorgaben am Ende der Phase hinzu; liefert die
  /// ID der neuen Position (`null`, wenn nicht bearbeitet werden darf).
  String? addExercise(String phaseId, ExerciseOption exercise, {String? id}) {
    String? added;
    final bool ok = edit((PlanDraft d) {
      final DraftEdit e = d.addItem(phaseId, exercise.defaults, id: id);
      final List<DraftItem> before = d.itemsOfPhase(phaseId);
      final List<DraftItem> after = e.draft.itemsOfPhase(phaseId);
      if (after.length > before.length) {
        added = after.firstWhere((DraftItem i) => d.itemById(i.id) == null).id;
      }
      return e;
    });
    return ok ? added : null;
  }

  /// „Vorlage übernehmen“ nur bei leerem Plan (E8, A11); `false`, wenn das
  /// nicht geht oder die Vorlage unlesbar ist.
  bool applyTemplate(PlanTemplateOption template) {
    final PlanDraft? d = _draft;
    if (!canEdit || d == null || d.phases.isNotEmpty) return false;
    final PlanDraft next;
    try {
      next = PlanDraft.fromTemplatePayload(template.payload, planId: d.planId);
    } on UnreadableDataException {
      return false;
    }
    return edit((_) => DraftEdit(next));
  }

  /// Vorlagen für „Vorlage übernehmen“.
  Future<void> loadTemplates() async {
    final int request = ++_templatesRequest;
    _templatesState = TemplatesState.loading;
    _changed();
    try {
      final List<PlanTemplateOption> list = await _session.run(
        (b) => b.loadTemplates(),
      );
      if (request != _templatesRequest) return;
      _templates = List<PlanTemplateOption>.unmodifiable(list);
      _templatesState = TemplatesState.ready;
    } on Object {
      if (request != _templatesRequest) return;
      _templatesState = TemplatesState.error;
    }
    _changed();
  }

  // -------------------------------------------------------------------------
  // Speichern
  // -------------------------------------------------------------------------

  /// „Speichern“ bzw. „Nochmal versuchen“. Wirkungslos ohne Änderungen,
  /// lesend oder während eines laufenden Speicherns.
  Future<void> save() async {
    final PlanDraft? d = _draft;
    final int? expected = _version;
    if (!canSave || d == null || expected == null) return;
    final PlanValidation v = validatePlanDraft(d);
    if (!v.isValid) {
      _validation = v;
      _saveState = PlanSaveState.invalid;
      _changed();
      return;
    }
    _validation = null;
    final Json payload = d.toSavePayload();
    final int request = ++_saveRequest;
    _saveState = PlanSaveState.saving;
    _saveError = null;
    _changed();
    try {
      final int version = await _session.run(
        (b) => b.savePlan(patientId, expected, payload),
      );
      if (request != _saveRequest) return;
      _saved(d, version);
    } on Object catch (e) {
      if (request != _saveRequest) return;
      final PhysioErrorKind kind = physioErrorOf(e);
      if (kind == PhysioErrorKind.conflict) {
        final int? same = await _versionIfServerEquals(payload);
        if (request != _saveRequest) return;
        if (same != null) {
          _saved(d, same);
        } else {
          _saveState = PlanSaveState.conflict;
          _saveError = kind;
        }
      } else if (kind == PhysioErrorKind.planClosed) {
        // Ab jetzt nur ansehen: Gezeigt wird der gespeicherte Stand, nicht
        // ein Entwurf, der sich nie mehr speichern lässt.
        _closed = true;
        _draft = _base;
        _notices = const <DraftNotice>{};
        _saveState = PlanSaveState.closed;
        _saveError = kind;
      } else {
        _saveState = PlanSaveState.failed;
        _saveError = kind;
      }
    }
    _changed();
  }

  void _saved(PlanDraft sent, int version) {
    _version = version;
    _draft = PlanDraft.raw(
      planId: sent.planId,
      currentPhaseId: sent.currentPhaseId,
      phases: sent.phases,
      items: sent.items,
    );
    _base = _draft;
    _saveState = PlanSaveState.saved;
    _saveError = null;
  }

  /// Nach `conflict`: Version des Servers, wenn sein Plan genau dem
  /// gesendeten entspricht (eigenes, schon gespeichertes Speichern), sonst
  /// `null`. Fehler beim Nachsehen gelten als echter Konflikt.
  Future<int?> _versionIfServerEquals(Json payload) async {
    try {
      final PlanEditData? fresh = await _session.run(
        (b) => b.loadPlanForEdit(patientId),
      );
      final Plan? plan = fresh?.plan;
      if (plan == null || plan.closed) return null;
      final String server = jsonEncode(
        PlanDraft.fromPlan(plan).toSavePayload(),
      );
      return server == jsonEncode(payload) ? plan.version : null;
    } on Object {
      return null;
    }
  }

  @override
  void discard() {
    _loadRequest++;
    _saveRequest++;
    _templatesRequest++;
    _state = PlanEditState.initial;
    _loadError = null;
    _data = null;
    _draft = null;
    _base = null;
    _version = null;
    _closed = false;
    _saveState = PlanSaveState.idle;
    _saveError = null;
    _validation = null;
    _notices = const <DraftNotice>{};
    _templates = const <PlanTemplateOption>[];
    _templatesState = TemplatesState.initial;
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    discard();
    _session.unregister(this);
    super.dispose();
  }
}
