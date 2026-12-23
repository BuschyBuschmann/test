// Baukasten: eine Übung anlegen, kopieren oder ändern und beim Speichern
// Patienten zuweisen (Plan F2-9, 2 und 3.2 „F2-9b2“; Brief-Ergänzung 8, 4).
// Formular und Zuweisung (`lib/logic/exercise_form.dart`,
// `exercise_assignment.dart`) leben nur im Arbeitsspeicher (E14, A8): sie
// überstehen einen Sitzungsablauf (die Anmeldung erscheint über der Seite) und
// werden erst bei Abmelden oder Kontowechsel ([discard]) verworfen.
//
// Speichern in drei Schritten ohne gemeinsame Transaktion, **in dieser
// Reihenfolge** (Plan 3.2; weicht vom Brief ab):
// 1. Übung anlegen oder ändern (`createExercise` mit Client-ID bzw.
//    `updateExercise` mit dem geladenen `updated_at` als Text),
// 2. Zuweisung in **einem** Aufruf (`assignExercise`, alles oder nichts),
// 3. Bilder nacheinander (Datei hochladen, Zeile eintragen; Lage ändern;
//    Entfernen). Ein gescheitertes Bild bricht die anderen nicht ab.
// Jeder Schritt meldet sein Ergebnis einzeln ([exerciseStep], [assignStep],
// [imageSteps]). Scheitert Schritt 1 oder 2, folgen die späteren nicht; was
// schon steht, bleibt stehen. „Nochmal versuchen“ ([save]) wiederholt nur das
// Offene: Die Übung wird nur gesendet, wenn sie sich vom Stand des Servers
// unterscheidet, die Zuweisung mit denselben `item_id`s (der Server legt nichts
// doppelt an), Bilder nach dem Stand der Zeilen. Eine Wiederholung nach
// verlorener Antwort bleibt dadurch ohne Dublette (L8-A6).
//
// Rennen: Während des Speicherns sind Änderungen und ein zweites „Speichern“
// wirkungslos (Doppeltipp). Nur der zuletzt gestartete Lauf zählt; nach
// [discard] und [dispose] kommt keine Antwort mehr an. Ein Konflikt
// (`conflict`: die Übung wurde inzwischen anders geändert) überschreibt nichts;
// [reloadFromServer] verwirft die Eingaben nach Rückfrage der Oberfläche.
//
// Bilddateien (Auswahl, Aufbereitung, Upload) kennt dieser Controller nicht:
// F2-9c1 reicht sie über [ExerciseImageFiles] herein. Ohne sie scheitert ein
// neues Bild beim Speichern mit einem eigenen Schritt-Fehler, alles andere
// bleibt gespeichert.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../backend/physio_backend.dart';
import '../../logic/backend_failure.dart';
import '../../logic/clock.dart';
import '../../logic/exercise_assignment.dart';
import '../../logic/exercise_form.dart';
import '../../logic/exercise_image.dart';
import '../../logic/exercise_list.dart';
import '../../logic/framework.dart' show PatientStatus;
import '../../logic/physio_error_kind.dart';
import 'physio_errors.dart';
import 'physio_session.dart';

/// Dateien der Bilder im Speicher (Storage); Umsetzung in F2-9c1.
abstract class ExerciseImageFiles {
  /// Bereitet das Bild auf und lädt die Datei hoch (noch ohne Zeile).
  Future<void> upload(String exerciseId, ImageDraft draft);

  /// Löscht die Datei eines Bildes, dessen Zeile schon gelöscht ist.
  Future<void> remove(String exerciseId, String imageId);
}

enum ExerciseEditState { initial, loading, ready, notFound, error }

enum ExerciseSaveState {
  idle,
  saving,

  /// Alles gespeichert.
  saved,

  /// Mindestens ein Schritt ist gescheitert ([exerciseError], [assignError],
  /// [imageErrors]); was schon steht, bleibt.
  failed,

  /// Die Übung wurde inzwischen anders geändert (`conflict`).
  conflict,
}

enum SaveStep {
  /// Noch nicht an der Reihe oder nichts zu tun.
  pending,
  running,
  done,
  failed,
}

class ExerciseEditController extends ChangeNotifier implements SessionBound {
  ExerciseEditController(
    this._session, {
    String Function()? newId,
    ExerciseImageFiles? imageFiles,
  }) : _newId = newId,
       // ignore: prefer_initializing_formals
       _imageFiles = imageFiles,
       _form = ExerciseForm.initial(newId: newId) {
    _session.register(this);
  }

