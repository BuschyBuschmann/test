// Der eine langlebige Zustandshalter (Plan 5): hält den unveränderlichen
// `AppState`, ruft die reine Logik und schreibt über den `StateStore`.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/data_eraser.dart';
import '../data/state_store.dart';
import '../logic/account.dart' as account_logic;
import '../logic/app_state.dart';
import '../logic/clock.dart';
import '../logic/day_program.dart' as program;
import '../logic/day_rollover.dart' as rollover_logic;
import '../logic/framework.dart' show Plan;
import '../logic/injury_type.dart';
import '../logic/json_support.dart' show UnreadableDataException;
import '../logic/manny_context.dart';
import '../logic/manny_look.dart';
import '../logic/manny_occasions.dart' as occasions;
import '../logic/manny_text_source.dart';
import '../logic/placeholder_pools.dart';
import '../logic/plan_training.dart' as plan_training;
import '../logic/profile.dart' as profile_logic;
import '../logic/streak.dart' show StreakState;
import '../logic/training.dart' as training_logic;
import '../logic/undo.dart' as undo_logic;
import 'transient_ui.dart';

export '../logic/manny_occasions.dart' show BubbleDecision, MannyOccasion;
export '../logic/undo.dart' show RemovalToken, TrainingSnapshot;

enum LoadStatus { loading, ready, error }

/// Hinweis, der nach dem Neustart des Onboardings einmal gezeigt wird.
enum StartNotice {
  none,

  /// Nach „Alles löschen“ (Snackbar „Alle Daten sind gelöscht.“).
  deleted,

  /// Nach „Alles löschen“ ohne Bestätigung des Servers: nur das Gerät ist
  /// aufgeräumt. Keine Snackbar; der Code-Start zeigt den neutralen Hinweis
  /// (`BindingLostNotice.deletionUnconfirmed`).
  deviceDetached,

  /// Nach unlesbaren Daten (N-12, A-34).
  unreadable,
}

/// Ergebnis der Tageswechsel-Prüfung. Bei `changed`: Snackbar, Heute-Routen
/// schließen, Undo beenden – das tut die UI (Plan 4.6).
class DayChangeResult {
  const DayChangeResult(this.changed);

  static const DayChangeResult none = DayChangeResult(false);

  final bool changed;
}

class TrainingResult {
  const TrainingResult({
    required this.applied,
    required this.snapshot,
    required this.dayChanged,
  });

  /// `true`, wenn ein Training eingetragen wurde (auch über Mitternacht, dort
  /// ohne [snapshot]); `false`, wenn der Eintrag abgelehnt wurde (falscher
  /// Tag, schon erledigt).
  final bool applied;

  /// Schnappschuss für „Rückgängig“; `null`, wenn nichts eingetragen wurde
  /// oder der Eintrag über Mitternacht ging (dort gibt es kein Fenster).
  final undo_logic.TrainingSnapshot? snapshot;
  final bool dayChanged;
}

class RemoveResult {
  const RemoveResult({required this.token, required this.dayChanged});

  final undo_logic.RemovalToken? token;
  final bool dayChanged;
}

class UndoResult {
  const UndoResult({required this.applied, required this.dayChanged});

  /// `false`: nach einem Tageswechsel abgelehnt bzw. nichts zu tun.
  final bool applied;
  final bool dayChanged;
}

class ProfileUpdateResult {
  const ProfileUpdateResult({
    required this.saved,
    required this.nameChanged,
    required this.pathRecomputed,
    required this.dayChanged,
  });

  /// `false`, wenn der Entwurf nicht speicherbar war (`canSave`).
  final bool saved;
  final bool nameChanged;
  final bool pathRecomputed;
  final bool dayChanged;
}

/// Ergebnis eines Abhak-Schritts im Backend-Modus ([AppController.checkPlanItem],
/// [AppController.uncheckPlanItem], [AppController.finishToday]).
class PlanStepResult {
  const PlanStepResult({
    required this.applied,
    required this.dayChanged,
    this.itemId,
  });

  static const PlanStepResult none = PlanStepResult(
    applied: false,
    dayChanged: false,
  );

  /// `true`, wenn der Schritt am Tag des Programms wirkte (dann folgt der
  /// Schreibweg der Sitzung); `false` bei Wirkungslosigkeit.
  final bool applied;
  final bool dayChanged;

  /// Tauschen: die danach gezeigte Position ([AppController.swapPlanItem]).
  final String? itemId;
}

class PathVisit {
  const PathVisit({required this.bubble, required this.dayChange});

  final occasions.BubbleDecision? bubble;
  final DayChangeResult dayChange;
}

