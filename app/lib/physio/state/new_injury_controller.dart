// „Neue Verletzung“ (Plan F2-8, PB-7, 2 „F2-8b2“; Brief E-V3-11, 6). Formular
// und Anlege-ID stehen in `lib/logic/new_injury_form.dart`. Der Wechsel schließt
// die aktive Verletzung samt Plan und ist nicht umkehrbar; die Rückfrage mit den
// Folgen stellt die UI vor [submit].
//
// Wie „Neuer Patient“: Während eines laufenden Aufrufs ist ein zweites
// „Anlegen“ wirkungslos (Tor); nur die Antwort des zuletzt gestarteten Aufrufs
// zählt. Eine Zeitüberschreitung lässt den Server weiterarbeiten: die
// Wiederholung mit unveränderten Eingaben trägt dieselbe ID (gleicher Patient
// = Erfolg ohne Wirkung). Geänderte Eingaben nach einem Versuch bekommen eine
// neue ID; ein `idempotency_mismatch` ebenfalls (Eingaben bleiben).
//
// Fehler (Eingaben bleiben immer): [PhysioErrorKind.conflict] = die Verletzung
// wurde inzwischen gewechselt (Historie neu laden, danach ein neues Formular
// mit der aktuellen Verletzung), [PhysioErrorKind.invalidLocalDay] = Uhr des
// Geräts, sonst die allgemeinen Fehler. Nach dem Erfolg lädt die Patientenliste
// neu; Übersicht und Historie lädt die UI.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../backend/physio_backend.dart';
import '../../logic/clock.dart';
import '../../logic/new_injury_form.dart';
import '../../logic/physio_error_kind.dart';
import '../../logic/text_trim.dart';
import 'new_patient_controller.dart' show TemplatesState;
import 'physio_errors.dart';
import 'physio_session.dart';

enum NewInjuryState { editing, saving, failed, created }

class NewInjuryController extends ChangeNotifier implements SessionBound {
  /// [expectedInjuryId]: die Verletzung, die der Physio beim Öffnen als aktiv
  /// sah (`null`: keine).
  NewInjuryController(
    this._session,
    this.patientId, {
    String? expectedInjuryId,
    String Function()? newId,
  }) : _newId = newId,
       _form = NewInjuryForm.initial(
         patientId: patientId,
         expectedInjuryId: expectedInjuryId,
         newId: newId,
       ) {
    _session.register(this);
  }

  final PhysioSession _session;
  final String patientId;
  final String Function()? _newId;

  NewInjuryForm _form;
  NewInjuryState _state = NewInjuryState.editing;
  PhysioErrorKind? _error;
  List<NewInjuryIssue> _issues = const <NewInjuryIssue>[];
  int _request = 0;

  TemplatesState _templatesState = TemplatesState.initial;
  List<PlanTemplateOption> _templates = const <PlanTemplateOption>[];
  int _templatesRequest = 0;

  /// Die Verletzung wurde automatisch aus der Vorlage gefüllt.
  bool _injuryFromTemplate = false;
  bool _disposed = false;

  NewInjuryForm get form => _form;
  NewInjuryState get state => _state;
  PhysioErrorKind? get error => _error;

  /// Fehler des letzten Versuchs, „Anlegen“ zu tippen (sonst leer).
  List<NewInjuryIssue> get issues => _issues;
  bool get isSaving => _state == NewInjuryState.saving;
  bool get isCreated => _state == NewInjuryState.created;

  /// Die Verletzung wurde inzwischen gewechselt (anderes Fenster, andere
  /// Person): „Neu laden“ statt „Nochmal versuchen“.
  bool get isStale => _error == PhysioErrorKind.conflict;

  /// „Neue Verletzung anlegen“ ist aktiv (Brief 6: deaktiviert, solange
  /// weder Verletzung noch Vorlage gewählt sind).
  bool get canSubmit => !isSaving && !isCreated && _form.isValid;

  /// Es gibt Eingaben, die beim Schließen verloren gingen.
  bool get hasUnsavedInput => !isCreated && _form.isDirty;

  /// Ein Schreibvorgang läuft: nicht verlassen, nicht verwerfen.
  bool get isBusy => isSaving;

  TemplatesState get templatesState => _templatesState;
  List<PlanTemplateOption> get templates => _templates;
  bool get injuryFromTemplate => _injuryFromTemplate;