  final PhysioSession _session;
  final String Function()? _newId;
  final ExerciseImageFiles? _imageFiles;

  ExerciseEditState _state = ExerciseEditState.ready;
  PhysioErrorKind? _loadError;
  ExerciseForm _form;
  ExerciseAssignment _assignment = const ExerciseAssignment.empty();

  /// Stand der Übung am Server (nach dem Laden bzw. dem letzten erfolgreichen
  /// Schritt 1); `null`, solange die Übung nicht gespeichert ist.
  ExerciseRecord? _server;

  /// Bildzeilen am Server, fortlaufend nachgeführt.
  List<ExerciseImageInfo> _serverImages = const <ExerciseImageInfo>[];
  bool _readOnly = false;
  int _loadRequest = 0;

  List<AssignTarget> _targets = const <AssignTarget>[];
  ExerciseTargetsState _targetsState = ExerciseTargetsState.initial;
  PhysioErrorKind? _targetsError;
  int _targetsRequest = 0;

  ExerciseSaveState _saveState = ExerciseSaveState.idle;
  SaveStep _exerciseStep = SaveStep.pending;
  SaveStep _assignStep = SaveStep.pending;
  PhysioErrorKind? _exerciseError;
  PhysioErrorKind? _assignError;
  Map<String, PhysioErrorKind> _assignPatientErrors =
      const <String, PhysioErrorKind>{};
  final Map<String, SaveStep> _imageSteps = <String, SaveStep>{};
  final Map<String, PhysioErrorKind> _imageErrors = <String, PhysioErrorKind>{};
  List<ExerciseIssue> _issues = const <ExerciseIssue>[];
  List<AssignIssue> _assignIssues = const <AssignIssue>[];
  int _assignedCount = 0;
  int _saveRequest = 0;
  bool _disposed = false;

  // -------------------------------------------------------------------------
  // Lesen
  // -------------------------------------------------------------------------

  ExerciseEditState get state => _state;
  PhysioErrorKind? get loadError => _loadError;
  ExerciseForm get form => _form;
  ExerciseAssignment get assignment => _assignment;

  /// Die Übung ist ein Katalogeintrag: nur lesen, keine Änderung.
  bool get readOnly => _readOnly;

  /// Gespeicherter Stand der Übung (mit `updatedAt`); `null` vor dem ersten
  /// erfolgreichen Speichern einer neuen Übung.
  ExerciseRecord? get savedRecord => _server;

  /// Patienten der Praxis ohne „Zugang gelöscht“ (Plan A3).
  List<AssignTarget> get targets => List<AssignTarget>.unmodifiable(
    _targets.where((AssignTarget t) => t.status != PatientStatus.accessDeleted),
  );
  ExerciseTargetsState get targetsState => _targetsState;
  PhysioErrorKind? get targetsError => _targetsError;

  ExerciseSaveState get saveState => _saveState;
  bool get isSaving => _saveState == ExerciseSaveState.saving;
  bool get isSaved => _saveState == ExerciseSaveState.saved;

  SaveStep get exerciseStep => _exerciseStep;
  SaveStep get assignStep => _assignStep;
  PhysioErrorKind? get exerciseError => _exerciseError;
  PhysioErrorKind? get assignError => _assignError;

  /// Grund je Patient, wenn `assign_exercise` ihn abgelehnt hat (nichts ist
  /// zugewiesen); leer, sobald die Zuweisung geändert wird.
  Map<String, PhysioErrorKind> get assignPatientErrors => _assignPatientErrors;

  /// Schritt je Bild-ID (nur Bilder mit etwas zu tun).
  Map<String, SaveStep> get imageSteps =>
      Map<String, SaveStep>.unmodifiable(_imageSteps);
  Map<String, PhysioErrorKind> get imageErrors =>
      Map<String, PhysioErrorKind>.unmodifiable(_imageErrors);
  SaveStep imageStep(String id) => _imageSteps[id] ?? SaveStep.pending;

  /// Eingabefehler des letzten Versuchs (sonst leer; Feldnamen wie
  /// [ExerciseIssue.field]).
  List<ExerciseIssue> get issues => _issues;
  List<AssignIssue> get assignIssues => _assignIssues;

  /// Zahl der Patienten, denen die letzte erfolgreiche Zuweisung die Übung
  /// gegeben hat.
  int get assignedCount => _assignedCount;

