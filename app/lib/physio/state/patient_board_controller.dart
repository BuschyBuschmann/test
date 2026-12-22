// Kacheln 2 bis 8 der Patientenübersicht (Plan F2-8, 2 „F2-8b2“; Brief
// E-V3-11, 3, 3.2 und 7). Jede Kachel lädt für sich (Laden, Daten, Fehler); der
// Fehler einer Kachel stört die anderen nicht. „Aktualisieren“ behält die alten
// Werte bis zur Antwort; scheitert es, bleiben sie als „nicht aktuell“ stehen.
//
// Rennen: Je Kachel zählt nur die Antwort des zuletzt gestarteten Ladens.
// Nach [discard] (Abmelden, Kontowechsel) und [dispose] kommt keine Antwort
// mehr an. Der Controller gehört zu **einem** Patienten.
//
// „Gesehen“ (O-11, F3): Ist Kachel 2 (Check-up **und** Meldungen) erfolgreich
// geladen, ruft der Controller einmal `mark_warnings_seen` mit genau den IDs
// der geladenen ungesehenen Meldungen auf. Die geladene Anzeige bleibt
// unverändert („neu“); ein späteres Laden zeigt sie als gesehen. Schlägt der
// Aufruf fehl, passiert nichts Sichtbares; das nächste Laden versucht es
// erneut. Danach lädt die Patientenliste neu.
//
// Aktive Verletzung: Kacheln 3 bis 6 gehören zur aktiven Verletzung, die der
// Aufrufer aus der Kopfzeile der Seite kennt (`PatientOverview.row.injuryId`)
// und an [load] übergibt. Ohne sie sind diese Kacheln leer, nicht fehlerhaft
// (A3). Die Kacheln 2, 7 und 8 gelten für den ganzen Patienten.
//
// Verletzungswechsel: Ändert sich die aktive Verletzung zwischen zwei
// [load]-Aufrufen, verwirft der Controller die Werte der Kacheln 2 bis 6
// (zurück auf „noch nicht geladen“, laufende Antworten zählen nicht). Sie
// stehen danach nie als „Nicht aktuell“ mit dem Wert der alten Verletzung da;
// Kacheln 7 und 8 bleiben wie bisher.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../logic/clock.dart';
import '../../logic/injury_history.dart';
import '../../logic/pain_series.dart';
import '../../logic/patient_board.dart';
import '../../logic/physio_error_kind.dart';
import 'board_tile.dart';
import 'physio_errors.dart';
import 'physio_session.dart';

/// Die Kacheln der Übersicht (Nummern laut Brief).
enum BoardTile {
  /// Kachel 2: Befinden und Warnzeichen.
  wellbeing,

  /// Kachel 3: Schmerz (und „Verlauf“ im Detail von Kachel 2).
  trend,

  /// Kachel 4: Training seit dem letzten Termin.
  training,

  /// Kachel 5: Übungen gut/schlecht.
  exercises,

  /// Kachel 6: Phase und nächstes Ziel.
  plan,

  /// Kachel 7: Fragen.
  questions,

  /// Kachel 8: Notizen.
  notes,
}

/// Kachel 2: jüngster Check-up und alle Meldungen (ungesehene zuerst).
class WellbeingTileData {
  const WellbeingTileData({required this.snapshot, required this.notices});

  final WellbeingSnapshot snapshot;
  final List<WarningNotice> notices;

  int get unseenCount => unseenNoticeCount(notices);

  @override
  String toString() => 'WellbeingTileData';
}

/// Kachel 4: Zählung und Trainingstage; [since] ist `null` ohne aktive
/// Verletzung.
class TrainingTileData {
  const TrainingTileData({this.since, this.days = const <TrainingDay>[]});

  final TrainingSince? since;

  /// Trainingstage ab dem Zählbeginn, neueste zuerst.
  final List<TrainingDay> days;

  @override
  String toString() => 'TrainingTileData';
}

/// Kachel 6: Plan der aktiven Verletzung; [record] ist `null` ohne Verletzung
/// oder Plan.
class PlanTileData {
  const PlanTileData({this.record});

  final InjuryRecord? record;

  @override
  String toString() => 'PlanTileData';
}

class PatientBoardController extends ChangeNotifier implements SessionBound {
  PatientBoardController(this._session, this.patientId) {
    _session.register(this);
  }

  final PhysioSession _session;
  final String patientId;

  Tile<WellbeingTileData> _wellbeing = const Tile<WellbeingTileData>.initial();
  Tile<List<CheckupDay>> _trend = const Tile<List<CheckupDay>>.initial();
  Tile<TrainingTileData> _training = const Tile<TrainingTileData>.initial();
  Tile<List<ExerciseFeedback>> _exercises =
      const Tile<List<ExerciseFeedback>>.initial();
  Tile<PlanTileData> _plan = const Tile<PlanTileData>.initial();
  Tile<List<PracticeQuestion>> _questions =
      const Tile<List<PracticeQuestion>>.initial();
  Tile<List<PracticeNote>> _notes = const Tile<List<PracticeNote>>.initial();

