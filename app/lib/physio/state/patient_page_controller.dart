// Schlanke Patientenseite (Plan F2-7, E2; Brief E-V3-10, 8): Kopf, Zugang
// („Neuen Code erzeugen“), Hauptphysio ändern und Patientendaten (Nachname,
// Verletzung, Datum der Verletzung; Nutzerentscheidung 9). Schreibende Aufrufe laufen
// je Art durch ein Tor (zweiter Aufruf während eines laufenden ist
// wirkungslos) und übernehmen nur die Antwort des zuletzt gestarteten.
import 'package:flutter/foundation.dart';

import '../../backend/physio_backend.dart';
import '../../logic/clock.dart';
import '../../logic/framework.dart' show PatientStatus;
import '../../logic/physio_error_kind.dart';
import '../../logic/text_trim.dart';
import 'new_patient_controller.dart' show AccessCode, accessCodeFor;
import 'physio_errors.dart';
import 'physio_session.dart';

enum PageLoadState { initial, loading, ready, notFound, error }

enum ActionState { idle, running, failed, done }

/// Fehler im Panel „Patientendaten“ beim Speichern.
enum PatientDataIssue { injuryLabelRequired, referenceDateRequired }

/// Darf für diesen Status ein neuer Code erzeugt werden (Brief 8.2, A9)?
bool canRegenerateInvitation(PatientStatus status) =>
    status == PatientStatus.invited || status == PatientStatus.active;

/// Verliert das bisherige Gerät mit einem neuen Code den Zugang (Dialogtext,
/// L6-A9)?
bool regenerateRevokesDevice(PatientStatus status) =>
    status == PatientStatus.active;

class PatientPageController extends ChangeNotifier implements SessionBound {
  PatientPageController(this._session, this.patientId) {
    _session.register(this);
  }

  final PhysioSession _session;
  final String patientId;

  PageLoadState _state = PageLoadState.initial;
  PhysioErrorKind? _error;
  PatientOverview? _overview;
  int _loadRequest = 0;

  // Hauptphysio
  PageLoadState _physiosState = PageLoadState.initial;
  List<PracticePhysio> _physios = const <PracticePhysio>[];
  int _physiosRequest = 0;
  ActionState _mainPhysioState = ActionState.idle;
  PhysioErrorKind? _mainPhysioError;
  int _mainPhysioRequest = 0;

  // Neuer Code
  ActionState _regenerateState = ActionState.idle;
  PhysioErrorKind? _regenerateError;
  AccessCode? _newCode;
  int _regenerateRequest = 0;

  // Patientendaten
  ActionState _dataState = ActionState.idle;
  PhysioErrorKind? _dataError;
  int _dataRequest = 0;

  bool _disposed = false;

  PageLoadState get state => _state;
  PhysioErrorKind? get error => _error;
  PatientOverview? get overview => _overview;

  PageLoadState get physiosState => _physiosState;
  List<PracticePhysio> get physios => _physios;
  ActionState get mainPhysioState => _mainPhysioState;
  PhysioErrorKind? get mainPhysioError => _mainPhysioError;

  ActionState get regenerateState => _regenerateState;
  PhysioErrorKind? get regenerateError => _regenerateError;

  /// Der neue Code (nur im Speicher, bis die Anzeige geschlossen wird).
  AccessCode? get newCode => _newCode;

  ActionState get dataState => _dataState;
  PhysioErrorKind? get dataError => _dataError;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// Lädt bzw. aktualisiert den Kopf der Seite.
  Future<void> load() async {
    final int request = ++_loadRequest;
    if (_overview == null) _state = PageLoadState.loading;
    _changed();
    try {
      final PatientOverview? o = await _session.run(
        (b) => b.loadPatient(patientId),
      );
      if (request != _loadRequest) return;
      _overview = o;
      _state = o == null ? PageLoadState.notFound : PageLoadState.ready;
      _error = null;
    } on Object catch (e) {
      if (request != _loadRequest) return;
      final PhysioErrorKind kind = physioErrorOf(e);
      _error = kind;
      if (kind == PhysioErrorKind.notAllowed) {
        _overview = null;
        _state = PageLoadState.notFound;
      } else if (_overview == null) {
        _state = PageLoadState.error;
      }
    }
    _changed();
  }

  // -------------------------------------------------------------------------
  // Hauptphysio
  // -------------------------------------------------------------------------

  Future<void> loadPhysios() async {
    final int request = ++_physiosRequest;
    _physiosState = PageLoadState.loading;
    _changed();
    try {
      final List<PracticePhysio> list = await _session.run(
        (b) => b.loadPracticePhysios(),
      );
      if (request != _physiosRequest) return;
      _physios = List<PracticePhysio>.unmodifiable(list);
      _physiosState = PageLoadState.ready;
    } on Object {
      if (request != _physiosRequest) return;
      _physiosState = PageLoadState.error;
    }
    _changed();
  }