  /// Es gibt Eingaben, die beim Schließen verloren gingen („Änderungen
  /// verwerfen?“): Inhalt oder Bilder weichen vom Server ab (eine neue Übung:
  /// von leer), oder eine Zuweisung ist gewählt und noch nicht gesendet.
  bool get hasUnsavedInput {
    if (_readOnly || _state != ExerciseEditState.ready) return false;
    return _contentUnsaved || !_assignment.isEmpty;
  }

  bool get _contentUnsaved {
    final ExerciseRecord? s = _server;
    if (s == null) return _form.isDirty;
    return !_form.sameContentAs(s) ||
        !planImageChanges(_serverImages, _form.images).isEmpty;
  }

  /// Ein Schreibvorgang läuft: nicht verlassen, nicht verwerfen.
  bool get isBusy => isSaving;

  bool get canEdit =>
      _state == ExerciseEditState.ready && !_readOnly && !isSaving;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Öffnen
  // -------------------------------------------------------------------------

  void _resetProgress() {
    _saveState = ExerciseSaveState.idle;
    _exerciseStep = SaveStep.pending;
    _assignStep = SaveStep.pending;
    _exerciseError = null;
    _assignError = null;
    _assignPatientErrors = const <String, PhysioErrorKind>{};
    _imageSteps.clear();
    _imageErrors.clear();
    _issues = const <ExerciseIssue>[];
    _assignIssues = const <AssignIssue>[];
    _assignedCount = 0;
  }

  /// Neue, leere Übung mit frischer ID.
  void startNew() {
    if (isSaving) return;
    _saveRequest++;
    _loadRequest++;
    _server = null;
    _serverImages = const <ExerciseImageInfo>[];
    _readOnly = false;
    _form = ExerciseForm.initial(newId: _newId);
    _assignment = const ExerciseAssignment.empty();
    _resetProgress();
    _state = ExerciseEditState.ready;
    _loadError = null;
    _changed();
  }

  /// Lädt eine Übung zum Ändern (Praxis) oder Ansehen (Katalog).
  Future<void> open(String id) => _open(id, copy: false);

  /// „Kopie anlegen“: lädt die Vorlage vollständig und öffnet eine neue Übung
  /// mit frischer ID (ohne Bilder, ohne Beispiel-Kennzeichen).
  Future<void> startCopy(String templateId) => _open(templateId, copy: true);

  Future<void> _open(String id, {required bool copy}) async {
    if (isSaving) return;
    _saveRequest++;
    final int request = ++_loadRequest;
    _state = ExerciseEditState.loading;
    _loadError = null;
    _changed();
    try {
      final ExerciseRecord? record = await _session.run(
        (PhysioBackend b) => b.loadExercise(id),
      );
      if (request != _loadRequest) return;
      _resetProgress();
      if (record == null) {
        _server = null;
        _state = ExerciseEditState.notFound;
      } else if (copy) {
        _server = null;
        _serverImages = const <ExerciseImageInfo>[];
        _readOnly = false;
        _form = ExerciseForm.copyOf(record, newId: _newId);
        _assignment = const ExerciseAssignment.empty();
        _state = ExerciseEditState.ready;
      } else {
        _server = record;
        _serverImages = record.images;
        _readOnly = record.isCatalog;
        _form = ExerciseForm.fromRecord(record);
        _assignment = const ExerciseAssignment.empty();
        _state = ExerciseEditState.ready;
      }
    } on Object catch (e) {
      if (request != _loadRequest) return;
      _loadError = physioErrorOf(e);
      _state = ExerciseEditState.error;
    }
    _changed();
  }

  /// Nach einem Konflikt: lädt den Stand des Servers und verwirft die Eingaben
  /// (die Oberfläche fragt vorher). Die gewählte Zuweisung bleibt.
  Future<void> reloadFromServer() async {
    if (isSaving) return;
    final ExerciseAssignment keep = _assignment;
    await _open(_form.id, copy: false);
    if (_state == ExerciseEditState.ready) _assignment = keep;
    _changed();
  }

  // -------------------------------------------------------------------------
  // Eingaben
  // -------------------------------------------------------------------------