/// Fehler des Lösch-Hooks ([AppController.deleteAll] im Backend-Modus).
abstract interface class DeletionHookFailure implements Exception {
  /// `true`: die Daten gelten nicht mehr (Konto im Backend gelöscht, nur das
  /// lokale Aufräumen fehlt). Der Controller zeigt den alten Zustand nicht
  /// mehr und schreibt ihn nicht zurück (Plan 8.10).
  bool get dataGone;
}

class AppController extends ChangeNotifier {
  AppController({
    required this._clock,
    required this._store,
    required this._mannyText,
    required List<DataEraser> erasers,
    TransientUi? transient,
    this._backendDeletion,
  }) : _erasers = List<DataEraser>.unmodifiable(erasers),
       _ownsTransient = transient == null,
       _transient = transient ?? TransientUi() {
    _state = AppState.initial(today);
  }

  final Clock _clock;
  final StateStore _store;
  final MannyTextSource _mannyText;
  final List<DataEraser> _erasers;

  /// „Alles löschen“ mit Backend (Plan 8.10): ersetzt die Löscher-Liste
  /// ([_eraseAll]) in [deleteAll]; die Sitzungsschicht führt Backend und alle
  /// lokalen Löscher aus und wirft, wenn die Löschung nicht vollständig war.
  /// `null` im Demo-Modus.
  /// `false`: das Gerät ist aufgeräumt, die Löschung im Backend aber nicht
  /// bestätigt ([StartNotice.deviceDetached]).
  final Future<bool> Function()? _backendDeletion;
  final TransientUi _transient;
  final bool _ownsTransient;

  late AppState _state;
  LoadStatus _loadStatus = LoadStatus.loading;
  StartNotice _startNotice = StartNotice.none;
  bool _deleting = false;

  /// Das Konto ist gelöscht, das lokale Aufräumen steht aus
  /// ([DeletionHookFailure.dataGone]): Schreiben gesperrt, bis eine Löschung
  /// abgeschlossen ist ([completeDeletion]) oder neu geladen wurde ([load]).
  bool _dataGone = false;
  Future<void>? _deleteFuture;
  AppState? _stateAfterDelete;
  Future<void> _writeChain = Future<void>.value();
  int _customSeq = 0;

  AppState get state => _state;
  LoadStatus get loadStatus => _loadStatus;
  StartNotice get startNotice => _startNotice;
  TransientUi get transient => _transient;
  MannyTextSource get mannyText => _mannyText;

  /// Läuft gerade „Alles löschen“ (Schreiben gesperrt, Dialog `busy`).
  bool get isDeleting => _deleting;

  /// Das Konto ist gelöscht, das lokale Aufräumen steht aus: der Zustand ist
  /// leer, das Schreiben gesperrt. Die Oberfläche führt dann nie in den
  /// Code-Start oder in den normalen Betrieb, sondern zur Startsperre
  /// (`StartGate`), die das Aufräumen abschließt.
  bool get isDataGone => _dataGone;

  LocalDay get today => LocalDay.from(_clock());

  /// Die Uhr der App (für Anzeigen, die rechnen, z. B. Timer im Übungsdetail).
  Clock get clock => _clock;

  MannyContext get mannyContext => MannyContext.from(_state, today);

  /// Text der Blase für eine Entscheidung (aus der austauschbaren Quelle).
  String bubbleText(occasions.BubbleDecision decision) =>
      _mannyText.bubbleText(decision.occasion, mannyContext);

  /// Leerlauf der seriellen Schreibschlange (für Tests und `deleteAll`).
  Future<void> get idle => _writeChain;

  // -------------------------------------------------------------------------
  // Laden
  // -------------------------------------------------------------------------

