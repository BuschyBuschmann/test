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
// Bilder (Plan F2-9, 4.4; F2-9c1): Auswahl und Aufbereitung liefert
// [ExerciseImageFiles] (Bytes des Entwurfs, aufbereitet); Hochladen, Eintragen,
// Tauschen und Löschen laufen hier über das Backend. **Hochladen:** Datei,
// dann Zeile. **Ersetzen** (jede Bildanzahl): neue Datei hochladen, dann
// `replace_exercise_image` (alte Zeile weg, neue da, eine Transaktion), dann
// die vom Server gelieferte alte Datei löschen. **Entfernen:** Zeile, dann
// Datei. Eine Datei wird nur gelöscht, wenn der Zeilen-Aufruf **eindeutig**
// gescheitert ist (Datenbankantwort mit SQLSTATE und Meldungscode,
// [isDefiniteRowFailure]); bei „unklar“ (Zeitüberschreitung, Netz, 5xx) bleibt
// sie liegen und die Wiederholung nutzt dieselben IDs. `id_in_use` löscht
// nichts und vergibt eine neue ID. Ohne [ExerciseImageFiles] scheitert ein neues
// Bild beim Speichern mit einem eigenen Schritt-Fehler, alles andere bleibt
// gespeichert.
//
// Kollegen (F2-9K1, B1): Bildänderungen erhöhen `exercises.updated_at` nicht,
// der Konfliktschutz der Übung greift also nicht. Jeder gelesene Stand der
// Zeilen läuft deshalb durch [_mergeServerImages]: entfernt wird nur ein Bild,
// das der Entwurf schon einmal zeigte ([_known]) **und** das der Nutzer
// herausgenommen hat; unbekannte Zeilen kommen in den Entwurf, gespeicherte
// Bilder ohne Zeile verlassen ihn (nie ein neuer Upload). Weicht der Entwurf
// dadurch ab, steht [imagesChangedElsewhere]. Ausgänge, die unklar sind,
// bleiben unabhängig vom Entwurf gemerkt ([_unclear], [_rowsUncertain]): vor
// dem nächsten Bildschritt werden die Zeilen gelesen.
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
import '../../logic/ids.dart';
import '../../logic/physio_error_kind.dart';
import 'physio_errors.dart';
import 'physio_session.dart';

/// Bytes der Bilder des Entwurfs (Auswahl, Aufbereitung); die Umsetzung ist
/// `StagedImageFiles`, Tests nehmen eine Attrappe.
abstract class ExerciseImageFiles {
  /// Aufbereitetes JPEG zum Hochladen (Prüfung, Verkleinern, Neukodieren).
  /// Für dieselbe ID liefert jeder Aufruf dieselben Bytes. Scheitert mit
  /// [BackendFailure] (`storage_too_large`, `storage_type`, sonst unlesbar).
  Future<Uint8List> prepared(ImageDraft draft);

  /// Das Bild bekommt eine andere ID (`id_in_use`): Bytes mitnehmen.
  void rekey(String oldId, String newId);

  /// Die Datei liegt im Speicher und hat eine Zeile: Zwischenstand freigeben.
  void uploaded(String id);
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

/// Art eines Bildschritts (für die Ursache eines Fehlers).
enum ImageStepKind {
  /// Neues oder ersetztes Bild: Datei hochladen, Zeile eintragen bzw. tauschen.
  upload,

  /// Bild entfernen.
  remove,

  /// Lage, Reihenfolge oder Beschreibung ändern.
  update,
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

  /// Bilder, deren Datei in diesem Lauf nachweislich im Speicher liegt (eine
  /// Wiederholung lädt sie nicht noch einmal hoch).
  final Set<String> _uploaded = <String>{};

  /// Laufende Uploads, die noch abgebrochen werden dürfen (vor dem Aufruf, der
  /// die Zeile anlegt oder tauscht).
  final Map<String, _UploadCancel> _cancels = <String, _UploadCancel>{};
  final Set<String> _cancelled = <String>{};

  /// Eintragen oder Tausch mit unklarem Ausgang, unabhängig vom Entwurf: neue
  /// Bild-ID → ersetzte ID (`null` beim Eintragen).
  final Map<String, String?> _unclear = <String, String?>{};

  /// Zeilen, deren Ändern oder Entfernen unklar endete: vor dem nächsten
  /// Bildschritt lesen.
  final Set<String> _rowsUncertain = <String>{};

  /// Bildzeilen, die der Entwurf schon gezeigt hat oder die aus dieser Sitzung
  /// stammen. Nur sie darf das Speichern entfernen.
  final Set<String> _known = <String>{};