  void _touched() {
    // Neue Eingaben: das Ergebnis des letzten Versuchs gilt nicht mehr.
    _issues = const <ExerciseIssue>[];
    if (_saveState == ExerciseSaveState.saved) {
      _saveState = ExerciseSaveState.idle;
      _exerciseStep = SaveStep.pending;
      _assignStep = SaveStep.pending;
      _imageSteps.clear();
    }
  }

  /// Ändert das Formular; wirkungslos beim Speichern, beim Laden, bei einer
  /// Katalog-Übung.
  void update(ExerciseForm Function(ExerciseForm form) change) {
    if (!canEdit) return;
    _form = change(_form);
    _touched();
    _changed();
  }

  /// Ändert die Zuweisung (Patienten, Phase, „Damit anfangen“, Datum).
  void updateAssignment(
    ExerciseAssignment Function(ExerciseAssignment a) change,
  ) {
    if (!canEdit) return;
    _assignment = change(_assignment);
    _assignIssues = const <AssignIssue>[];
    _assignPatientErrors = const <String, PhysioErrorKind>{};
    _assignError = null;
    _touched();
    _changed();
  }

  // -------------------------------------------------------------------------
  // Zuweisungsziele
  // -------------------------------------------------------------------------

  /// Lädt Patienten, Phasen und „schon im Plan“ (auch zum Neu-Laden nach einer
  /// abgelehnten Zuweisung). Nur die Antwort des zuletzt gestarteten Ladens
  /// zählt.
  Future<void> loadTargets() async {
    final int request = ++_targetsRequest;
    if (_targetsState != ExerciseTargetsState.ready) {
      _targetsState = ExerciseTargetsState.loading;
    }
    _targetsError = null;
    _changed();
    try {
      final List<AssignTarget> list = await _session.run(
        (PhysioBackend b) => b.loadAssignTargets(_form.id),
      );
      if (request != _targetsRequest) return;
      _targets = List<AssignTarget>.unmodifiable(list);
      _targetsState = ExerciseTargetsState.ready;
    } on Object catch (e) {
      if (request != _targetsRequest) return;
      _targetsError = physioErrorOf(e);
      if (_targetsState != ExerciseTargetsState.ready) {
        _targetsState = ExerciseTargetsState.error;
      }
    }
    _changed();
  }

  // -------------------------------------------------------------------------
  // Speichern
  // -------------------------------------------------------------------------

  LocalDay get _today => LocalDay.from(_session.clock());

  /// „Speichern“ bzw. „Nochmal versuchen“. `true`, wenn alles gespeichert ist.
  /// Bei Eingabefehlern kein Aufruf ([issues], [assignIssues]); wirkungslos
  /// (`false`) während eines laufenden Speicherns.
  Future<bool> save() async {
    if (isSaving) return false;
    if (_readOnly || _state != ExerciseEditState.ready) return false;

    final List<ExerciseIssue> issues = _form.issues;
    AssignPreparation? prep;
    if (!_assignment.isEmpty) {
      prep = _assignment.prepare(
        exerciseId: _form.id,
        targets: _targets,
        today: _today,
        newId: _newId,
      );
    }
    _issues = issues;
    _assignIssues = prep?.issues ?? const <AssignIssue>[];
    if (issues.isNotEmpty || _assignIssues.isNotEmpty) {
      _changed();
      return false;
    }
    // Die `item_id`s bleiben für alle Versuche mit gleichen Eingaben gleich.
    if (prep != null) _assignment = prep.assignment;
    final AssignRequest? request = prep?.request;

    final int token = ++_saveRequest;
    _saveState = ExerciseSaveState.saving;
    _exerciseError = null;
    _assignError = null;
    _assignPatientErrors = const <String, PhysioErrorKind>{};
    _imageErrors.clear();
    _changed();

    if (!await _saveExercise(token)) return false;
    if (request != null && !await _saveAssignment(token, request)) {
      return false;
    }
    if (!await _saveImages(token)) return false;

    _saveState = ExerciseSaveState.saved;
    _changed();
    return true;
  }

  bool _stale(int token) => token != _saveRequest || _disposed;