  /// Setzt den Hauptphysio; `true` bei Erfolg. Wirkungslos (`false`), während
  /// ein Wechsel läuft.
  Future<bool> setMainPhysio(String physioId) async {
    if (_mainPhysioState == ActionState.running) return false;
    final int request = ++_mainPhysioRequest;
    _mainPhysioState = ActionState.running;
    _mainPhysioError = null;
    _changed();
    try {
      await _session.run((b) => b.setMainPhysio(patientId, physioId));
      if (request != _mainPhysioRequest) return false;
      _mainPhysioState = ActionState.done;
      _changed();
      await load();
      return true;
    } on Object catch (e) {
      if (request != _mainPhysioRequest) return false;
      _mainPhysioError = physioErrorOf(e);
      _mainPhysioState = ActionState.failed;
      _changed();
      return false;
    }
  }

  // -------------------------------------------------------------------------
  // Neuer Code
  // -------------------------------------------------------------------------

  /// „Neuen Code erzeugen“ (nach dem Dialog). Wirkungslos, während ein Aufruf
  /// läuft oder der Status es nicht erlaubt.
  Future<void> regenerateInvitation() async {
    if (_regenerateState == ActionState.running) return;
    final PatientOverview? o = _overview;
    if (o == null || !canRegenerateInvitation(o.row.status)) return;
    final int request = ++_regenerateRequest;
    _regenerateState = ActionState.running;
    _regenerateError = null;
    _newCode = null;
    _changed();
    try {
      final InvitationCode code = await _session.run(
        (b) => b.regenerateInvitation(patientId),
      );
      if (request != _regenerateRequest) return;
      _newCode = accessCodeFor(
        patientId: patientId,
        firstName: o.row.firstName,
        invitation: code,
        linkBase: _session.inviteLinkBase,
      );
      _regenerateState = ActionState.done;
      _changed();
      await load();
      return;
    } on Object catch (e) {
      if (request != _regenerateRequest) return;
      _regenerateError = physioErrorOf(e);
      _regenerateState = ActionState.failed;
    }
    _changed();
  }

  /// Zugangsanzeige geschlossen: der Code verschwindet aus dem Speicher.
  void clearNewCode() {
    _regenerateRequest++;
    _newCode = null;
    _regenerateState = ActionState.idle;
    _regenerateError = null;
    _changed();
  }

  // -------------------------------------------------------------------------
  // Patientendaten
  // -------------------------------------------------------------------------

  /// Prüft die Eingaben des Panels (Unicode-Leerraum gilt als leer).
  static List<PatientDataIssue> patientDataIssues({
    required String injuryLabel,
    required LocalDay? referenceDate,
  }) => <PatientDataIssue>[
    if (isBlankText(injuryLabel)) PatientDataIssue.injuryLabelRequired,
    if (referenceDate == null) PatientDataIssue.referenceDateRequired,
  ];

  /// Vergisst das Ergebnis des letzten Speicherns (Panel neu geöffnet).
  void clearDataResult() {
    if (_dataState == ActionState.running) return;
    _dataState = ActionState.idle;
    _dataError = null;
    _changed();
  }

  /// Speichert Nachname, Verletzungsname und Datum der Verletzung der aktiven
  /// Verletzung. Liefert die Eingabefehler (dann kein Aufruf); wirkungslos,
  /// während ein Speichern läuft.
  Future<List<PatientDataIssue>> savePatientData({
    required String lastName,
    required String injuryLabel,
    required LocalDay? referenceDate,
  }) async {
    if (_dataState == ActionState.running) return const <PatientDataIssue>[];
    final List<PatientDataIssue> issues = patientDataIssues(
      injuryLabel: injuryLabel,
      referenceDate: referenceDate,
    );
    if (issues.isNotEmpty) return issues;
    final String? injuryId = _overview?.row.injuryId;
    if (injuryId == null) return const <PatientDataIssue>[];
    final PatientDataChange change = PatientDataChange(
      injuryId: injuryId,
      injuryLabel: trimUnicode(injuryLabel),
      referenceDate: referenceDate!,
      lastName: trimmedOrNull(lastName),
    );
    final int request = ++_dataRequest;
    _dataState = ActionState.running;
    _dataError = null;
    _changed();
    try {
      await _session.run((b) => b.updatePatientData(patientId, change));
      if (request != _dataRequest) return const <PatientDataIssue>[];
      _dataState = ActionState.done;
      _changed();
      await load();
    } on Object catch (e) {
      if (request != _dataRequest) return const <PatientDataIssue>[];
      _dataError = physioErrorOf(e);
      _dataState = ActionState.failed;
      _changed();
    }
    return const <PatientDataIssue>[];
  }

  @override
  void discard() {
    _loadRequest++;
    _physiosRequest++;
    _mainPhysioRequest++;
    _regenerateRequest++;
    _dataRequest++;
    _state = PageLoadState.initial;
    _overview = null;
    _error = null;
    _physios = const <PracticePhysio>[];
    _physiosState = PageLoadState.initial;
    _mainPhysioState = ActionState.idle;
    _mainPhysioError = null;
    _regenerateState = ActionState.idle;
    _regenerateError = null;
    _newCode = null;
    _dataState = ActionState.idle;
    _dataError = null;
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