  /// Ersetzte Bilder, deren Tausch erst beim Nachlesen als gebucht erkannt
  /// wurde: ihre Datei ist noch zu löschen.
  final Set<String> _leftoverFiles = <String>{};

  /// IDs, deren Datei gerade gelöscht wird, noch ankommen kann oder nicht
  /// nachweislich gelöscht ist: ein neuer Versuch bekommt eine neue ID, damit
  /// ein verspätetes Löschen nie die Datei einer gültigen Zeile trifft.
  final Set<String> _tainted = <String>{};

  bool _imagesChangedElsewhere = false;
  bool _imageRestoreFailed = false;

  /// Bytes gespeicherter Bilder (Vorschau), nach Bild-ID.
  final Map<String, Uint8List> _storedBytes = <String, Uint8List>{};
  final Set<String> _storedLoading = <String>{};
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

  /// Art des letzten Schritts je Bild-ID (bleibt über Versuche stehen).
  final Map<String, ImageStepKind> _stepKinds = <String, ImageStepKind>{};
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
  /// Die Bilder darin sind der aktuelle Stand der Zeilen.
  ExerciseRecord? get savedRecord => _server?.withImages(_serverImages);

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

  /// Art des Schritts, der bei Bild [id] zuletzt lief; ohne Angabe ein Upload.
  ImageStepKind imageStepKind(String id) =>
      _stepKinds[id] ?? ImageStepKind.upload;

  SaveStep imageStep(String id) => _imageSteps[id] ?? SaveStep.pending;

  /// Der Nutzer hat den Upload dieses Bildes abgebrochen (bis zum nächsten
  /// Versuch).
  bool imageCancelled(String id) => _cancelled.contains(id);

  /// „Hochladen abbrechen“ ist möglich: die Datei wird noch aufbereitet oder
  /// hochgeladen, die Zeile ist noch nicht angefordert.
  bool canCancelImage(String id) {
    final _UploadCancel? c = _cancels[id];
    return c != null && !c.isCancelled;
  }

  /// Bytes eines gespeicherten Bildes für die Vorschau; `null`, solange sie
  /// nicht geladen sind ([loadStoredImages]).
  Uint8List? storedImageBytes(String id) => _storedBytes[id];

  /// Ein Kollege hat inzwischen Bilder dieser Übung hinzugefügt, getauscht,
  /// geändert oder entfernt; der Entwurf zeigt den übernommenen Stand (Hinweis
  /// „Bilder wurden zwischenzeitlich geändert“). Steht bis zum nächsten
  /// Speichern, Öffnen oder [dismissImagesChanged].
  bool get imagesChangedElsewhere => _imagesChangedElsewhere;

  void dismissImagesChanged() {
    if (!_imagesChangedElsewhere) return;
    _imagesChangedElsewhere = false;
    _changed();
  }

  /// Die letzte Änderung ([update], „Rückgängig“) wollte ein Bild
  /// zurückholen, das am Server schon gelöscht ist: es wurde nicht
  /// übernommen. Gilt bis zur nächsten Änderung.
  bool get imageRestoreFailed => _imageRestoreFailed;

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
        _imagesDirty ||
        _unclear.isNotEmpty ||
        _rowsUncertain.isNotEmpty;
  }

  static List<ImageDraft> _draftsOf(
    Iterable<ExerciseImageInfo> rows,
  ) => <ImageDraft>[
    for (final ExerciseImageInfo i in sortedImages(rows)) ImageDraft.stored(i),
  ];

  /// Entwurf gegen den **normalisierten** Stand der Zeilen (Position = Index,
  /// Bild 1 = `start`): Lücken oder ein Titelbild `other` aus einem früheren
  /// Teilerfolg sind keine Eingabe. Geschrieben werden sie erst beim nächsten
  /// Speichern.
  bool get _imagesDirty => !listEquals(
    imageRowsOf(_draftsOf(_serverImages)),
    imageRowsOf(_form.images),
  );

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