  Future<bool> _saveExercise(int token) async {
    final ExerciseRecord? base = _server;
    if (base != null && _form.sameContentAs(base)) {
      _exerciseStep = SaveStep.done;
      return true;
    }
    final String? practice = _session.profile?.practiceId;
    final String? stamp = base?.updatedAt;
    _exerciseStep = SaveStep.running;
    _changed();
    try {
      if (base != null && stamp == null) {
        throw const BackendFailure(
          FailureKind.rejected,
          sqlState: '22023',
          message: 'invalid_payload',
        );
      }
      final ExerciseRecord saved = base == null
          ? await _session.run((PhysioBackend b) {
              if (practice == null) {
                throw const BackendFailure(
                  FailureKind.auth,
                  message: 'no_session',
                );
              }
              return b.createExercise(_form, practice);
            })
          : await _session.run(
              (PhysioBackend b) => b.updateExercise(_form, stamp!),
            );
      if (_stale(token)) return false;
      _server = saved;
      // Bilder: bei einer neuen Übung gibt es noch keine; bei einer
      // geänderten gilt der Stand der Antwort.
      _serverImages = saved.images;
      _exerciseStep = SaveStep.done;
      return true;
    } on Object catch (e) {
      if (_stale(token)) return false;
      final PhysioErrorKind kind = physioErrorOf(e);
      _exerciseStep = SaveStep.failed;
      _exerciseError = kind;
      _saveState = kind == PhysioErrorKind.conflict
          ? ExerciseSaveState.conflict
          : ExerciseSaveState.failed;
      _changed();
      return false;
    }
  }

  Future<bool> _saveAssignment(int token, AssignRequest request) async {
    _assignStep = SaveStep.running;
    _changed();
    try {
      await _session.run((PhysioBackend b) => b.assignExercise(request));
      if (_stale(token)) return false;
      _assignStep = SaveStep.done;
      _assignedCount = request.assignments.length;
      // Zugewiesen ist zugewiesen: die Auswahl ist erledigt (eine erneute
      // Zuweisung wäre eine neue, mit neuen `item_id`s).
      _assignment = const ExerciseAssignment.empty();
      unawaited(loadTargets());
      return true;
    } on Object catch (e) {
      if (_stale(token)) return false;
      _assignStep = SaveStep.failed;
      _assignError = physioErrorOf(e);
      if (e is AssignFailure) {
        _assignPatientErrors = <String, PhysioErrorKind>{
          for (final AssignPatientError pe in e.patientErrors)
            pe.patientId: _kindOfAssignCode(pe.code),
        };
      }
      _saveState = ExerciseSaveState.failed;
      // Patienten und Phasen können sich geändert haben: neu laden, damit
      // ungültige Einträge erkannt werden.
      unawaited(loadTargets());
      _changed();
      return false;
    }
  }

  static PhysioErrorKind _kindOfAssignCode(String code) =>
      physioErrorKindOf(BackendFailure(FailureKind.rejected, message: code));