  final List<int> _requests = List<int>.filled(BoardTile.values.length, 0);
  String? _injuryId;
  bool _loadedOnce = false;
  bool _markSeenEnabled = true;

  /// Zeichen-IDs, die schon gesendet wurden oder gerade gesendet werden.
  final Set<String> _seenSent = <String>{};

  final Set<String> _busyQuestions = <String>{};
  final Map<String, PhysioErrorKind> _questionErrors =
      <String, PhysioErrorKind>{};

  /// Zählt [discard]: Antworten aus einer früheren Generation zählen nicht.
  int _generation = 0;
  bool _disposed = false;

  Tile<WellbeingTileData> get wellbeing => _wellbeing;
  Tile<List<CheckupDay>> get trend => _trend;
  Tile<TrainingTileData> get training => _training;
  Tile<List<ExerciseFeedback>> get exercises => _exercises;
  Tile<PlanTileData> get plan => _plan;
  Tile<List<PracticeQuestion>> get questions => _questions;
  Tile<List<PracticeNote>> get notes => _notes;

  /// Aktive Verletzung, für die zuletzt geladen wurde.
  String? get injuryId => _injuryId;

  /// Die Kacheln wurden mindestens einmal geladen.
  bool get loadedOnce => _loadedOnce;

  List<Tile<Object?>> get _all => <Tile<Object?>>[
    _wellbeing,
    _trend,
    _training,
    _exercises,
    _plan,
    _questions,
    _notes,
  ];

  /// Kein Wert und jede Kachel gescheitert („Übersicht konnte nicht geladen
  /// werden“ statt des Rasters). Ohne aktive Verletzung zählen nur die
  /// Kacheln, die wirklich laden.
  bool get allFailed => _all.every((Tile<Object?> t) => t.hasError);

  /// Mindestens eine Kachel lädt (erstes Laden oder Aktualisieren).
  bool get isLoading => _all.any((Tile<Object?> t) => t.isLoading);

  /// Mindestens eine Kachel steht im Fehler (ohne Wert).
  bool get hasFailed => _all.any((Tile<Object?> t) => t.hasError);

  /// Mindestens eine Kachel zeigt einen Wert, dessen Aktualisieren scheiterte.
  bool get hasStale => _all.any((Tile<Object?> t) => t.stale);

  /// Stand der ältesten nicht bestätigten Kachel („Nicht aktuell. Stand:
  /// 10:42“); `null`, wenn alles aktuell ist.
  DateTime? get staleSince {
    DateTime? oldest;
    for (final Tile<Object?> t in _all) {
      final DateTime? at = t.updatedAt;
      if (t.stale && at != null && (oldest == null || at.isBefore(oldest))) {
        oldest = at;
      }
    }
    return oldest;
  }

  LocalDay get _today => LocalDay.from(_session.clock());

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Laden
  // -------------------------------------------------------------------------

  /// Lädt alle Kacheln (Öffnen, „Übersicht aktualisieren“, Rückkehr aus Plan,
  /// Akte und Historie). [injuryId] ist die aktive Verletzung (`null`: keine).
  /// [markWarningsSeen] ist `false`, wenn Kachel 2 nicht angezeigt wird (z. B.
  /// Patient ohne Daten); dann wird nichts als gesehen gesetzt.
  Future<void> load({
    required String? injuryId,
    bool markWarningsSeen = true,
  }) async {
    // Wechselt die aktive Verletzung, gehören die Werte der Kacheln 2 bis 6
    // zur alten: Sie werden verworfen, nicht als „Nicht aktuell“ behalten.
    if (_loadedOnce && injuryId != _injuryId) _resetInjuryTiles();
    _loadedOnce = true;
    _injuryId = injuryId;
    _markSeenEnabled = markWarningsSeen;
    await Future.wait(<Future<void>>[
      for (final BoardTile t in BoardTile.values) _loadTile(t),
    ]);
  }

  /// Kacheln 2 bis 6 zurück auf „noch nicht geladen“; laufende Antworten
  /// zählen nicht mehr.
  void _resetInjuryTiles() {
    for (final BoardTile t in const <BoardTile>[
      BoardTile.wellbeing,
      BoardTile.trend,
      BoardTile.training,
      BoardTile.exercises,
      BoardTile.plan,
    ]) {
      _requests[t.index]++;
    }
    _wellbeing = const Tile<WellbeingTileData>.initial();
    _trend = const Tile<List<CheckupDay>>.initial();
    _training = const Tile<TrainingTileData>.initial();
    _exercises = const Tile<List<ExerciseFeedback>>.initial();
    _plan = const Tile<PlanTileData>.initial();
    _changed();
  }