  void _resetImages() {
    _uploaded.clear();
    for (final _UploadCancel c in _cancels.values) {
      c.cancel();
    }
    _cancels.clear();
    _cancelled.clear();
    _unclear.clear();
    _rowsUncertain.clear();
    _known.clear();
    _leftoverFiles.clear();
    _tainted.clear();
    _imagesChangedElsewhere = false;
    _imageRestoreFailed = false;
    _storedBytes.clear();
    _storedLoading.clear();
    _renamed.clear();
  }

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
    _resetImages();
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
      _resetImages();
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
        _known.addAll(record.images.map((ExerciseImageInfo i) => i.id));
        _readOnly = record.isCatalog;
        _form = ExerciseForm.fromRecord(record);
        _assignment = const ExerciseAssignment.empty();
        _state = ExerciseEditState.ready;
        if (!record.isCatalog) {
          unawaited(loadStoredImages());
          unawaited(_cleanupOrphans(request));
        }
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
    _imageRestoreFailed = false;
    _checkDraftImages();
    _touched();
    _changed();
  }

  /// „Rückgängig“ nach einem (Teil-)Speichern: ein gespeichertes Bild, dessen
  /// Zeile es nicht mehr gibt, kommt nicht als „gespeichert“ zurück.
  void _checkDraftImages() {
    final Set<String> rows = <String>{
      for (final ExerciseImageInfo i in _serverImages) i.id,
    };
    final List<ImageDraft> kept = <ImageDraft>[
      for (final ImageDraft d in _form.images)
        if (!d.isStored || rows.contains(d.id)) d,
    ];
    if (kept.length == _form.images.length) return;
    _form = _form.withImages(List<ImageDraft>.unmodifiable(kept));
    _imageRestoreFailed = true;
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
    _imageSteps.clear();
    _imagesChangedElsewhere = false;
    _imageRestoreFailed = false;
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
      // Bilder: der Stand der Antwort, abgeglichen mit dem Entwurf (Kollegen).
      _mergeServerImages(saved.images);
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
    final String? practice = _session.profile?.practiceId;

    // Nach einem unklaren Ausgang zuerst lesen, was am Server steht: eigene
    // Zeilen, die der Entwurf nicht mehr will, werden danach entfernt (die
    // Werte eines wiederholten Tauschs ignoriert der Server, Plan 4.4).
    if (_unclear.isNotEmpty || _rowsUncertain.isNotEmpty) {
      final Set<String> waiting = <String>{..._unclear.keys, ..._rowsUncertain};
      final Object? error = await _refreshImages(exerciseId, token);
      if (_stale(token)) return false;
      if (error != null) {
        for (final String id in waiting) {
          _imageSteps[id] = SaveStep.failed;
          _imageErrors[id] = physioErrorOf(error);
        }
        _saveState = ExerciseSaveState.failed;
        _changed();
        return false;
      }
    }
    if (practice != null) {
      for (final String id in _leftoverFiles.toList()) {
        await _removeFile(exerciseImagePath(practice, exerciseId, id));
        if (_stale(token)) return false;
        _leftoverFiles.remove(id);
      }
    }
    for (final ImageDraft d in _form.images) {
      if (!d.isStored && _tainted.contains(d.id)) _renewImageId(d.id);
    }

    final ImageChanges changes = planImageChanges(_serverImages, _form.images);
    if (changes.isEmpty) return true;
    final Map<String, ExerciseImageInfo> target = <String, ExerciseImageInfo>{
      for (final ExerciseImageInfo i in imageRowsOf(_form.images)) i.id: i,
    };
    final Set<String> serverIds = <String>{
      for (final ExerciseImageInfo i in _serverImages) i.id,
    };
    // Ein neues Bild, das ein gespeichertes ersetzt, geht über den atomaren
    // Tausch; fehlt das alte inzwischen, ist es ein gewöhnliches neues Bild.
    bool isSwap(ImageDraft d) =>
        d.replacesId != null && serverIds.contains(d.replacesId);
    final Set<String> swapped = <String>{
      for (final ImageDraft d in changes.toUpload)
        if (isSwap(d)) d.replacesId!,
    };
    final List<String> removals = <String>[
      for (final String id in changes.toRemove)
        if (!swapped.contains(id) && _known.contains(id)) id,
    ];
    final int adds = changes.toUpload
        .where((ImageDraft d) => !isSwap(d))
        .length;
    // Bei vier Bildern braucht ein neues Bild den Platz eines entfernten.
    final bool removeFirst =
        removals.isNotEmpty && serverIds.length + adds > kExerciseMaxImages;

    for (final ImageDraft d in changes.toUpload) {
      _imageSteps[d.id] = SaveStep.pending;
      _stepKinds[d.id] = ImageStepKind.upload;
    }
    for (final ExerciseImageInfo i in changes.toUpdate) {
      _imageSteps[i.id] = SaveStep.pending;
      _stepKinds[i.id] = ImageStepKind.update;
    }
    for (final String id in removals) {
      _imageSteps[id] = SaveStep.pending;
      _stepKinds[id] = ImageStepKind.remove;
    }
    for (final String id in swapped) {
      _imageSteps[id] = SaveStep.pending;
      _stepKinds[id] = ImageStepKind.upload;
    }
    _changed();
    bool allDone = true;

    void failed(String id, Object e) {
      _stepKinds.putIfAbsent(id, () => ImageStepKind.upload);
      _imageSteps[id] = SaveStep.failed;
      _imageErrors[id] = physioErrorOf(e);
      allDone = false;
    }

    Future<bool> removeAll() async {
      for (final String id in removals) {
        _imageSteps[id] = SaveStep.running;
        _changed();
        try {
          await _removeImage(exerciseId, id, practice, token);
          if (_stale(token)) return false;
          _imageSteps[id] = SaveStep.done;
        } on Object catch (e) {
          if (_stale(token)) return false;
          if (!isDefiniteRowFailure(e, requireCode: true)) {
            _rowsUncertain.add(id);
          }
          failed(id, e);
        }
        _changed();
      }
      return true;
    }

    if (removeFirst && !await removeAll()) return false;

    // 1. Neue und ersetzte Bilder: Datei hochladen, dann Zeile eintragen bzw.
    // tauschen.
    for (final ImageDraft d in changes.toUpload) {
      _imageSteps[d.id] = SaveStep.running;
      _cancelled.remove(d.id);
      _changed();
      _renamed.remove(d.id);
      try {
        final ExerciseImageFiles? files = _imageFiles;
        if (files == null || practice == null) {
          throw const BackendFailure(
            FailureKind.rejected,
            message: 'upload_unavailable',
          );
        }
        final String path = exerciseImagePath(practice, exerciseId, d.id);
        final bool uploaded = await _uploadFile(files, d, path, token);
        if (_stale(token)) {
          // Noch keine Zeile angefordert: die Datei hat keine Zeile und darf
          // weg (Seite verlassen während des Uploads). Die ID ist mit dem
          // Entwurf verworfen, ein verspätetes Löschen trifft keine Zeile.
          if (uploaded) unawaited(_removeFile(path));
          return false;
        }
        if (!uploaded) {
          _cancelled.add(d.id);
          _imageSteps[d.id] = SaveStep.failed;
          allDone = false;
          _changed();
          continue;
        }
        final ExerciseImageInfo row = target[d.id]!;
        if (isSwap(d)) {
          await _swapRow(d, row, exerciseId, practice, path, token);
        } else {
          await _addRow(d, row, exerciseId, path, token);
        }
        if (_stale(token)) return false;
        _imageSteps[d.id] = SaveStep.done;
      } on Object catch (e) {
        if (_stale(token)) return false;
        final String id = _renamed.remove(d.id) ?? d.id;
        if (id != d.id) _imageSteps.remove(d.id);
        failed(id, e);
      }
      _changed();
    }

    // 2. Entfernte Bilder (Zeile, dann Datei).
    if (!removeFirst && !await removeAll()) return false;

    // 3. Lage, Reihenfolge und Beschreibung gespeicherter Bilder, nach dem
    // Stand der Zeilen, den die Schritte oben nachgeführt haben. Hat ein
    // Kollege eine Zeile inzwischen gelöscht, ändert das Nachlesen Entwurf und
    // Positionen: dann noch einmal vergleichen.
    final Set<String> tried = <String>{};
    bool again = true;
    while (again) {
      again = false;
      for (final ExerciseImageInfo info in planImageChanges(
        _serverImages,
        _form.images,
      ).toUpdate) {
        if (tried.contains(info.id)) continue;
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
          if (e is BackendFailure && e.hasMessage('not_allowed')) {
            final Object? error = await _refreshImages(exerciseId, token);
            if (_stale(token)) return false;
            if (error == null &&
                !_serverImages.any((ExerciseImageInfo s) => s.id == info.id)) {
              _imageSteps.remove(info.id);
              _changed();
              again = true;
              break;
            }
          } else if (!isDefiniteRowFailure(e, requireCode: true)) {
            _rowsUncertain.add(info.id);
          }
          tried.add(info.id);
          failed(info.id, e);
        }
        _changed();
      }
    }

    // Ein Bild, dessen Ersatz nicht eingetragen werden konnte, bleibt stehen
    // (nie ohne Bild dastehen); der Versuch ist nicht abgeschlossen.
    for (final String id in swapped) {
      if (_imageSteps[id] == SaveStep.pending) {
        _imageSteps.remove(id);
        allDone = false;
      }
    }
    if (!allDone) {
      _saveState = ExerciseSaveState.failed;
      _changed();
    }
    return allDone;
  }

  /// Neue Bild-IDs nach `id_in_use` (alte → neue), nur für den laufenden Schritt.
  final Map<String, String> _renamed = <String, String>{};

  /// Bereitet das Bild auf und lädt die Datei hoch (`true`); `false`, wenn der
  /// Nutzer vorher abgebrochen hat. Eine vorhandene Datei gleicher ID
  /// (`storage_exists`, Antwort verloren) gilt als hochgeladen.
  Future<bool> _uploadFile(
    ExerciseImageFiles files,
    ImageDraft d,
    String path,
    int token,
  ) async {
    if (_uploaded.contains(d.id)) return true;
    final _UploadCancel cancel = _UploadCancel();
    _cancels[d.id] = cancel;
    final Completer<bool> result = Completer<bool>();
    cancel.onCancel = () {
      if (!result.isCompleted) result.complete(false);
    };
    unawaited(() async {
      try {
        final Uint8List bytes = await files.prepared(d);
        if (cancel.isCancelled) {
          _tainted.remove(d.id); // nichts gesendet
          return;
        }
        try {
          await _session.run(
            (PhysioBackend b) => b.uploadExerciseImageFile(path, bytes),
          );
        } on BackendFailure catch (e) {
          if (!e.hasMessage('storage_exists')) rethrow;
        }
        if (cancel.isCancelled) {
          // Die Datei kam nach dem Abbrechen an und hat keine Zeile: weg.
          // Ein Versuch, der vorher beginnt, nutzt eine neue ID ([_tainted]).
          await _discardFile(d.id, path);
          return;
        }
        if (!result.isCompleted) result.complete(true);
      } on Object catch (e, st) {
        if (!result.isCompleted) result.completeError(e, st);
      }
    }());
    final bool ok;
    try {
      ok = await result.future;
    } on Object {
      _cancels.remove(d.id);
      rethrow;
    }
    if (!ok) {
      _cancels.remove(d.id);
      return false;
    }
    _uploaded.add(d.id);
    return true;
  }

  /// Neue Bildzeile. Scheitert sie **eindeutig** (SQLSTATE und Meldungscode),
  /// wird die Datei gelöscht; bei „unklar“ bleibt sie liegen und die ID wird
  /// gemerkt ([_unclear]).
  Future<void> _addRow(
    ImageDraft d,
    ExerciseImageInfo row,
    String exerciseId,
    String path,
    int token,
  ) async {
    _cancels.remove(d.id); // ab hier nicht mehr abbrechbar
    try {
      await _session.run(
        (PhysioBackend b) => b.addExerciseImage(exerciseId, row),
      );
    } on Object catch (e) {
      if (_stale(token)) rethrow;
      if (!isDefiniteRowFailure(e, requireCode: true)) {
        _unclear[d.id] = null;
        rethrow;
      }
      if (_unclear.containsKey(d.id) || _refreshAfter(e)) {
        // Ein früherer Versuch kann doch gebucht sein, oder die Bilder haben
        // sich geändert: erst lesen, dann über die Datei entscheiden.
        final Object? error = await _refreshImages(exerciseId, token);
        if (_stale(token)) rethrow;
        if (_hasRow(d.id)) {
          _rowBooked(d.id);
          return;
        }
        if (error != null && _unclear.containsKey(d.id)) rethrow;
      }
      _unclear.remove(d.id);
      _uploaded.remove(d.id);
      await _discardFile(d.id, path);
      rethrow;
    }
    if (_stale(token)) return;
    _serverImages = <ExerciseImageInfo>[
      for (final ExerciseImageInfo s in _serverImages)
        if (s.id != row.id) s,
      row,
    ];
    _unclear.remove(d.id);
    _rowBooked(d.id);
  }

  /// `not_allowed` („Bild nicht mehr da“) und `image_limit` heißen meist: ein
  /// Kollege hat Bilder geändert.
  static bool _refreshAfter(Object e) =>
      e is BackendFailure &&
      (e.hasMessage('not_allowed') || e.hasMessage('image_limit'));

  bool _hasRow(String id) =>
      _serverImages.any((ExerciseImageInfo i) => i.id == id);

  /// Das Bild hat eine Zeile: Entwurf als gespeichert führen, damit ein
  /// späteres „Ersetzen“ wieder der atomare Tausch ist.
  void _rowBooked(String id) {
    _uploaded.remove(id);
    _known.add(id);
    _imageFiles?.uploaded(id);
    _form = _form.withImages(
      List<ImageDraft>.unmodifiable(<ImageDraft>[
        for (final ImageDraft d in _form.images) d.id == id ? _stored(d) : d,
      ]),
    );
  }

  static ImageDraft _stored(ImageDraft d) =>
      ImageDraft(id: d.id, kind: d.kind, altText: d.altText, isStored: true);

  /// Atomarer Tausch über `replace_exercise_image`, danach die alte Datei.
  Future<void> _swapRow(
    ImageDraft d,
    ExerciseImageInfo row,
    String exerciseId,
    String practice,
    String path,
    int token,
  ) async {
    _cancels.remove(d.id); // ab hier nicht mehr abbrechbar
    final String oldId = d.replacesId!;
    final String oldPath;
    try {
      oldPath = await _session.run(
        (PhysioBackend b) => b.replaceExerciseImage(
          oldId: oldId,
          newId: d.id,
          kind: row.kind,
          position: row.position,
          // '' löscht den Text; null würde den der alten Zeile übernehmen.
          altText: row.altText ?? '',
        ),
      );
    } on Object catch (e) {
      if (_stale(token)) rethrow;
      if (isImageIdInUse(e)) {
        // Die neue ID gehört einem anderen Bild: neue ID, neu hochladen; die
        // bisherige Datei bleibt liegen, solange nicht geklärt ist, wem die
        // ID gehört.
        _uploaded.remove(d.id);
        _unclear.remove(d.id);
        _renamed[d.id] = _renewImageId(d.id);
      } else if (isDefiniteRowFailure(e, requireCode: true)) {
        final bool wasUnclear = _unclear.containsKey(d.id);
        if (wasUnclear || _refreshAfter(e)) {
          // „Bild nicht mehr da“: Liste neu laden.
          final Object? error = await _refreshImages(exerciseId, token);
          if (_stale(token) || (error != null && wasUnclear)) rethrow;
        }
        if (!_hasRow(d.id)) {
          _unclear.remove(d.id);
          _uploaded.remove(d.id);
          await _discardFile(d.id, path);
        }
      } else {
        // Unklar (Zeitüberschreitung, Netz, 5xx): Datei behalten, vor dem
        // nächsten Versuch lesen, mit denselben IDs wiederholen.
        _unclear[d.id] = oldId;
      }
      rethrow;
    }
    if (_stale(token)) return;
    _serverImages = <ExerciseImageInfo>[
      for (final ExerciseImageInfo s in _serverImages)
        if (s.id != oldId && s.id != row.id) s,
      row,
    ];
    _rowBooked(d.id);
    _imageSteps[oldId] = SaveStep.done;
    _storedBytes.remove(oldId);
    // Die alte Datei (Pfad vom Server) räumt die App auf; Fehler zählen nicht.
    if (oldPath.startsWith('${practice.toLowerCase()}/') &&
        oldPath.endsWith('.jpg')) {
      await _removeFile(oldPath);
    }
    if (!_stale(token) && _unclear.containsKey(d.id)) {
      // Wiederholung: der erste Versuch kann noch gebucht worden sein, dann
      // gelten seine Werte. Scheitert das Lesen, bleibt die ID gemerkt.
      final Object? error = await _refreshImages(exerciseId, token);
      if (!_stale(token) && error != null) throw error;
    }
  }

  /// Gibt einem neuen Bild eine andere ID; liefert sie.
  String _renewImageId(String oldId) {
    final String id = _newId?.call() ?? newUuid();
    _form = _form.withImages(replaceImage(_form.images, oldId, id));
    _imageFiles?.rekey(oldId, id);
    return id;
  }

  /// Gleicht den Entwurf mit den gelesenen Zeilen [rows] ab (siehe Dateikopf).
  void _mergeServerImages(List<ExerciseImageInfo> rows) {
    final List<ImageDraft> before = _form.images;
    final Map<String, ExerciseImageInfo> base = <String, ExerciseImageInfo>{
      for (final ExerciseImageInfo i in _serverImages) i.id: i,
    };
    final Map<String, ExerciseImageInfo> byId = <String, ExerciseImageInfo>{
      for (final ExerciseImageInfo i in rows) i.id: i,
    };
    // Unverändert gegenüber dem bisherigen Stand: der neue gilt ganz.
    final bool untouched = _unclear.isEmpty && !_imagesDirty;
    _serverImages = List<ExerciseImageInfo>.unmodifiable(rows);
    _rowsUncertain.clear();
    if (untouched) {
      final List<ImageDraft> now = _draftsOf(rows);
      if (!listEquals(imageRowsOf(now), imageRowsOf(before))) {
        _imagesChangedElsewhere = true;
      }
      _form = _form.withImages(List<ImageDraft>.unmodifiable(now));
      _adopted(byId.keys);
      return;
    }

    // 1. Unklare Ausgänge klären: eine eigene Zeile, die der Entwurf nicht
    // mehr enthält, ist bekannt und wird damit entfernt.
    final Set<String> inDraft = <String>{
      for (final ImageDraft d in before) d.id,
    };
    final Map<String, String> bookedFor = <String, String>{};
    for (final MapEntry<String, String?> e in _unclear.entries.toList()) {
      final String? old = e.value;
      if (byId.containsKey(e.key)) {
        _unclear.remove(e.key);
        _uploaded.remove(e.key);
        _known.add(e.key);
        if (inDraft.contains(e.key)) _imageFiles?.uploaded(e.key);
        if (old != null && !byId.containsKey(old)) {
          bookedFor[old] = e.key;
          _leftoverFiles.add(old);
          _storedBytes.remove(old);
        }
      } else if (!inDraft.contains(e.key)) {
        // Keine Zeile, nicht mehr gewollt. Die Datei bleibt dem Aufräumen
        // (24 Stunden, Plan 4.4).
        _unclear.remove(e.key);
      } else {
        // Noch gewollt, aber ohne Zeile (ein Kollege kann das Bild samt Datei
        // gelöscht haben): die Datei gilt nicht mehr als hochgeladen. Der
        // erneute Upload ist durch `storage_exists` abgesichert.
        _uploaded.remove(e.key);
      }
    }

    // 2. Bilder des Entwurfs.
    final List<ImageDraft> out = <ImageDraft>[];
    for (final ImageDraft d in before) {
      final ExerciseImageInfo? row = byId[d.id];
      if (row != null) {
        // Beschreibung: vom Kollegen, wenn der Nutzer sie nicht geändert hat.
        final ExerciseImageInfo? was = base[d.id];
        final bool theirs =
            was != null &&
            normalizeAltText(was.altText) != normalizeAltText(row.altText) &&
            normalizeAltText(was.altText) == normalizeAltText(d.altText);
        if (theirs) _imagesChangedElsewhere = true;
        out.add(_stored(theirs ? d.withAltText(row.altText) : d));
      } else if (d.isStored) {
        // Der Kollege hat es entfernt oder getauscht: nie neu hochladen.
        _imagesChangedElsewhere = true;
        _storedBytes.remove(d.id);
      } else {
        final String? wanted = d.replacesId;
        // Der frühere Tausch war gebucht: dieses Bild ersetzt dessen Ergebnis.
        final String? replaces = bookedFor[wanted] ?? wanted;
        final bool there = replaces != null && byId.containsKey(replaces);
        if (replaces != null && !there) _imagesChangedElsewhere = true;
        out.add(
          ImageDraft(
            id: d.id,
            kind: d.kind,
            altText: d.altText,
            replacesId: there ? replaces : null,
          ),
        );
      }
    }

    // 3. Unbekannte Zeilen (Kollege) übernehmen, an ihrer Position.
    final Set<String> present = <String>{for (final ImageDraft d in out) d.id};
    final List<String> added = <String>[];
    for (final ExerciseImageInfo i in sortedImages(rows)) {
      if (present.contains(i.id) || _known.contains(i.id)) continue;
      out.insert(i.position.clamp(0, out.length), ImageDraft.stored(i));
      added.add(i.id);
      _imagesChangedElsewhere = true;
    }
    _form = _form.withImages(List<ImageDraft>.unmodifiable(out));
    _adopted(added);
  }

  void _adopted(Iterable<String> ids) {
    if (_known.containsAll(ids)) return;
    _known.addAll(ids);
    unawaited(loadStoredImages());
  }

  /// Liest die Bildzeilen der Übung neu; `null` bei Erfolg, sonst der Fehler.
  Future<Object?> _refreshImages(String exerciseId, int token) async {
    try {
      final ExerciseRecord? r = await _session.run(
        (PhysioBackend b) => b.loadExercise(exerciseId),
      );
      if (_stale(token)) return null;
      if (r == null) {
        return const BackendFailure(
          FailureKind.rejected,
          sqlState: '42501',
          message: 'not_allowed',
        );
      }
      _mergeServerImages(r.images);
      _changed();
      return null;
    } on Object catch (e) {
      return e;
    }
  }

  /// Entfernt eine Bildzeile und danach die Datei. Meldet das Löschen 0 Zeilen
  /// (ein Kollege war schneller), wird neu geladen statt einen Fehler zu
  /// zeigen. Scheitert nur das Löschen der Datei, bleibt sie ohne Zeile
  /// zurück (für Patienten unsichtbar, vom Aufräumen erfasst): kein Fehler.
  Future<void> _removeImage(
    String exerciseId,
    String id,
    String? practice,
    int token,
  ) async {
    final bool deleted = await _session.run(
      (PhysioBackend b) => b.removeExerciseImage(id),
    );
    if (_stale(token)) return;
    _serverImages = <ExerciseImageInfo>[
      for (final ExerciseImageInfo s in _serverImages)
        if (s.id != id) s,
    ];
    _storedBytes.remove(id);
    if (!deleted) await _refreshImages(exerciseId, token);
    if (practice != null) {
      await _discardFile(id, exerciseImagePath(practice, exerciseId, id));
    }
  }

  /// Löscht eine Datei ohne Zeile; `false`, wenn das nicht nachweislich
  /// gelang (sie ist unsichtbar und vom Aufräumen erfasst).
  Future<bool> _removeFile(String path) async {
    try {
      await _session.run((PhysioBackend b) => b.removeExerciseImageFile(path));
      return true;
    } on Object {
      return false;
    }
  }

  /// Löscht die Datei der Bild-ID [id]. Bis das Löschen nachweislich fertig
  /// ist, bleibt die ID gesperrt ([_tainted]).
  Future<void> _discardFile(String id, String path) async {
    _tainted.add(id);
    if (await _removeFile(path)) _tainted.remove(id);
  }

  // -------------------------------------------------------------------------
  // Hochladen abbrechen, Vorschau, Aufräumen
  // -------------------------------------------------------------------------

  /// „Hochladen abbrechen“: verwirft Aufbereitung und Upload dieses Bildes.
  /// Möglich, solange die Zeile noch nicht angefordert ist ([canCancelImage]).
  /// Die Datei kommt, falls sie noch ankommt, ohne Zeile an und wird gelöscht.
  void cancelImageUpload(String id) {
    final _UploadCancel? c = _cancels[id];
    if (c == null || c.isCancelled) return;
    // Bis Upload und Löschen durch sind, ist die ID gesperrt.
    _tainted.add(id);
    c.cancel();
    _changed();
  }

  /// Lädt die Bytes der gespeicherten Bilder für die Vorschau (Fehler: kein
  /// Bild, die Zeile zeigt den Rückfall).
  Future<void> loadStoredImages() async {
    final String? practice = _session.profile?.practiceId;
    final ExerciseRecord? s = _server;
    if (practice == null || s == null || _readOnly) return;
    final int request = _loadRequest;
    for (final ExerciseImageInfo i in _serverImages) {
      if (_storedBytes.containsKey(i.id) || !_storedLoading.add(i.id)) continue;
      try {
        final Uint8List bytes = await _session.run(
          (PhysioBackend b) => b.downloadExerciseImageFile(
            exerciseImagePath(practice, s.id, i.id),
          ),
        );
        if (request != _loadRequest || _disposed) return;
        _storedBytes[i.id] = bytes;
        _changed();
      } on Object {
        // Rückfall auf den Platzhalter der Zeile.
      } finally {
        _storedLoading.remove(i.id);
      }
    }
  }

  /// Entfernt Dateien ohne Zeile, die älter als 24 Stunden sind (Plan 4.4).
  /// Die Frist schützt laufende Uploads von Kollegen. Fehler bleiben still.
  Future<void> _cleanupOrphans(int request) async {
    final String? practice = _session.profile?.practiceId;
    final ExerciseRecord? s = _server;
    if (practice == null || s == null || _readOnly || s.isCatalog) return;
    try {
      final String folder = exerciseImageFolder(practice, s.id);
      final List<StoredImageFile> files = await _session.run(
        (PhysioBackend b) => b.listExerciseImageFiles(folder),
      );
      if (request != _loadRequest || _disposed) return;
      final List<String> orphans = orphanFiles(
        folder: folder,
        files: files,
        rowIds: <String>{
          for (final ExerciseImageInfo i in _serverImages) i.id,
          for (final ImageDraft d in _form.images) d.id,
          ..._uploaded,
          ..._unclear.keys,
        },
        now: _session.clock().toUtc(),
      );
      for (final String path in orphans) {
        if (request != _loadRequest || _disposed) return;
        await _removeFile(path);
      }
    } on Object {
      // wird beim nächsten Öffnen erneut versucht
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
    _resetImages();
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

/// Abbruchmarke eines laufenden Uploads.
class _UploadCancel {
  bool _cancelled = false;
  void Function()? onCancel;

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    onCancel?.call();
  }
}