  Future<bool> _saveImages(int token) async {
    final ExerciseRecord? saved = _server;
    if (saved == null) return false;
    final String exerciseId = saved.id;
    final ImageChanges changes = planImageChanges(_serverImages, _form.images);
    if (changes.isEmpty) return true;
    final Map<String, ExerciseImageInfo> target = <String, ExerciseImageInfo>{
      for (final ExerciseImageInfo i in imageRowsOf(_form.images)) i.id: i,
    };
    for (final ImageDraft d in changes.toUpload) {
      _imageSteps[d.id] = SaveStep.pending;
    }
    for (final ExerciseImageInfo i in changes.toUpdate) {
      _imageSteps[i.id] = SaveStep.pending;
    }
    for (final String id in changes.toRemove) {
      _imageSteps[id] = SaveStep.pending;
    }
    _changed();
    final List<String> pendingRemoval = <String>[...changes.toRemove];
    bool allDone = true;

    void failed(String id, Object e) {
      _imageSteps[id] = SaveStep.failed;
      _imageErrors[id] = physioErrorOf(e);
      allDone = false;
    }

    // 1. Neue Bilder: Datei hochladen, dann Zeile eintragen.
    for (final ImageDraft d in changes.toUpload) {
      _imageSteps[d.id] = SaveStep.running;
      _changed();
      try {
        final ExerciseImageFiles? files = _imageFiles;
        if (files == null) {
          throw const BackendFailure(
            FailureKind.rejected,
            message: 'upload_unavailable',
          );
        }
        await _session.run((_) => files.upload(exerciseId, d));
        if (_stale(token)) return false;
        // Vier Zeilen sind das Maximum: beim Ersetzen des letzten Platzes
        // geht die alte Zeile erst jetzt, unmittelbar vor der neuen (die
        // Datei der neuen liegt dann schon im Speicher).
        if (_serverImages.length >= kExerciseMaxImages &&
            pendingRemoval.isNotEmpty) {
          final String victim = pendingRemoval.contains(d.replacesId)
              ? d.replacesId!
              : pendingRemoval.first;
          pendingRemoval.remove(victim);
          await _removeImage(exerciseId, victim, token);
          if (_stale(token)) return false;
          _imageSteps[victim] = SaveStep.done;
        }
        final ExerciseImageInfo row = target[d.id]!;
        await _session.run(
          (PhysioBackend b) => b.addExerciseImage(exerciseId, row),
        );
        if (_stale(token)) return false;
        _serverImages = <ExerciseImageInfo>[..._serverImages, row];
        _imageSteps[d.id] = SaveStep.done;
      } on Object catch (e) {
        if (_stale(token)) return false;
        failed(d.id, e);
      }
      _changed();
    }

    // 2. Lage, Reihenfolge und Beschreibung gespeicherter Bilder.
    for (final ExerciseImageInfo info in changes.toUpdate) {
      _imageSteps[info.id] = SaveStep.running;
      _changed();
      try {
        await _session.run((PhysioBackend b) => b.updateExerciseImage(info));
        if (_stale(token)) return false;
        _serverImages = <ExerciseImageInfo>[
          for (final ExerciseImageInfo s in _serverImages)
            s.id == info.id ? info : s,
        ];
        _imageSteps[info.id] = SaveStep.done;
      } on Object catch (e) {
        if (_stale(token)) return false;
        failed(info.id, e);
      }
      _changed();
    }

    // 3. Entfernte und ersetzte Bilder. Ein Bild, dessen Ersatz nicht
    // hochgeladen werden konnte, bleibt stehen (nie ohne Bild dastehen).
    final Set<String> kept = <String>{
      for (final ImageDraft d in changes.toUpload)
        if (d.replacesId != null && _imageSteps[d.id] != SaveStep.done)
          d.replacesId!,
    };
    for (final String id in pendingRemoval) {
      if (kept.contains(id)) continue;
      _imageSteps[id] = SaveStep.running;
      _changed();
      try {
        await _removeImage(exerciseId, id, token);
        if (_stale(token)) return false;
        _imageSteps[id] = SaveStep.done;
      } on Object catch (e) {
        if (_stale(token)) return false;
        failed(id, e);
      }
      _changed();
    }
    for (final String id in kept) {
      // Der Ersatz fehlt noch: Das alte Bild steht weiter, der Versuch ist
      // nicht abgeschlossen.
      _imageSteps.remove(id);
      allDone = false;
    }
    if (!allDone) {
      _saveState = ExerciseSaveState.failed;
      _changed();
    }
    return allDone;
  }

  /// Entfernt eine Bildzeile und danach die Datei. Scheitert nur das Löschen
  /// der Datei, bleibt sie ohne Zeile zurück (für Patienten unsichtbar, kostet
  /// Speicher); eine Wiederholung hat dafür keinen Anlass mehr, deshalb kein
  /// Fehler.
  Future<void> _removeImage(String exerciseId, String id, int token) async {
    await _session.run((PhysioBackend b) => b.removeExerciseImage(id));
    if (_stale(token)) return;
    _serverImages = <ExerciseImageInfo>[
      for (final ExerciseImageInfo s in _serverImages)
        if (s.id != id) s,
    ];
    final ExerciseImageFiles? files = _imageFiles;
    if (files == null) return;
    try {
      await files.remove(exerciseId, id);
    } on Object {
      // siehe oben
    }
  }

  // -------------------------------------------------------------------------
  // Sitzung
  // -------------------------------------------------------------------------

  /// Abmelden oder Kontowechsel: alles verwerfen, späte Antworten ignorieren.
  @override
  void discard() {
    _saveRequest++;
    _loadRequest++;
    _targetsRequest++;
    _server = null;
    _serverImages = const <ExerciseImageInfo>[];
    _readOnly = false;
    _form = ExerciseForm.initial(newId: _newId);
    _assignment = const ExerciseAssignment.empty();
    _targets = const <AssignTarget>[];
    _targetsState = ExerciseTargetsState.initial;
    _targetsError = null;
    _resetProgress();
    _state = ExerciseEditState.ready;
    _loadError = null;
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _saveRequest++;
    _loadRequest++;
    _targetsRequest++;
    _session.unregister(this);
    super.dispose();
  }
}

enum ExerciseTargetsState { initial, loading, ready, error }