  /// Lädt den Zustand. Unlesbare Daten (N-12): verwerfen, Onboarding Schritt
  /// 1 mit [StartNotice.unreadable]. Plattformfehler beim Lesen (oder beim
  /// Verwerfen): [LoadStatus.error], „Nochmal versuchen“ → [retryLoad].
  Future<void> load() async {
    _loadStatus = LoadStatus.loading;
    notifyListeners();
    try {
      final AppState? loaded = await _store.load();
      _state = loaded ?? AppState.initial(today);
      _startNotice = StartNotice.none;
      _dataGone = false;
      // Tageswechsel beim App-Start: still anwenden.
      final bool changed = _applyRollover().changed;
      if (changed) _enqueueWrite();
      _loadStatus = LoadStatus.ready;
    } on UnreadableDataException catch (e) {
      debugPrint('Gespeicherte Daten unlesbar, Neustart: $e');
      try {
        await _eraseAll();
        _state = AppState.initial(today);
        _startNotice = StartNotice.unreadable;
        _loadStatus = LoadStatus.ready;
      } catch (err) {
        debugPrint('Verwerfen unlesbarer Daten fehlgeschlagen: $err');
        _loadStatus = LoadStatus.error;
      }
    } catch (e, stack) {
      // Plattformfehler oder Programmierfehler (`Error`): Daten bleiben
      // erhalten, Fehlerzustand mit „Nochmal versuchen“. Im Debug-Modus mit
      // Stacktrace sichtbar; kein assert/rethrow, damit auch Debug-Builds die
      // Fehleransicht zeigen statt abzustürzen (Release-Verhalten prüfbar).
      debugPrint('Lesefehler: $e');
      if (kDebugMode && e is Error) debugPrint('$stack');
      _loadStatus = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<void> retryLoad() => load();

  /// Der Hinweis wurde gezeigt.
  void clearStartNotice() {
    if (_startNotice == StartNotice.none) return;
    _startNotice = StartNotice.none;
    notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Tageswechsel zuerst (N-11)
  // -------------------------------------------------------------------------

  DayChangeResult _applyRollover() {
    final rollover_logic.RolloverResult r = rollover_logic.rollover(
      _state,
      today,
    );
    if (!r.changed) return DayChangeResult.none;
    _state = r.state;
    _transient.endUndoWindow();
    return const DayChangeResult(true);
  }

  /// Gemeinsamer Wrapper: Jede mutierende Methode wendet **zuerst** einen
  /// Tageswechsel an, danach wirkt [change] auf dem neuen Tag.
  DayChangeResult _mutate(AppState Function(AppState current) change) {
    final DayChangeResult dc = _applyRollover();
    _commit(change(_state), force: dc.changed);
    return dc;
  }

  void _commit(AppState next, {bool force = false}) {
    if (!force && next == _state) return;
    _state = next;
    _enqueueWrite();
    notifyListeners();
  }

  /// Wendet einen Tageswechsel an (App-Start, Resume, Tabwechsel).
  DayChangeResult checkDayChange() => _mutate((AppState s) => s);

  // -------------------------------------------------------------------------
  // Schreiben (serielle Schlange, A-4)
  // -------------------------------------------------------------------------

  void _enqueueWrite() {
    if (_deleting || _dataGone) return;
    final AppState snapshot = _state;
    _writeChain = _writeChain.then((_) async {
      if (_deleting || _dataGone) return;
      try {
        await _store.save(snapshot);
      } catch (e) {
        // Keine UI; der nächste Schreibvorgang versucht es erneut (A-4).
        debugPrint('Speichern fehlgeschlagen: $e');
      }
    });
  }

  // -------------------------------------------------------------------------
  // Onboarding
  // -------------------------------------------------------------------------

  void setName(String name) => _mutate(
    (AppState s) => s.copyWith(onboarding: s.onboarding.copyWith(name: name)),
  );

  void setStep(int step) => _mutate(
    (AppState s) => s.copyWith(
      onboarding: s.onboarding.copyWith(
        step: step.clamp(0, kLastOnboardingStep),
      ),
    ),
  );

  /// Manny-Look (Ergänzung 1, 6a/6b): wird sofort gespeichert und gilt für die
  /// ganze App; „Alles löschen“ setzt ihn auf die Vorbelegung zurück.
  void setMannyLook(MannyLook look) =>
      _mutate((AppState s) => s.copyWith(mannyLook: look));

  /// Speichert die Einwilligung (UTC-Zeitstempel, Version `prototype-0`);
  /// erneutes Bestätigen überschreibt den Zeitstempel (A-2).
  ///
  /// Im Backend-Modus gilt [version] des Einwilligungstextes
  /// (`physio_sharing-2`); der lokale Eintrag zeigt dort, dass `accept_consent`
  /// gelang (ein Neustart setzt sonst bei der Einwilligung fort).
  void acceptConsent({String version = ConsentState.kVersion}) => _mutate(
    (AppState s) => s.copyWith(
      consent: ConsentState(acceptedAt: _clock().toUtc(), version: version),
    ),
  );

  void selectInjury(InjuryType type) => _mutate(
    (AppState s) =>
        s.copyWith(onboarding: s.onboarding.copyWith(injuryType: type)),
  );

  void setInjuryOther(String text) => _mutate(
    (AppState s) =>
        s.copyWith(onboarding: s.onboarding.copyWith(injuryOther: text)),
  );

  /// Demo-Weg: bei gebundenem Konto wirkungslos (Datum kommt aus dem Plan).
  void setInjuryDate(LocalDay day) {
    if (_bound) return;
    _mutate(
      (AppState s) =>
          s.copyWith(onboarding: s.onboarding.copyWith(injuryDate: day)),
    );
  }

  /// Schließt das Onboarding ab (Begrüßung wird fällig, A-21). Fehlt Name,
  /// Verletzungstyp, Datum oder Einwilligung, passiert nichts (`false`).
  bool completeOnboarding() {
    final AppState s = _state;
    final OnboardingState o = s.onboarding;
    if (o.firstName.isEmpty ||
        o.injuryType == null ||
        o.injuryDate == null ||
        s.consent == null) {
      return false;
    }
    _mutate(
      (AppState cur) => cur.copyWith(
        onboarding: cur.onboarding.copyWith(
          completed: true,
          step: kLastOnboardingStep,
          injuryOther: cur.onboarding.injuryType == InjuryType.other
              ? cur.onboarding.injuryOther
              : '',
        ),
        manny: cur.manny.copyWith(greetingPending: true),
      ),
    );
    return true;
  }

  // -------------------------------------------------------------------------
  // Heute
  // -------------------------------------------------------------------------

  /// Zeitwahl 10/20/30; andere Werte werden ignoriert.
  DayChangeResult selectTime(int minutes) => _mutate(
    (AppState s) => kTimeChoices.contains(minutes)
        ? s.copyWith(prefs: PrefsState(timeChoice: minutes))
        : s,
  );

  /// Demo-Weg (Beispielübungen): bei gebundenem Konto wirkungslos.
  DayChangeResult swapExercise(String id) {
    if (_bound) return DayChangeResult.none;
    return _mutate(
      (AppState s) => s.copyWith(day: program.swapExercise(s.day, id)),
    );
  }

  /// Entfernt eine Übung. Mit Token: ein Rückgängig-Fenster ist offen.
  /// Demo-Weg: bei gebundenem Konto wirkungslos.
  RemoveResult removeExercise(String id) {
    if (_bound) return const RemoveResult(token: null, dayChanged: false);
    undo_logic.RemovalToken? token;
    final DayChangeResult dc = _mutate((AppState s) {
      final program.DayProgramState before = s.day;
      final program.DayProgramState after = program.removeExercise(before, id);
      if (after == before) return s;
      final int index = before.custom.indexWhere(
        (program.CustomExercise c) => c.id == id,
      );
      token = undo_logic.RemovalToken(
        day: before.dayKey,
        exerciseId: id,
        customExercise: index >= 0 ? before.custom[index] : null,
        customIndex: index < 0 ? 0 : index,
      );
      return s.copyWith(day: after);
    });
    final undo_logic.RemovalToken? result = token;
    if (result != null) _transient.startUndoWindow(RemovalUndo(result));
    return RemoveResult(token: result, dayChanged: dc.changed);
  }

  /// Nimmt „Entfernt“ zurück; nach einem Tageswechsel abgelehnt.
  /// Demo-Weg: bei gebundenem Konto wirkungslos (dort [undoRemovePlanItem]).
  UndoResult undoRemove(undo_logic.RemovalToken token) {
    if (_bound) return const UndoResult(applied: false, dayChanged: false);
    bool applied = false;
    final DayChangeResult dc = _mutate((AppState s) {
      if (token.day != s.day.dayKey) return s;
      applied = true;
      return s.copyWith(day: undo_logic.undoRemoval(s.day, token));
    });
    _transient.endUndoWindow();
    return UndoResult(applied: applied, dayChanged: dc.changed);
  }

  /// Fügt eine eigene Übung hinzu (Dialog „Eigene Übung“). Leerer Name:
  /// nichts passiert. Leere Wiederholungen/Dauer fallen auf die Vorgaben
  /// zurück (N-16). Demo-Weg: bei gebundenem Konto wirkungslos (O-15).
  DayChangeResult addCustomExercise({
    required String name,
    String reps = '',
    String minutes = '',
  }) {
    if (_bound) return DayChangeResult.none;
    return _mutate((AppState s) {
      int seq = _customSeq;
      for (final program.CustomExercise c in s.day.custom) {
        final int? n = int.tryParse(c.id.replaceFirst('custom-', ''));
        if (n != null && n > seq) seq = n;
      }
      final program.CustomExercise? e = program.CustomExercise.fromInput(
        id: 'custom-${seq + 1}',
        name: name,
        reps: reps,
        minutes: minutes,
      );
      if (e == null) return s;
      _customSeq = seq + 1;
      return s.copyWith(day: program.addCustom(s.day, e));
    });
  }

  /// „Training eintragen“ für [forDay] (der Tag, an dem das Trainings-Sheet
  /// geöffnet wurde, N-11).
  ///
  /// - `forDay` ≥ heute: erst Tageswechsel, dann Eintrag.
  /// - `forDay` < heute (Eintrag über Mitternacht): **erst** der Eintrag für
  ///   `forDay` (zählt für den Vortag), **danach** der Tageswechsel; kein
  ///   Rückgängig-Fenster, die Feier verfällt mit dem Wechsel.
  /// - Passt `forDay` nicht zum Programm des Zustands, wird nichts eingetragen
  ///   (kein Eintrag auf den falschen Tag).
  /// - Demo-Weg: bei gebundenem Konto wirkungslos (dort [checkPlanItem]).
  TrainingResult logTraining({required LocalDay forDay}) {
    if (_bound) {
      return const TrainingResult(
        applied: false,
        snapshot: null,
        dayChanged: false,
      );
    }
    final LocalDay now = today;
    if (forDay.isBefore(now)) {
      final training_logic.TrainingApplied applied = training_logic
          .applyTraining(_state, forDay);
      final rollover_logic.RolloverResult r = rollover_logic.rollover(
        applied.state,
        now,
      );
      _transient.endUndoWindow();
      _commit(r.state, force: r.changed);
      return TrainingResult(
        applied: applied.snapshot != null,
        snapshot: null,
        dayChanged: r.changed,
      );
    }
    final DayChangeResult dc = _applyRollover();
    final training_logic.TrainingApplied applied = training_logic.applyTraining(
      _state,
      forDay,
    );
    _commit(applied.state, force: dc.changed);
    final undo_logic.TrainingSnapshot? snapshot = applied.snapshot;
    if (snapshot != null) _transient.startUndoWindow(TrainingUndo(snapshot));
    return TrainingResult(
      applied: snapshot != null,
      snapshot: snapshot,
      dayChanged: dc.changed,
    );
  }

  /// Rückgängig für „Training eintragen“; nach einem Tageswechsel abgelehnt.
  UndoResult undoTraining(undo_logic.TrainingSnapshot snapshot) {
    bool applied = false;
    final DayChangeResult dc = _mutate((AppState s) {
      if (snapshot.day != s.day.dayKey) return s;
      applied = true;
      return undo_logic.undoTraining(s, snapshot);
    });
    _transient.endUndoWindow();
    return UndoResult(applied: applied, dayChanged: dc.changed);
  }

  // -------------------------------------------------------------------------
  // Heute aus dem Plan (Backend-Modus, F2-4b2)
  // -------------------------------------------------------------------------

  /// Ein gebundenes Konto besteht (Backend-Modus). Der Demo-Modus hat nie ein
  /// Konto; dort sind die Plan-Wege wirkungslos, im Backend-Modus die
  /// Demo-Wege.
  bool get _bound => _state.account != null;

  /// Hakt die Plan-Position [itemId] am angezeigten Tag [forDay]
  /// (`state.day.dayKey`) ab (`plan_training.applyCheck`). [listedItemIds] und
  /// [unitToComplete] gehören zu [forDay] (die aufrufende Sitzung leitet sie
  /// ab).
  ///
  /// Reihenfolge wie bei „Training eintragen“ über Mitternacht (N-11): **erst**
  /// der Haken am angezeigten Tag (zählt für diesen Tag), **danach** der
  /// Tageswechsel. Ohne Konto (Demo) wirkungslos. Schreibsperren (Löschen,
  /// Bindung) prüft die Sitzung vor dem Aufruf (`BackendSession.canWrite`).
  PlanStepResult checkPlanItem({
    required LocalDay forDay,
    required String itemId,
    required List<String> listedItemIds,
    required String? unitToComplete,
  }) => _planStep(
    (AppState s) => plan_training.applyCheck(
      s,
      forDay: forDay,
      itemId: itemId,
      listedItemIds: listedItemIds,
      unitToComplete: unitToComplete,
    ),
  );

  /// Nimmt den Haken [itemId] am angezeigten Tag [forDay] zurück
  /// (`plan_training.applyUncheck`); Reihenfolge wie [checkPlanItem].
  PlanStepResult uncheckPlanItem({
    required LocalDay forDay,
    required String itemId,
    required List<String> listedItemIds,
  }) => _planStep(
    (AppState s) => plan_training.applyUncheck(
      s,
      forDay: forDay,
      itemId: itemId,
      listedItemIds: listedItemIds,
    ),
  );

  /// Erledigte Übung der geführten Session (Plan F2-5, Abschnitt 3): zählt
  /// für den Starttag [startDay] der Session, auch über Mitternacht (RF-3).
  ///
  /// - Programm noch am Starttag: wie [checkPlanItem] (Haken, erster Haken
  ///   zählt Streak und Einheit genau einmal, T-5), danach der Tageswechsel.
  /// - Programm schon auf einem späteren Tag (der Tageswechsel lief während
  ///   der Session): `plan_training.applyLateSessionCheck` trägt Streak und
  ///   Einheit für den Starttag nach (N-11); [streakAtStart] ist der Streak
  ///   beim Start der Session, [unitToComplete] die Einheit des Starttags.
  ///
  /// Ohne Konto (Demo) wirkungslos; das Schreibtor prüft die Sitzung vorher.
  PlanStepResult checkSessionItem({
    required LocalDay startDay,
    required String itemId,
    required List<String> listedItemIds,
    required String? unitToComplete,
    required StreakState streakAtStart,
  }) {
    if (!_bound) return PlanStepResult.none;
    if (_state.day.dayKey == startDay) {
      return checkPlanItem(
        forDay: startDay,
        itemId: itemId,
        listedItemIds: listedItemIds,
        unitToComplete: unitToComplete,
      );
    }
    return _planStep(
      (AppState s) => plan_training.applyLateSessionCheck(
        s,
        forDay: startDay,
        streakAtStart: streakAtStart,
        unitToComplete: unitToComplete,
      ),
    );
  }

  /// „Fertig für heute“ am angezeigten Tag [forDay]
  /// (`plan_training.applyFinish`); Reihenfolge wie [checkPlanItem].
  PlanStepResult finishToday({
    required LocalDay forDay,
    required List<String> listedItemIds,
  }) => _planStep(
    (AppState s) => plan_training.applyFinish(
      s,
      forDay: forDay,
      listedItemIds: listedItemIds,
    ),
  );

  /// Tauscht die gezeigte Plan-Position [itemId] am angezeigten Tag [forDay]
  /// (`plan_training.applySwap`, B2-6); Reihenfolge wie [checkPlanItem].
  /// [PlanStepResult.itemId] ist danach die gezeigte Position. Haken und
  /// Streak bleiben unberührt. Ohne Konto (Demo) wirkungslos. [pain] ist der
  /// Schmerz des heutigen Tages-Check-ups (gekürzte Liste, F2-6).
  PlanStepResult swapPlanItem({
    required Plan plan,
    required LocalDay forDay,
    required String itemId,
    int? pain,
  }) => _planStep(
    (AppState s) => plan_training.applySwap(
      s,
      plan: plan,
      forDay: forDay,
      itemId: itemId,
      pain: pain,
    ),
  );

  /// Entfernt die gezeigte Plan-Position [itemId] am angezeigten Tag
  /// [forDay] (`plan_training.applyRemove`, B2-6); Reihenfolge wie
  /// [checkPlanItem]. Mit Token ist ein Rückgängig-Fenster offen (nicht nach
  /// einem Tageswechsel). Ohne Konto (Demo) wirkungslos.
  RemoveResult removePlanItem({
    required Plan plan,
    required LocalDay forDay,
    required String itemId,
    int? pain,
  }) {
    final PlanStepResult step = _planStep(
      (AppState s) => plan_training.applyRemove(
        s,
        plan: plan,
        forDay: forDay,
        itemId: itemId,
        pain: pain,
      ),
    );
    if (!step.applied || step.dayChanged) {
      return RemoveResult(token: null, dayChanged: step.dayChanged);
    }
    final undo_logic.RemovalToken token = undo_logic.RemovalToken(
      day: forDay,
      exerciseId: itemId,
    );
    _transient.startUndoWindow(RemovalUndo(token));
    return RemoveResult(token: token, dayChanged: false);
  }

  /// Nimmt [removePlanItem] zurück; nach einem Tageswechsel abgelehnt (wie
  /// [undoRemove]: erst Tageswechsel, dann der Schritt). Ohne Konto (Demo)
  /// wirkungslos.
  UndoResult undoRemovePlanItem(undo_logic.RemovalToken token) {
    if (!_bound) return const UndoResult(applied: false, dayChanged: false);
    bool applied = false;
    final DayChangeResult dc = _mutate((AppState s) {
      final plan_training.PlanTrainingStep step = plan_training.applyUndoRemove(
        s,
        forDay: token.day,
        itemId: token.exerciseId,
      );
      applied = step.applied;
      return step.state;
    });
    _transient.endUndoWindow();
    return UndoResult(applied: applied, dayChanged: dc.changed);
  }

  /// Schritt am angezeigten Tag, danach Tageswechsel (Muster von
  /// [logTraining] über Mitternacht; [_mutate] wechselt den Tag dagegen
  /// zuerst und passt hier nicht).
  PlanStepResult _planStep(
    plan_training.PlanTrainingStep Function(AppState s) step,
  ) {
    if (!_bound) return PlanStepResult.none;
    final plan_training.PlanTrainingStep applied = step(_state);
    final rollover_logic.RolloverResult r = rollover_logic.rollover(
      applied.state,
      today,
    );
    if (r.changed) _transient.endUndoWindow();
    _commit(r.state, force: r.changed);
    return PlanStepResult(
      applied: applied.applied,
      dayChanged: r.changed,
      itemId: applied.applied ? applied.itemId : null,
    );
  }

  // -------------------------------------------------------------------------
  // Pfad und Manny
  // -------------------------------------------------------------------------

  /// Beim Sichtbarwerden des Pfads: Tageswechsel prüfen, dann die nächste
  /// Blase bzw. Feier bestimmen (nicht während des Rückgängig-Fensters).
  PathVisit onPathVisible() {
    final DayChangeResult dc = _mutate((AppState s) => s);
    return PathVisit(
      bubble: occasions.nextBubble(
        _state,
        _clock(),
        undoWindowOpen: _transient.undoWindowOpen,
      ),
      dayChange: dc,
    );
  }

  /// Die Blase des Anlasses wurde gezeigt (oder weggetippt, zählt als gezeigt).
  void markBubbleShown(occasions.MannyOccasion occasion) =>
      _mutate((AppState s) => occasions.markBubbleShown(s, occasion, today));

  /// Feier und Puls wurden gezeigt.
  void consumeCelebration() => _mutate(occasions.consumeCelebration);

  // -------------------------------------------------------------------------
  // Profil
  // -------------------------------------------------------------------------

  /// Demo-Weg (Name, Verletzung, Datum lokal): bei gebundenem Konto
  /// wirkungslos (`saved: false`); dort kommen die Angaben aus dem Plan.
  ProfileUpdateResult updateProfile(profile_logic.ProfileDraft draft) {
    if (_bound) {
      return const ProfileUpdateResult(
        saved: false,
        nameChanged: false,
        pathRecomputed: false,
        dayChanged: false,
      );
    }
    profile_logic.ProfileUpdate? update;
    final DayChangeResult dc = _mutate((AppState s) {
      if (!draft.canSave(s, today)) return s;
      update = profile_logic.applyProfile(s, draft, today);
      return update!.state;
    });
    final profile_logic.ProfileUpdate? u = update;
    return ProfileUpdateResult(
      saved: u != null,
      nameChanged: u?.nameChanged ?? false,
      pathRecomputed: u?.pathRecomputed ?? false,
      dayChanged: dc.changed,
    );
  }

  // -------------------------------------------------------------------------
  // Löschen (Plan 6.3, n4)
  // -------------------------------------------------------------------------

  Future<void> _eraseAll() async {
    for (final DataEraser e in _erasers) {
      await e.eraseAll();
    }
  }

  /// „Alles löschen“: (1) Schreiben sperren, (2) auf das Leerlaufen der
  /// Schreibschlange warten, (3) alle Löscher der Reihe nach, (4) Erfolg:
  /// Zustand zurücksetzen, Transientes verwerfen; das Schreiben bleibt gesperrt,
  /// bis die UI nach dem Neuaufbau des Onboardings [completeDeletion] ruft;
  /// (5) Fehler: Zustand unverändert, Schreiben wieder erlaubt, der Stand wird
  /// nachgeschrieben (während der Sperre verworfene Aufträge gehen nicht
  /// verloren), Fehler wird weitergereicht. (6) Fehler mit
  /// [DeletionHookFailure.dataGone] (Konto gelöscht, lokales Aufräumen
  /// unvollständig): Zustand im Speicher auf den Ausgangszustand, nichts
  /// zurückschreiben, Schreiben bleibt gesperrt; „Nochmal versuchen“ ruft
  /// [deleteAll] erneut. Der Fehler wird weitergereicht.
  ///
  /// Ein zweiter Aufruf während des Löschens erhält denselben Vorgang (gleiches
  /// Future, auch denselben Fehler); nach Erfolg ist er wirkungslos, bis
  /// [completeDeletion] gerufen wurde.
  Future<void> deleteAll() => _deleteFuture ??= _runDelete();

  Future<void> _runDelete() async {
    _deleting = true;
    final bool wasDataGone = _dataGone;
    // Ein neuer Versuch nach `dataGone`: gelingt er, gilt nichts mehr als
    // „Konto weg, Aufräumen offen“ (sonst leitete der Code-Start danach zur
    // Startsperre um und verlöre die Snackbar); scheitert er wieder mit
    // `dataGone`, wird das Merkmal unten erneut gesetzt.
    _dataGone = false;
    notifyListeners();
    bool confirmed = true;
    try {
      await _writeChain;
      final Future<bool> Function()? backend = _backendDeletion;
      if (backend == null) {
        await _eraseAll();
      } else {
        confirmed = await backend();
      }
    } catch (e) {
      _deleting = false;
      _deleteFuture = null;
      if (e is DeletionHookFailure && e.dataGone) {
        // Rückkehr zum alten Zustand ist sinnlos: nichts anzeigen, nichts
        // zurückschreiben (Review F2-4a1-R MAJOR-3).
        _dataGone = true;
        _state = AppState.initial(today);
        _transient.reset();
      } else if (wasDataGone) {
        // Abbruch vor einem Ergebnis (z. B. der Speicher ließ sich nicht
        // lesen): das Konto ist weiter gelöscht, das Aufräumen steht aus. Das
        // Merkmal und die Schreibsperre bleiben.
        _dataGone = true;
      } else {
        _enqueueWrite(); // RAM und Speicher wieder angleichen
      }
      notifyListeners();
      rethrow;
    }
    _state = AppState.initial(today);
    _stateAfterDelete = _state;
    _transient.reset();
    _startNotice = confirmed ? StartNotice.deleted : StartNotice.deviceDetached;
    notifyListeners();
  }

  /// Hebt die Schreibsperre nach erfolgreichem Löschen auf. **Vertrag:** Die
  /// UI ruft das sofort nach dem Neuaufbau des Onboardings, vor jeder Eingabe.
  /// Was bis dahin im Speicher geändert wurde, wird jetzt nachgeschrieben;
  /// ist der Zustand noch der leere Ausgangszustand, wird nichts geschrieben
  /// (der Store bleibt ohne Schlüssel, UI-51).
  void completeDeletion() {
    if (!_deleting || _deleteFuture == null) return;
    _deleting = false;
    _dataGone = false;
    _deleteFuture = null;
    if (_state != _stateAfterDelete) _enqueueWrite();
    _stateAfterDelete = null;
    notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Konto (Plan 8.1, 8.2)
  // -------------------------------------------------------------------------

  /// Nach dem Einlösen eines Codes (Plan 8.1, B-9): der lokale Fortschritt
  /// startet neu, der lokale Manny-Look bleibt bzw. wird bei [adoptedLook]
  /// durch den Wert des Kontos ersetzt (Neubindung, O-44).
  void applyBinding(AccountState account, {MannyLook? adoptedLook}) {
    if (_deleting) return;
    _transient.reset();
    _commit(
      account_logic.stateAfterBinding(
        old: _state,
        account: account,
        today: today,
        adoptedLook: adoptedLook,
      ),
      force: true,
    );
  }

  /// Die Bindung besteht nicht mehr (`access_deleted`, Konto weg; Plan 8.2):
  /// alle lokalen Daten löschen und auf den Ausgangszustand zurück (Startbild-
  /// schirm). Wie [deleteAll] gesperrt gegen gleichzeitiges Schreiben. Schlägt
  /// ein Löscher fehl, gilt die Bindung im Speicher trotzdem als gelöst
  /// (die Daten bleiben auf dem Gerät, beim nächsten Start gilt dasselbe).
  ///
  /// Läuft gerade „Alles löschen“, wird zuerst dessen Ende abgewartet: nach
  /// Erfolg liegt der Ausgangszustand schon vor, nach einem Fehler wird hier
  /// aufgeräumt (sonst bliebe die gelöste Bindung im Speicher stehen,
  /// Review F2-4a1-R MINOR-1).
  Future<void> resetAfterBindingLost() async {
    final Future<void>? running = _deleteFuture;
    if (running != null) {
      try {
        await running;
      } on Object catch (_) {
        // Der Fehler gehört dem Aufrufer von [deleteAll].
      }
    }
    if (_deleting) return;
    _deleting = true;
    notifyListeners();
    try {
      await _writeChain;
      await _eraseAll();
    } catch (e) {
      debugPrint('Lokale Daten nach gelöster Bindung nicht gelöscht: $e');
    }
    _state = AppState.initial(today);
    _transient.reset();
    _startNotice = StartNotice.none;
    _deleting = false;
    _deleteFuture = null;
    _stateAfterDelete = null;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_ownsTransient) _transient.dispose();
    super.dispose();
  }
}