  PlanTemplateOption? get selectedTemplate {
    final String? id = _form.templateId;
    if (id == null) return null;
    for (final PlanTemplateOption t in _templates) {
      if (t.id == id) return t;
    }
    return null;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Eingaben (schreibgeschützt während des Speicherns)
  // -------------------------------------------------------------------------

  void _edit(NewInjuryForm Function(NewInjuryForm f) change) {
    if (isSaving || isCreated) return;
    _form = change(_form);
    _issues = const <NewInjuryIssue>[];
    _changed();
  }

  void setLabel(String value) {
    _injuryFromTemplate = false;
    _edit((NewInjuryForm f) => f.copyWith(label: value, newId: _newId));
  }

  /// Datum der Verletzung oder OP; `null` = keines (dann der Wechseltag).
  void setReferenceDate(LocalDay? day) => _edit(
    (NewInjuryForm f) => day == null
        ? f.copyWith(clearReferenceDate: true, newId: _newId)
        : f.copyWith(referenceDate: day, newId: _newId),
  );

  /// Wählt eine Vorlage (`null` = ohne). Die Verletzung wird nur übernommen,
  /// wenn das Feld leer ist oder noch den Vorlagenwert trägt.
  void selectTemplate(PlanTemplateOption? template) {
    if (isSaving || isCreated) return;
    final bool replaceable = isBlankText(_form.label) || _injuryFromTemplate;
    final String? label = trimmedOrNull(template?.injuryLabel);
    _edit((NewInjuryForm f) {
      NewInjuryForm next = template == null
          ? f.copyWith(clearTemplate: true, newId: _newId)
          : f.copyWith(templateId: template.id, newId: _newId);
      if (replaceable && label != null) {
        next = next.copyWith(label: label, newId: _newId);
      }
      return next;
    });
    _injuryFromTemplate = replaceable && label != null;
    _changed();
  }

  /// Lädt die Vorlagen (CuraOne-Beispiele und Praxis).
  Future<void> loadTemplates() async {
    final int request = ++_templatesRequest;
    _templatesState = TemplatesState.loading;
    _changed();
    try {
      final List<PlanTemplateOption> list = await _session.run(
        (PhysioBackend b) => b.loadTemplates(),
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
  // Anlegen
  // -------------------------------------------------------------------------

  /// „Neue Verletzung anlegen“ (nach der Rückfrage) bzw. „Nochmal versuchen“
  /// (gleiche Anfrage, solange die Eingaben gleich sind). `true` bei Erfolg.
  /// Wirkungslos (`false`) während eines laufenden Aufrufs.
  Future<bool> submit() async {
    if (isSaving || isCreated) return isCreated;
    final NewInjuryPreparation prep = _form.prepare(_session.clock);
    if (!prep.isValid) {
      _issues = prep.issues;
      _changed();
      return false;
    }
    _form = prep.form;
    final NewInjuryRequest request = prep.request!;
    final int token = ++_request;
    _state = NewInjuryState.saving;
    _error = null;
    _issues = const <NewInjuryIssue>[];
    _changed();
    try {
      await _session.run((PhysioBackend b) => b.startNewInjury(request));
      if (token != _request) return false;
      _state = NewInjuryState.created;
      _changed();
      unawaited(_session.patients.load());
      return true;
    } on Object catch (e) {
      if (token != _request) return false;
      final PhysioErrorKind kind = physioErrorOf(e);
      if (kind == PhysioErrorKind.idempotencyMismatch) {
        // Die ID ist an andere Eingaben gebunden: der nächste Versuch ist eine
        // neue Anfrage (neue ID), die Eingaben bleiben.
        _form =
            NewInjuryForm.initial(
              patientId: patientId,
              expectedInjuryId: _form.expectedInjuryId,
              newId: _newId,
            ).copyWith(
              label: _form.label,
              templateId: _form.templateId,
              referenceDate: _form.referenceDate,
              newId: _newId,
            );
      }
      _error = kind;
      _state = NewInjuryState.failed;
      _changed();
      return false;
    }
  }

  /// Neues, leeres Formular; [expectedInjuryId] ist die jetzt aktive
  /// Verletzung (nach „Neu laden“). Eine noch laufende Antwort wird nicht mehr
  /// übernommen.
  void reset({String? expectedInjuryId}) {
    _request++;
    _form = NewInjuryForm.initial(
      patientId: patientId,
      expectedInjuryId: expectedInjuryId ?? _form.expectedInjuryId,
      newId: _newId,
    );
    _state = NewInjuryState.editing;
    _error = null;
    _issues = const <NewInjuryIssue>[];
    _injuryFromTemplate = false;
    _changed();
  }

  @override
  void discard() {
    _templatesRequest++;
    _templates = const <PlanTemplateOption>[];
    _templatesState = TemplatesState.initial;
    reset();
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    _templatesRequest++;
    _session.unregister(this);
    super.dispose();
  }
}
