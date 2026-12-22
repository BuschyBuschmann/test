// „Neuer Patient“ (Plan F2-7, PB-E, 6.6; Brief E-V3-10, 7). Formularlogik
// und Anlege-ID stehen in `lib/logic/new_patient_form.dart`.
//
// Rennen (MINOR-F, L6-A8): Während eines laufenden Aufrufs ist ein zweites
// „Anlegen“ wirkungslos (Tor). Nur die Antwort des zuletzt gestarteten
// Aufrufs wird übernommen; nach [discard] oder [reset] kommt keine ältere
// Antwort mehr an. Eine Zeitüberschreitung beim Client lässt den Server
// weiterarbeiten: die Wiederholung mit unveränderten Eingaben trägt dieselbe
// ID (der Server liefert dann einen neuen Code und widerruft den alten).
import 'package:flutter/foundation.dart';

import '../../backend/physio_backend.dart';
import '../../logic/clock.dart';
import '../../logic/invite_code.dart';
import '../../logic/new_patient_form.dart';
import '../../logic/physio_error_kind.dart';
import '../../logic/text_trim.dart';
import 'physio_errors.dart';
import 'physio_session.dart';

enum NewPatientState { editing, saving, failed, created }

enum TemplatesState { initial, loading, ready, error }

/// Was die Zugangsanzeige zeigt (Brief 7.3); der Code nur im Speicher.
class AccessCode {
  const AccessCode({
    required this.patientId,
    required this.firstName,
    required this.code,
    required this.expiresAt,
    this.link,
  });

  final String patientId;
  final String firstName;

  /// Formatiert `XXXXX-XXXXX`.
  final String code;
  final DateTime expiresAt;

  /// Einladungslink; `null` nur bei einem ungültigen Code.
  final String? link;

  @override
  String toString() => 'AccessCode($patientId)';
}

AccessCode accessCodeFor({
  required String patientId,
  required String firstName,
  required InvitationCode invitation,
  String? linkBase,
}) => AccessCode(
  patientId: patientId,
  firstName: firstName,
  code: formatInviteCode(invitation.code) ?? invitation.code,
  expiresAt: invitation.expiresAt,
  link: inviteLinkFor(invitation.code, base: linkBase),
);

class NewPatientController extends ChangeNotifier implements SessionBound {
  NewPatientController(this._session, {String Function()? newId})
    : _newId = newId,
      _form = NewPatientForm.initial(newId: newId) {
    _session.register(this);
  }

  final PhysioSession _session;
  final String Function()? _newId;

  NewPatientForm _form;
  NewPatientState _state = NewPatientState.editing;
  PhysioErrorKind? _error;
  List<NewPatientIssue> _issues = const <NewPatientIssue>[];
  AccessCode? _result;
  int _request = 0;

  TemplatesState _templatesState = TemplatesState.initial;
  List<PlanTemplateOption> _templates = const <PlanTemplateOption>[];
  int _templatesRequest = 0;

  /// Verletzung wurde automatisch aus der Vorlage gefüllt (Brief 7.1).
  bool _injuryFromTemplate = false;
  bool _disposed = false;

  NewPatientForm get form => _form;
  NewPatientState get state => _state;
  PhysioErrorKind? get error => _error;

  /// Fehler des letzten Versuchs, „Anlegen“ zu tippen (sonst leer).
  List<NewPatientIssue> get issues => _issues;
  AccessCode? get result => _result;
  bool get isSaving => _state == NewPatientState.saving;

  /// „Anlegen“ ist aktiv (Brief 7.1: deaktiviert, solange ungültig).
  bool get canSubmit => !isSaving && _form.isValid;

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

  void _edit(NewPatientForm Function(NewPatientForm f) change) {
    if (isSaving || _state == NewPatientState.created) return;
    _form = change(_form);
    _issues = const <NewPatientIssue>[];
    _changed();
  }

  void setFirstName(String value) =>
      _edit((f) => f.copyWith(firstName: value, newId: _newId));

  void setLastName(String value) =>
      _edit((f) => f.copyWith(lastName: value, newId: _newId));

  /// Datum der Verletzung oder OP; `null` = keines (dann der Anlagetag).
  void setReferenceDate(LocalDay? day) => _edit(
    (f) => day == null
        ? f.copyWith(clearReferenceDate: true, newId: _newId)
        : f.copyWith(referenceDate: day, newId: _newId),
  );

  void setInjuryLabel(String value) {
    _injuryFromTemplate = false;
    _edit((f) => f.copyWith(injuryLabel: value, newId: _newId));
  }

  /// Wählt eine Vorlage (`null` = ohne Vorlage). Die Verletzung wird nur
  /// übernommen, wenn das Feld leer ist oder noch den Vorlagenwert trägt;
  /// eigene Eingaben bleiben (Brief 7.1).
  void selectTemplate(PlanTemplateOption? template) {
    if (isSaving || _state == NewPatientState.created) return;
    final bool replaceable =
        isBlankText(_form.injuryLabel) || _injuryFromTemplate;
    final String? label = trimmedOrNull(template?.injuryLabel);
    _edit((f) {
      NewPatientForm next = template == null
          ? f.copyWith(clearTemplate: true, newId: _newId)
          : f.copyWith(templateId: template.id, newId: _newId);
      if (replaceable && label != null) {
        next = next.copyWith(injuryLabel: label, newId: _newId);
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
  // Anlegen
  // -------------------------------------------------------------------------

  /// „Anlegen“ bzw. „Nochmal versuchen“ (gleiche Anfrage, solange die
  /// Eingaben gleich sind). Wirkungslos während eines laufenden Aufrufs.
  Future<void> submit() async {
    if (isSaving || _state == NewPatientState.created) return;
    final NewPatientPreparation prep = _form.prepare(_session.clock);
    if (!prep.isValid) {
      _issues = prep.issues;
      _changed();
      return;
    }
    _form = prep.form;
    final NewPatientRequest request = prep.request!;
    final int token = ++_request;
    _state = NewPatientState.saving;
    _error = null;
    _issues = const <NewPatientIssue>[];
    _changed();
    try {
      final NewPatientResult r = await _session.run(
        (b) => b.createPatient(request),
      );
      if (token != _request) return;
      _result = accessCodeFor(
        patientId: r.patientId,
        firstName: request.firstName,
        invitation: r.invitation,
        linkBase: _session.inviteLinkBase,
      );
      _state = NewPatientState.created;
    } on Object catch (e) {
      if (token != _request) return;
      final PhysioErrorKind kind = physioErrorOf(e);
      if (kind == PhysioErrorKind.idempotencyMismatch) {
        // Die ID ist an andere Eingaben gebunden: der nächste Versuch ist eine
        // neue Anfrage (neue ID), die Eingaben bleiben.
        _form = NewPatientForm.initial(newId: _newId).copyWith(
          firstName: _form.firstName,
          lastName: _form.lastName,
          injuryLabel: _form.injuryLabel,
          templateId: _form.templateId,
          referenceDate: _form.referenceDate,
        );
      }
      _error = kind;
      _state = NewPatientState.failed;
    }
    _changed();
  }

  /// Neues, leeres Formular (z. B. „Fertig“ und noch ein Patient); eine noch
  /// laufende Antwort wird nicht mehr übernommen.
  void reset() {
    _request++;
    _form = NewPatientForm.initial(newId: _newId);
    _state = NewPatientState.editing;
    _error = null;
    _issues = const <NewPatientIssue>[];
    _result = null;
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