  /// Lädt nur eine Kachel neu („Nochmal versuchen“ auf der Kachel, nach einer
  /// Notiz oder einer besprochenen Frage).
  Future<void> reloadTile(BoardTile tile) => _loadTile(tile);

  Future<void> _loadTile(BoardTile which) {
    switch (which) {
      case BoardTile.wellbeing:
        return _run<WellbeingTileData>(
          which,
          () => _wellbeing,
          (Tile<WellbeingTileData> t) => _wellbeing = t,
          _fetchWellbeing,
          onLoaded: _afterWellbeing,
        );
      case BoardTile.trend:
        return _run<List<CheckupDay>>(
          which,
          () => _trend,
          (Tile<List<CheckupDay>> t) => _trend = t,
          _fetchTrend,
        );
      case BoardTile.training:
        return _run<TrainingTileData>(
          which,
          () => _training,
          (Tile<TrainingTileData> t) => _training = t,
          _fetchTraining,
        );
      case BoardTile.exercises:
        return _run<List<ExerciseFeedback>>(
          which,
          () => _exercises,
          (Tile<List<ExerciseFeedback>> t) => _exercises = t,
          _fetchExercises,
        );
      case BoardTile.plan:
        return _run<PlanTileData>(
          which,
          () => _plan,
          (Tile<PlanTileData> t) => _plan = t,
          _fetchPlan,
        );
      case BoardTile.questions:
        return _run<List<PracticeQuestion>>(
          which,
          () => _questions,
          (Tile<List<PracticeQuestion>> t) => _questions = t,
          _fetchQuestions,
        );
      case BoardTile.notes:
        return _run<List<PracticeNote>>(
          which,
          () => _notes,
          (Tile<List<PracticeNote>> t) => _notes = t,
          _fetchNotes,
        );
    }
  }

  Future<void> _run<T>(
    BoardTile which,
    Tile<T> Function() get,
    void Function(Tile<T>) set,
    Future<T> Function() fetch, {
    void Function(T value)? onLoaded,
  }) async {
    final int request = ++_requests[which.index];
    set(get().begin());
    _changed();
    try {
      final T value = await fetch();
      if (request != _requests[which.index] || _disposed) return;
      set(get().succeed(value, _session.clock()));
      _changed();
      onLoaded?.call(value);
    } on Object catch (e) {
      if (request != _requests[which.index] || _disposed) return;
      set(get().fail(physioErrorOf(e)));
      _changed();
    }
  }

  Future<WellbeingTileData> _fetchWellbeing() async {
    final List<Object> parts = await Future.wait(<Future<Object>>[
      _session.run((b) => b.loadWellbeing(patientId)),
      _session.run((b) => b.loadWarningNotices(patientId)),
    ]);
    return WellbeingTileData(
      snapshot: parts[0] as WellbeingSnapshot,
      notices: orderWarningNotices(parts[1] as List<WarningNotice>),
    );
  }

  Future<List<CheckupDay>> _fetchTrend() async {
    final String? injury = _injuryId;
    if (injury == null) return const <CheckupDay>[];
    final LocalDay from = _today.addDays(1 - kPainWindowDays);
    return List<CheckupDay>.unmodifiable(
      await _session.run((b) => b.loadPainTrend(patientId, injury, from)),
    );
  }

  Future<TrainingTileData> _fetchTraining() async {
    final String? injury = _injuryId;
    if (injury == null) return const TrainingTileData();
    final TrainingSince? since = await _session.run(
      (b) => b.loadTrainingSince(patientId),
    );
    if (since == null) return const TrainingTileData();
    final List<TrainingDay> days = await _session.run(
      (b) => b.loadTrainingDays(patientId, injury, since.countedFrom),
    );
    return TrainingTileData(
      since: since,
      days: trainingDaysSince(days, since.countedFrom, _today),
    );
  }

  Future<List<ExerciseFeedback>> _fetchExercises() async {
    final String? injury = _injuryId;
    if (injury == null) return const <ExerciseFeedback>[];
    final LocalDay today = _today;
    final LocalDay from = today.addDays(1 - kExerciseFeedbackWindowDays);
    final List<ExerciseFeedback> rows = await _session.run(
      (b) => b.loadExerciseFeedback(patientId, injury, from),
    );
    return orderExerciseFeedback(exerciseFeedbackOfDays(rows, today));
  }

  Future<PlanTileData> _fetchPlan() async {
    final String? injury = _injuryId;
    if (injury == null) return const PlanTileData();
    return PlanTileData(
      record: await _session.run((b) => b.loadPlanPhases(patientId, injury)),
    );
  }

  Future<List<PracticeQuestion>> _fetchQuestions() async =>
      List<PracticeQuestion>.unmodifiable(
        await _session.run((b) => b.loadQuestions(patientId)),
      );

  Future<List<PracticeNote>> _fetchNotes() async =>
      List<PracticeNote>.unmodifiable(
        notesNewestFirst(await _session.run((b) => b.loadNotes(patientId))),
      );

  // -------------------------------------------------------------------------
  // „Gesehen“
  // -------------------------------------------------------------------------

  void _afterWellbeing(WellbeingTileData data) {
    if (!_markSeenEnabled) return;
    final List<String> ids = <String>[
      for (final String id in signIdsToMarkSeen(data.notices))
        if (!_seenSent.contains(id)) id,
    ];
    if (ids.isEmpty) return;
    _seenSent.addAll(ids);
    unawaited(_sendSeen(ids));
  }

  Future<void> _sendSeen(List<String> ids) async {
    final int generation = _generation;
    try {
      await _session.run((b) => b.markWarningsSeen(patientId, ids));
      if (_disposed || generation != _generation) return;
      // Die Liste zeigt den Marker nicht mehr (für die ganze Praxis).
      unawaited(_session.patients.load());
    } on Object {
      // Keine Meldung: der Marker bleibt, der nächste Besuch versucht es
      // erneut.
      if (generation == _generation) _seenSent.removeAll(ids);
    }
  }

  // -------------------------------------------------------------------------
  // Fragen: „besprochen“ setzen und zurücknehmen
  // -------------------------------------------------------------------------

  /// Die Frage wird gerade gespeichert (nur ihre Zeile ist gesperrt).
  bool isQuestionBusy(String questionId) => _busyQuestions.contains(questionId);

  /// Fehler des letzten Versuchs für diese Frage; die Frage bleibt in ihrer
  /// Gruppe.
  PhysioErrorKind? questionError(String questionId) =>
      _questionErrors[questionId];

  /// Setzt „besprochen“ bzw. nimmt es zurück. Die Frage wandert **erst nach
  /// der Antwort des Servers** in die andere Gruppe (Brief 4.6, Hinweis 2).
  /// `true` bei Erfolg (auch wenn sie schon im Zielzustand ist). Wirkungslos
  /// (`false`), während für diese Frage ein Aufruf läuft oder sie unbekannt ist.
  Future<bool> setQuestionDiscussed(String questionId, bool discussed) async {
    final List<PracticeQuestion>? list = _questions.value;
    if (list == null || _busyQuestions.contains(questionId)) return false;
    final int at = list.indexWhere((PracticeQuestion q) => q.id == questionId);
    if (at < 0) return false;
    if (list[at].isOpen != discussed) return true;
    final int generation = _generation;
    _busyQuestions.add(questionId);
    _questionErrors.remove(questionId);
    _changed();
    try {
      await _session.run((b) => b.setQuestionDiscussed(questionId, discussed));
      if (_disposed || generation != _generation) return false;
      _busyQuestions.remove(questionId);
      final DateTime now = _session.clock().toUtc();
      final String? me = _session.profile?.displayName;
      final List<PracticeQuestion> current =
          _questions.value ?? const <PracticeQuestion>[];
      final bool loading = _questions.isLoading;
      _questions = _questions.withValue(
        List<PracticeQuestion>.unmodifiable(<PracticeQuestion>[
          for (final PracticeQuestion q in current)
            if (q.id == questionId)
              q.withDiscussed(discussed, at: now, byName: me)
            else
              q,
        ]),
      );
      _changed();
      // Eine noch laufende ältere Antwort würde den neuen Stand überschreiben:
      // verwerfen und neu laden.
      if (loading) unawaited(_loadTile(BoardTile.questions));
      return true;
    } on Object catch (e) {
      if (_disposed || generation != _generation) return false;
      _busyQuestions.remove(questionId);
      _questionErrors[questionId] = physioErrorOf(e);
      _changed();
      return false;
    }
  }

  // -------------------------------------------------------------------------
  // Sitzung
  // -------------------------------------------------------------------------

  @override
  void discard() {
    _generation++;
    for (int i = 0; i < _requests.length; i++) {
      _requests[i]++;
    }
    _wellbeing = const Tile<WellbeingTileData>.initial();
    _trend = const Tile<List<CheckupDay>>.initial();
    _training = const Tile<TrainingTileData>.initial();
    _exercises = const Tile<List<ExerciseFeedback>>.initial();
    _plan = const Tile<PlanTileData>.initial();
    _questions = const Tile<List<PracticeQuestion>>.initial();
    _notes = const Tile<List<PracticeNote>>.initial();
    _injuryId = null;
    _loadedOnce = false;
    _seenSent.clear();
    _busyQuestions.clear();
    _questionErrors.clear();
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    for (int i = 0; i < _requests.length; i++) {
      _requests[i]++;
    }
    _session.unregister(this);
    super.dispose();
  }
}
