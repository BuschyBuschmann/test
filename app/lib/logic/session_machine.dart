// Geführte Session (Plan F2-5, Abschnitt 3; Ausschnitt 2, 8.5): Zustandsautomat
// ohne Flutter (KONVENTIONEN 3). Der Zustand [SessionState] ist unveränderlich
// und JSON-fähig (`curaone.session.v1`, `lib/data/session_store.dart`);
// [stepSession] bzw. [reduceSession] berechnen aus Zustand, Ereignis und
// `now` (aus `Clock`, Regel 17) den nächsten Zustand.
//
// Abschnitte: `packing` → `exercise` (Satz n von N) → `rest` → … →
// `finished` | `ended`.
//
// Zeitstempel statt Dauern: Ein laufender Abschnitt (Countdown einer
// Zeitübung, Pausen-Timer) trägt seinen Start [SessionState.segmentStartedAt]
// und die Summe seiner Unterbrechungen [SessionState.segmentPausedMs]; eine
// laufende Unterbrechung steht in [SessionState.pausedAt]. Restzeit = Dauer −
// (jetzt − Start − Unterbrechungen). Die Gesamtzeit ist die Summe der aktiven
// Spannen ([SessionState.activeMs] plus die laufende ab
// [SessionState.activeSince]); Pause und Hintergrund zählen nicht. Der
// Sekundentakt der Oberfläche (Ereignis `tick`) ist nur der Anlass zum
// Neuberechnen: Jedes Ereignis holt zuerst abgelaufene Abschnitte nach, mit dem
// genauen Ablaufzeitpunkt als Start des nächsten.
//
// Arten (E4, E5, A10): `timed`, sobald `duration_sec` gesetzt ist (auch mit
// `reps`); sonst `reps` mit Zähler; ohne beides `setsOnly`. Ein Zählsatz endet
// von Hand (`setDone`, ab einem gezählten Wert ≥ 1), ein Satz ohne Zahl mit
// `setDone`, ein Countdown startet von Hand (`startTimer`) und endet von
// selbst oder vorzeitig mit `setDone` (Brief-Ergänzung 4, freigegeben).
// „Beenden“ speichert eine angefangene Übung nicht (nur `done`/`skipped`). Nach einem Satz folgt automatisch der Pausen-Timer (`pause_sec`,
// sonst 60 s), nach dem letzten Satz einer Übung keine Pause, sondern die
// nächste Übung.
//
// Ein Ereignis, das im aktuellen Zustand nichts bewirkt (Doppeltipp, falscher
// Abschnitt, pausiert), liefert **dieselbe Instanz** zurück
// (`identical(before, after)`); daran erkennt die Sitzung, dass nichts zu
// speichern ist.
import 'dart:convert';

import 'clock.dart';
import 'exercise_duration.dart' show kDefaultPauseSec;
import 'json_support.dart';
import 'streak.dart';

/// Schema des gespeicherten Dokuments.
const int kSessionSchema = 1;

/// Ansage „noch 10 Sekunden“ (Plan 8.5).
const int kTenSecondsMs = 10000;

enum SessionPhase { packing, exercise, rest, finished, ended }

enum ExerciseKind { reps, timed, setsOnly }

enum ItemOutcome { open, done, skipped }

/// Weg zum Abschluss (F2-5c1): geführte Session oder „Fertig für heute“
/// (Checkliste, ohne Zeit; das Dokument ist dann ein abgeschlossener
/// Träger für Abschluss und Check-up, nie eine laufende Session).
enum SessionWay { guided, checklist }

/// Stand des Check-ups nach der Einheit (Plan A12): `pending` (Abschluss
/// offen), `later` („Später“ bzw. Abschluss geschlossen: Eintrag auf Heute bis
/// Tagesende), `submitted` (gespeichert und eingereiht; höchstens einer je
/// Session).
enum CheckupStage { pending, later, submitted }

/// Signale für Ton und Vibration (`session_cues.dart`).
enum SessionCue { tenSecondsLeft, timerEnd, exerciseDone }

T _enumByName<T extends Enum>(List<T> values, Object? name, String where) {
  for (final T v in values) {
    if (v.name == name) return v;
  }
  return unreadable('$where: unbekannter Wert');
}

// ---------------------------------------------------------------------------
// Übung der Session (Momentaufnahme beim Start)
// ---------------------------------------------------------------------------

/// Eine Übung der Session: die gelistete Plan-Position [itemId] mit ihren
/// Vorgaben, dazu die freigegebene leichtere Variante ([variant], E-30), falls
/// der Physio eine hinterlegt hat.
class SessionItem {
  const SessionItem({
    required this.itemId,
    required this.exerciseId,
    this.exerciseName,
    required this.sets,
    this.reps,
    this.durationSec,
    this.pauseSec = kDefaultPauseSec,
    this.weightKg,
    this.variant,
  });

  /// Aus den Vorgaben einer Plan-Position: Sätze mindestens 1, Pause des
  /// Physios oder 60 s (B-28).
  factory SessionItem.fromPlan({
    required String itemId,
    required String exerciseId,
    String? exerciseName,
    int? sets,
    int? reps,
    int? durationSec,
    int? pauseSec,
    double? weightKg,
    SessionItem? variant,
  }) => SessionItem(
    itemId: itemId,
    exerciseId: exerciseId,
    exerciseName: exerciseName,
    sets: (sets == null || sets < 1) ? 1 : sets,
    reps: (reps == null || reps < 1) ? null : reps,
    durationSec: (durationSec == null || durationSec < 1) ? null : durationSec,
    pauseSec: (pauseSec == null || pauseSec < 0) ? kDefaultPauseSec : pauseSec,
    weightKg: (weightKg == null || weightKg <= 0) ? null : weightKg,
    variant: variant,
  );

  factory SessionItem.fromJson(Json j) {
    final Json? variant = optJson(j, 'variant');
    return SessionItem(
      itemId: reqString(j, 'itemId'),
      exerciseId: reqString(j, 'exerciseId'),
      exerciseName: optStringOrNull(j, 'exerciseName'),
      sets: inRange(reqInt(j, 'sets'), 1, 1 << 20, 'sets'),
      reps: optIntOrNull(j, 'reps'),
      durationSec: optIntOrNull(j, 'durationSec'),
      pauseSec: inRange(
        optInt(j, 'pauseSec', kDefaultPauseSec),
        0,
        1 << 20,
        'pauseSec',
      ),
      weightKg: optDoubleOrNull(j, 'weightKg'),
      variant: variant == null ? null : SessionItem.fromJson(variant),
    );
  }

  /// Gelistete Plan-Position (auch, wenn die Variante läuft, E6).
  final String itemId;
  final String exerciseId;
  final String? exerciseName;
  final int sets;
  final int? reps;
  final int? durationSec;
  final int pauseSec;

  /// Gewicht der Plan-Position (nur gesetzt, wenn der Plan eines vorgibt);
  /// im Check-up erscheint „Gewicht erhöht“ nur dann (A11).
  final double? weightKg;
  final SessionItem? variant;

  ExerciseKind get kind => durationSec != null
      ? ExerciseKind.timed
      : (reps != null ? ExerciseKind.reps : ExerciseKind.setsOnly);

  Json toJson() => <String, Object?>{
    'itemId': itemId,
    'exerciseId': exerciseId,
    'exerciseName': exerciseName,
    'sets': sets,
    'reps': reps,
    'durationSec': durationSec,
    'pauseSec': pauseSec,
    if (weightKg != null) 'weightKg': weightKg,
    'variant': variant?.toJson(),
  };
}

/// Fortschritt einer Übung.
class ItemProgress {
  const ItemProgress({
    this.outcome = ItemOutcome.open,
    required this.setsTarget,
    this.setsDone = 0,
    this.repCounts = const <int>[],
    this.variantUsed = false,
    this.pain = false,
  });

  factory ItemProgress.fromJson(Json j) => ItemProgress(
    outcome: _enumByName(ItemOutcome.values, j['outcome'], 'outcome'),
    setsTarget: inRange(reqInt(j, 'setsTarget'), 1, 1 << 20, 'setsTarget'),
    setsDone: inRange(optInt(j, 'setsDone', 0), 0, 1 << 20, 'setsDone'),
    repCounts: <int>[
      for (final Object? v in (j['repCounts'] as List<Object?>?) ?? <Object?>[])
        if (v is int && v >= 0) v else unreadable('repCounts'),
    ],
    variantUsed: optBool(j, 'variantUsed', false),
    pain: optBool(j, 'pain', false),
  );

  final ItemOutcome outcome;

  /// Sätze dieser Übung (nach dem Wechsel zur Variante neu bestimmt).
  final int setsTarget;
  final int setsDone;

  /// Gezählte Wiederholungen je abgeschlossenem Zählsatz.
  final List<int> repCounts;

  /// Der Rest der Übung läuft als leichtere Variante (Schmerz melden).
  final bool variantUsed;

  /// Merker „Schmerz“ für die Vorbelegung im Check-up (A15): nur gesetzt
  /// durch „Leichtere Variante“ oder „Übung abbrechen“.
  final bool pain;

  /// Vorbelegung im Check-up (F2-5c1): Variante wegen Schmerz gewählt →
  /// Schwierigkeit „Schmerz“.
  bool get painDifficulty => pain && variantUsed;

  /// Vorbelegung im Check-up (F2-5c1): Übung wegen Schmerz abgebrochen →
  /// Grund „Schmerz“ (nur bei `skipped`, der Server nimmt `skip_reason` nur
  /// dort an).
  bool get painSkipReason => pain && outcome == ItemOutcome.skipped;

  ItemProgress copyWith({
    ItemOutcome? outcome,
    int? setsTarget,
    int? setsDone,
    List<int>? repCounts,
    bool? variantUsed,
    bool? pain,
  }) => ItemProgress(
    outcome: outcome ?? this.outcome,
    setsTarget: setsTarget ?? this.setsTarget,
    setsDone: setsDone ?? this.setsDone,
    repCounts: repCounts ?? this.repCounts,
    variantUsed: variantUsed ?? this.variantUsed,
    pain: pain ?? this.pain,
  );

  Json toJson() => <String, Object?>{
    'outcome': outcome.name,
    'setsTarget': setsTarget,
    'setsDone': setsDone,
    'repCounts': repCounts,
    'variantUsed': variantUsed,
    'pain': pain,
  };
}

// ---------------------------------------------------------------------------
// Ereignisse
// ---------------------------------------------------------------------------

enum SessionEventKind {
  /// „Los geht’s“ (Packliste → erste Übung).
  start,
  tapCount,
  undoCount,
  startTimer,
  setDone,
  skipRest,
  pause,
  resume,
  skipExercise,
  reportPain,
  acceptVariant,
  abortExercise,

  /// „Zurück“ im Sheet „Schmerz melden“ (ergänzt zur Liste des Plans).
  dismissPain,
  end,
  tick,

  /// Packliste: Material abhaken bzw. Haken entfernen ([SessionEvent.key]).
  togglePacked,

  /// Packliste: Übung an Stelle [SessionEvent.index] durch [SessionEvent.item]
  /// ersetzen (Tausch, nur im Abschnitt `packing`).
  replaceItem,
}

class SessionEvent {
  const SessionEvent._(this.kind, {this.key, this.index, this.item});

  static const SessionEvent start = SessionEvent._(SessionEventKind.start);
  static const SessionEvent tapCount = SessionEvent._(
    SessionEventKind.tapCount,
  );
  static const SessionEvent undoCount = SessionEvent._(
    SessionEventKind.undoCount,
  );
  static const SessionEvent startTimer = SessionEvent._(
    SessionEventKind.startTimer,
  );
  static const SessionEvent setDone = SessionEvent._(SessionEventKind.setDone);
  static const SessionEvent skipRest = SessionEvent._(
    SessionEventKind.skipRest,
  );
  static const SessionEvent pause = SessionEvent._(SessionEventKind.pause);
  static const SessionEvent resume = SessionEvent._(SessionEventKind.resume);
  static const SessionEvent skipExercise = SessionEvent._(
    SessionEventKind.skipExercise,
  );
  static const SessionEvent reportPain = SessionEvent._(
    SessionEventKind.reportPain,
  );
  static const SessionEvent acceptVariant = SessionEvent._(
    SessionEventKind.acceptVariant,
  );
  static const SessionEvent abortExercise = SessionEvent._(
    SessionEventKind.abortExercise,
  );
  static const SessionEvent dismissPain = SessionEvent._(
    SessionEventKind.dismissPain,
  );
  static const SessionEvent end = SessionEvent._(SessionEventKind.end);
  static const SessionEvent tick = SessionEvent._(SessionEventKind.tick);

  const SessionEvent.togglePacked(String materialKey)
    : this._(SessionEventKind.togglePacked, key: materialKey);

  const SessionEvent.replaceItem(int index, SessionItem item)
    : this._(SessionEventKind.replaceItem, index: index, item: item);

  final SessionEventKind kind;
  final String? key;
  final int? index;
  final SessionItem? item;

  @override
  String toString() => 'SessionEvent(${kind.name})';
}

// ---------------------------------------------------------------------------
// Zustand
// ---------------------------------------------------------------------------

class SessionState {
  const SessionState({
    required this.sessionId,
    required this.patientId,
    required this.startDay,
    required this.startedAt,
    required this.streakAtStart,
    required this.planId,
    this.planVersion,
    this.phaseId,
    required this.items,
    required this.progress,
    required this.phase,
    this.index = 0,
    this.count = 0,
    this.segmentStartedAt,
    this.segmentPausedMs = 0,
    this.tenSecondsCued = false,
    this.pausedAt,
    this.activeMs = 0,
    this.activeSince,
    this.painPrompt = false,
    this.pausedForPain = false,
    this.packed = const <String>[],
    this.endQueued = false,
    this.way = SessionWay.guided,
    this.unitId,
    this.checkupStage = CheckupStage.pending,
    this.checkupDay,
    required this.updatedAt,
  });

  /// Neue Session: mit Material zuerst die Packliste, ohne direkt die erste
  /// Übung (A3).
  factory SessionState.create({
    required String sessionId,
    required String patientId,
    required LocalDay startDay,
    required DateTime now,
    required StreakState streakAtStart,
    required String planId,
    int? planVersion,
    String? phaseId,
    required List<SessionItem> items,
    required bool withPacking,
  }) {
    if (items.isEmpty) throw ArgumentError.value(items, 'items', 'leer');
    final SessionState s = SessionState(
      sessionId: sessionId,
      patientId: patientId,
      startDay: startDay,
      startedAt: now.toUtc(),
      streakAtStart: streakAtStart,
      planId: planId,
      planVersion: planVersion,
      phaseId: phaseId,
      items: List<SessionItem>.unmodifiable(items),
      progress: List<ItemProgress>.unmodifiable(<ItemProgress>[
        for (final SessionItem i in items) ItemProgress(setsTarget: i.sets),
      ]),
      phase: SessionPhase.packing,
      updatedAt: now.toUtc(),
    );
    return withPacking ? s : reduceSession(s, SessionEvent.start, now);
  }

  /// Träger von Abschluss und Check-up für den Weg „Fertig für heute“
  /// (F2-5c1): ein abgeschlossenes Dokument ohne Session-Ablauf. [sessionId]
  /// ist die Checklisten-Session des Tages (die es am Server gibt),
  /// [doneItemIds] die abgehakten Positionen; Zeit gibt es nicht
  /// ([way] `checklist`, Abschluss ohne Zeit).
  factory SessionState.closedChecklist({
    required String sessionId,
    required String patientId,
    required LocalDay startDay,
    required DateTime now,
    required StreakState streak,
    required String planId,
    int? planVersion,
    String? phaseId,
    required List<SessionItem> items,
    required Set<String> doneItemIds,
    String? unitId,
    CheckupStage checkupStage = CheckupStage.pending,
    LocalDay? checkupDay,
  }) {
    if (items.isEmpty) throw ArgumentError.value(items, 'items', 'leer');
    return SessionState(
      sessionId: sessionId,
      patientId: patientId,
      startDay: startDay,
      startedAt: now.toUtc(),
      streakAtStart: streak,
      planId: planId,
      planVersion: planVersion,
      phaseId: phaseId,
      items: List<SessionItem>.unmodifiable(items),
      progress: List<ItemProgress>.unmodifiable(<ItemProgress>[
        for (final SessionItem i in items)
          doneItemIds.contains(i.itemId)
              ? ItemProgress(
                  outcome: ItemOutcome.done,
                  setsTarget: i.sets,
                  setsDone: i.sets,
                )
              : ItemProgress(setsTarget: i.sets),
      ]),
      phase: SessionPhase.finished,
      endQueued: true,
      way: SessionWay.checklist,
      unitId: unitId,
      checkupStage: checkupStage,
      checkupDay: checkupDay,
      updatedAt: now.toUtc(),
    );
  }

  /// Wirft [UnreadableDataException] bei unbrauchbarem Inhalt.
  factory SessionState.fromJson(Json j) {
    if (optInt(j, 'schema', 0) != kSessionSchema) {
      unreadable('session.schema: unbekannt');
    }
    final List<SessionItem> items = <SessionItem>[
      for (final Json i in reqJsonList(j, 'items')) SessionItem.fromJson(i),
    ];
    final List<ItemProgress> progress = <ItemProgress>[
      for (final Json p in reqJsonList(j, 'progress')) ItemProgress.fromJson(p),
    ];
    if (items.isEmpty || items.length != progress.length) {
      unreadable('session: Übungen und Fortschritt passen nicht');
    }
    final int index = inRange(
      optInt(j, 'index', 0),
      0,
      items.length - 1,
      'index',
    );
    return SessionState(
      sessionId: reqString(j, 'sessionId'),
      patientId: reqString(j, 'patientId'),
      startDay: reqDay(j, 'startDay'),
      startedAt: reqInstant(j, 'startedAt'),
      streakAtStart: StreakState.fromJson(reqJson(j, 'streakAtStart')),
      planId: reqString(j, 'planId'),
      planVersion: optIntOrNull(j, 'planVersion'),
      phaseId: optStringOrNull(j, 'phaseId'),
      items: List<SessionItem>.unmodifiable(items),
      progress: List<ItemProgress>.unmodifiable(progress),
      phase: _enumByName(SessionPhase.values, j['phase'], 'phase'),
      index: index,
      count: inRange(optInt(j, 'count', 0), 0, 1 << 20, 'count'),
      segmentStartedAt: optInstant(j, 'segmentStartedAt'),
      segmentPausedMs: inRange(
        optInt(j, 'segmentPausedMs', 0),
        0,
        1 << 40,
        'segmentPausedMs',
      ),
      tenSecondsCued: optBool(j, 'tenSecondsCued', false),
      pausedAt: optInstant(j, 'pausedAt'),
      activeMs: inRange(optInt(j, 'activeMs', 0), 0, 1 << 40, 'activeMs'),
      activeSince: optInstant(j, 'activeSince'),
      painPrompt: optBool(j, 'painPrompt', false),
      pausedForPain: optBool(j, 'pausedForPain', false),
      packed: optStringList(j, 'packed'),
      endQueued: optBool(j, 'endQueued', false),
      way: j['way'] == null
          ? SessionWay.guided
          : _enumByName(SessionWay.values, j['way'], 'way'),
      unitId: optStringOrNull(j, 'unitId'),
      checkupStage: j['checkupStage'] == null
          ? CheckupStage.pending
          : _enumByName(CheckupStage.values, j['checkupStage'], 'checkupStage'),
      checkupDay: optDay(j, 'checkupDay'),
      updatedAt: reqInstant(j, 'updatedAt'),
    );
  }

  /// Geräte-ID der Session (neue UUID je Start, A4).
  final String sessionId;

  /// Gebundener Patient beim Start (Wiederherstellung nur für denselben).
  final String patientId;

  /// Lokaler Tag des Starts: Ergebnisse und Ende-Upsert tragen ihn, auch nach
  /// Mitternacht (RF-3, Fixture `f_session_over_midnight.json`).
  final LocalDay startDay;
  final DateTime startedAt;

  /// Streak beim Start (Grundlage, um den ersten Haken nach Mitternacht für
  /// den Starttag nachzutragen, `applyLateSessionCheck`).
  final StreakState streakAtStart;

  final String planId;
  final int? planVersion;
  final String? phaseId;

  final List<SessionItem> items;
  final List<ItemProgress> progress;
  final SessionPhase phase;

  /// Aktuelle Übung.
  final int index;

  /// Zähler des laufenden Zählsatzes.
  final int count;

  /// Start des laufenden Countdowns (Zeitübung) bzw. des Pausen-Timers;
  /// `null`: kein Countdown läuft.
  final DateTime? segmentStartedAt;

  /// Summe der Unterbrechungen des laufenden Abschnitts (ohne die laufende).
  final int segmentPausedMs;

  /// Die Ansage „noch 10 Sekunden“ ist für den laufenden Countdown erfolgt.
  final bool tenSecondsCued;

  /// Pausiert seit (Pause, Hintergrund, Sheet „Schmerz melden“).
  final DateTime? pausedAt;

  /// Summe der abgeschlossenen aktiven Spannen.
  final int activeMs;

  /// Beginn der laufenden aktiven Spanne; `null` in der Packliste, pausiert
  /// und nach dem Ende.
  final DateTime? activeSince;

  /// Das Sheet „Schmerz melden“ ist offen.
  final bool painPrompt;

  /// Die Pause kam vom Sheet „Schmerz melden“ (danach geht es weiter).
  final bool pausedForPain;

  /// Abgehakte Materialien der Packliste (Schlüssel aus `packing_list.dart`).
  final List<String> packed;

  /// Der Ende-Upsert ist eingereiht (Abschluss bzw. Beenden; nie zweimal).
  final bool endQueued;

  /// Weg zum Abschluss ([SessionWay.checklist]: „Fertig für heute“, ohne Zeit).
  final SessionWay way;

  /// Einheit, die dieses Training erledigt hat (Belohnung im Abschluss);
  /// `null`, wenn unbekannt (z. B. Uhr zurückgestellt, S25).
  final String? unitId;

  /// Check-up nach der Einheit: Stand und der lokale Tag, an dem „Später“
  /// gewählt bzw. gespeichert wurde (Tagesende des Eintrags auf Heute).
  final CheckupStage checkupStage;
  final LocalDay? checkupDay;

  /// Zeitpunkt der letzten Zustandsänderung (Wiederherstellung nach einem
  /// Neustart: pausiert an dieser Stelle).
  final DateTime updatedAt;

  // --- Sicht ----------------------------------------------------------------

  bool get isPaused => pausedAt != null;

  /// Läuft noch (Packliste, Übung, Pause zwischen den Sätzen).
  bool get isActive =>
      phase != SessionPhase.finished && phase != SessionPhase.ended;

  SessionItem get currentItem => items[index];
  ItemProgress get currentProgress => progress[index];

  /// Vorgaben, nach denen die Übung [i] gerade läuft (nach „Leichtere
  /// Variante“ die der Variante).
  SessionItem targetOf(int i) {
    final SessionItem item = items[i];
    final SessionItem? v = item.variant;
    return progress[i].variantUsed && v != null ? v : item;
  }

  SessionItem get currentTarget => targetOf(index);

  /// Satz N (1-basiert) der aktuellen Übung.
  int get setNumber {
    final ItemProgress p = currentProgress;
    final int n = p.setsDone + 1;
    return n > p.setsTarget ? p.setsTarget : n;
  }

  int get doneCount =>
      progress.where((ItemProgress p) => p.outcome == ItemOutcome.done).length;

  int get skippedCount => progress
      .where((ItemProgress p) => p.outcome == ItemOutcome.skipped)
      .length;

  /// Dauer des laufenden Abschnitts in ms (Countdown bzw. Pause).
  int? get segmentDurationMs {
    if (phase == SessionPhase.rest) return currentTarget.pauseSec * 1000;
    if (phase == SessionPhase.exercise &&
        currentTarget.kind == ExerciseKind.timed) {
      return currentTarget.durationSec! * 1000;
    }
    return null;
  }

  /// Verstrichene Zeit des laufenden Abschnitts zu [now] (ohne
  /// Unterbrechungen); `null`, wenn keiner läuft.
  int? segmentElapsedMs(DateTime now) {
    final DateTime? start = segmentStartedAt;
    if (start == null) return null;
    final DateTime? paused = pausedAt;
    final DateTime until = paused != null && paused.isBefore(now)
        ? paused
        : now;
    final int e = _ms(start, until) - segmentPausedMs;
    return e < 0 ? 0 : e;
  }

  /// Restzeit des Countdowns bzw. Pausen-Timers zu [now] in ms (nie negativ);
  /// bei einer Zeitübung vor „Start“ die volle Dauer; `null` ohne Timer.
  int? remainingMs(DateTime now) {
    final int? duration = segmentDurationMs;
    if (duration == null) return null;
    final int elapsed = segmentElapsedMs(now) ?? 0;
    final int r = duration - elapsed;
    return r < 0 ? 0 : r;
  }

  /// Gesamtzeit zu [now] in ms (Summe der aktiven Spannen).
  int activeMsAt(DateTime now) {
    final DateTime? since = activeSince;
    return activeMs + (since == null ? 0 : _ms(since, now));
  }

  int activeSecondsAt(DateTime now) => activeMsAt(now) ~/ 1000;

  // --- Ändern ---------------------------------------------------------------

  SessionState copyWith({
    List<SessionItem>? items,
    List<ItemProgress>? progress,
    SessionPhase? phase,
    int? index,
    int? count,
    DateTime? segmentStartedAt,
    bool clearSegment = false,
    int? segmentPausedMs,
    bool? tenSecondsCued,
    DateTime? pausedAt,
    bool clearPausedAt = false,
    int? activeMs,
    DateTime? activeSince,
    bool clearActiveSince = false,
    bool? painPrompt,
    bool? pausedForPain,
    List<String>? packed,
    bool? endQueued,
    String? unitId,
    CheckupStage? checkupStage,
    LocalDay? checkupDay,
    bool clearCheckupDay = false,
    DateTime? updatedAt,
  }) => SessionState(
    sessionId: sessionId,
    patientId: patientId,
    startDay: startDay,
    startedAt: startedAt,
    streakAtStart: streakAtStart,
    planId: planId,
    planVersion: planVersion,
    phaseId: phaseId,
    items: items ?? this.items,
    progress: progress ?? this.progress,
    phase: phase ?? this.phase,
    index: index ?? this.index,
    count: count ?? this.count,
    segmentStartedAt: clearSegment
        ? null
        : (segmentStartedAt ?? this.segmentStartedAt),
    segmentPausedMs: clearSegment
        ? 0
        : (segmentPausedMs ?? this.segmentPausedMs),
    tenSecondsCued: clearSegment
        ? false
        : (tenSecondsCued ?? this.tenSecondsCued),
    pausedAt: clearPausedAt ? null : (pausedAt ?? this.pausedAt),
    activeMs: activeMs ?? this.activeMs,
    activeSince: clearActiveSince ? null : (activeSince ?? this.activeSince),
    painPrompt: painPrompt ?? this.painPrompt,
    pausedForPain: pausedForPain ?? this.pausedForPain,
    packed: packed ?? this.packed,
    endQueued: endQueued ?? this.endQueued,
    way: way,
    unitId: unitId ?? this.unitId,
    checkupStage: checkupStage ?? this.checkupStage,
    checkupDay: clearCheckupDay ? null : (checkupDay ?? this.checkupDay),
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Json toJson() => <String, Object?>{
    'schema': kSessionSchema,
    'sessionId': sessionId,
    'patientId': patientId,
    'startDay': startDay.toString(),
    'startedAt': startedAt.toUtc().toIso8601String(),
    'streakAtStart': streakAtStart.toJson(),
    'planId': planId,
    'planVersion': planVersion,
    'phaseId': phaseId,
    'items': <Json>[for (final SessionItem i in items) i.toJson()],
    'progress': <Json>[for (final ItemProgress p in progress) p.toJson()],
    'phase': phase.name,
    'index': index,
    'count': count,
    'segmentStartedAt': segmentStartedAt?.toUtc().toIso8601String(),
    'segmentPausedMs': segmentPausedMs,
    'tenSecondsCued': tenSecondsCued,
    'pausedAt': pausedAt?.toUtc().toIso8601String(),
    'activeMs': activeMs,
    'activeSince': activeSince?.toUtc().toIso8601String(),
    'painPrompt': painPrompt,
    'pausedForPain': pausedForPain,
    'packed': packed,
    'endQueued': endQueued,
    'way': way.name,
    'unitId': unitId,
    'checkupStage': checkupStage.name,
    'checkupDay': checkupDay?.toString(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  String toJsonString() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) =>
      other is SessionState && other.toJsonString() == toJsonString();

  @override
  int get hashCode => toJsonString().hashCode;
}

/// Millisekunden von [a] bis [b], nie negativ (Uhr zurückgestellt).
int _ms(DateTime a, DateTime b) {
  final int d = b.difference(a).inMilliseconds;
  return d < 0 ? 0 : d;
}

DateTime _later(DateTime a, DateTime b) => b.isAfter(a) ? b : a;

// ---------------------------------------------------------------------------
// Übergänge
// ---------------------------------------------------------------------------

/// Ergebnis eines Schritts: neuer Zustand und die dabei fälligen Signale.
class SessionStep {
  const SessionStep(this.state, [this.cues = const <SessionCue>[]]);

  final SessionState state;
  final List<SessionCue> cues;
}

SessionState reduceSession(SessionState s, SessionEvent e, DateTime now) =>
    stepSession(s, e, now).state;

/// Wendet [e] zu [now] an. Zuerst werden abgelaufene Abschnitte nachgeholt
/// (auch bei `tick`); bewirkt das Ereignis danach nichts, bleibt der Zustand
/// des Nachholens (ohne Nachholen: dieselbe Instanz).
SessionStep stepSession(SessionState s, SessionEvent e, DateTime now) {
  final List<SessionCue> cues = <SessionCue>[];
  final SessionState caught = _catchUp(s, now, cues);
  final SessionState? applied = _apply(caught, e, now, cues);
  final SessionState next = applied ?? caught;
  if (identical(next, s)) return SessionStep(s);
  return SessionStep(
    next.copyWith(updatedAt: _later(s.updatedAt, now.toUtc())),
    cues,
  );
}

/// Neustart der App: eine laufende Session pausiert an der Stelle ihrer
/// letzten Zustandsänderung ([SessionState.updatedAt]); die Zeit danach
/// (App beendet) zählt nicht. Schon pausiert oder nicht mehr aktiv:
/// unverändert.
SessionState restorePaused(SessionState s) {
  if (!s.isActive || s.isPaused || s.phase == SessionPhase.packing) return s;
  return reduceSession(s, SessionEvent.pause, s.updatedAt);
}

SessionState _catchUp(SessionState s, DateTime now, List<SessionCue> cues) {
  SessionState cur = s;
  // Höchstens so viele Schritte, wie es Sätze gibt (jede Runde schließt einen
  // Abschnitt ab); die Schranke schützt vor einer Endlosschleife.
  for (int guard = 0; guard < 10000; guard++) {
    final DateTime? start = cur.segmentStartedAt;
    final int? duration = cur.segmentDurationMs;
    if (!cur.isActive || start == null || duration == null) return cur;
    final int elapsed = cur.segmentElapsedMs(now)!;
    if (elapsed < duration) {
      if (cur.phase == SessionPhase.exercise &&
          !cur.tenSecondsCued &&
          duration > kTenSecondsMs &&
          duration - elapsed <= kTenSecondsMs) {
        cues.add(SessionCue.tenSecondsLeft);
        cur = cur.copyWith(tenSecondsCued: true);
      }
      return cur;
    }
    // Abgelaufen: genauer Ablaufzeitpunkt.
    final DateTime at = start.add(
      Duration(milliseconds: duration + cur.segmentPausedMs),
    );
    cues.add(SessionCue.timerEnd);
    if (cur.phase == SessionPhase.rest) {
      cur = cur.copyWith(
        phase: SessionPhase.exercise,
        count: 0,
        clearSegment: true,
      );
    } else {
      cur = _completeSet(cur, at, cues);
    }
  }
  return cur;
}

/// `null`: das Ereignis bewirkt nichts.
SessionState? _apply(
  SessionState s,
  SessionEvent e,
  DateTime now,
  List<SessionCue> cues,
) {
  final bool running =
      s.isActive && s.phase != SessionPhase.packing && !s.isPaused;
  switch (e.kind) {
    case SessionEventKind.tick:
      return null;
    case SessionEventKind.start:
      if (s.phase != SessionPhase.packing) return null;
      return s.copyWith(
        phase: SessionPhase.exercise,
        index: 0,
        count: 0,
        clearSegment: true,
        activeSince: now.toUtc(),
      );
    case SessionEventKind.togglePacked:
      final String? key = e.key;
      if (s.phase != SessionPhase.packing || key == null) return null;
      return s.copyWith(
        packed: s.packed.contains(key)
            ? <String>[
                for (final String k in s.packed)
                  if (k != key) k,
              ]
            : <String>[...s.packed, key],
      );
    case SessionEventKind.replaceItem:
      final int? i = e.index;
      final SessionItem? item = e.item;
      if (s.phase != SessionPhase.packing ||
          i == null ||
          item == null ||
          i < 0 ||
          i >= s.items.length) {
        return null;
      }
      return s.copyWith(
        items: List<SessionItem>.unmodifiable(
          <SessionItem>[...s.items]..[i] = item,
        ),
        progress: List<ItemProgress>.unmodifiable(
          <ItemProgress>[...s.progress]
            ..[i] = ItemProgress(setsTarget: item.sets),
        ),
      );
    case SessionEventKind.tapCount:
      if (!running ||
          s.phase != SessionPhase.exercise ||
          s.currentTarget.kind != ExerciseKind.reps) {
        return null;
      }
      return s.copyWith(count: s.count + 1);
    case SessionEventKind.undoCount:
      if (!running ||
          s.phase != SessionPhase.exercise ||
          s.currentTarget.kind != ExerciseKind.reps ||
          s.count == 0) {
        return null;
      }
      return s.copyWith(count: s.count - 1);
    case SessionEventKind.startTimer:
      if (!running ||
          s.phase != SessionPhase.exercise ||
          s.currentTarget.kind != ExerciseKind.timed ||
          s.segmentStartedAt != null) {
        return null;
      }
      return s.copyWith(
        segmentStartedAt: now.toUtc(),
        segmentPausedMs: 0,
        tenSecondsCued: false,
      );
    case SessionEventKind.setDone:
      if (!running || s.phase != SessionPhase.exercise) return null;
      switch (s.currentTarget.kind) {
        case ExerciseKind.reps:
          if (s.count < 1) return null; // E4: ab x ≥ 1
        case ExerciseKind.setsOnly:
          break;
        case ExerciseKind.timed:
          // Endet mit Ablauf (E5) oder vorzeitig über „Satz fertig“, solange
          // der Countdown läuft (Ergänzung 4, 2.1/UI-L4-10); vor „Start“ nicht.
          if (s.segmentStartedAt == null) return null;
      }
      return _completeSet(s, now, cues);
    case SessionEventKind.skipRest:
      if (!running || s.phase != SessionPhase.rest) return null;
      return s.copyWith(
        phase: SessionPhase.exercise,
        count: 0,
        clearSegment: true,
      );
    case SessionEventKind.pause:
      if (!s.isActive || s.phase == SessionPhase.packing || s.isPaused) {
        return null;
      }
      return _pauseAt(s, now);
    case SessionEventKind.resume:
      if (!s.isPaused || s.painPrompt) return null;
      return _resumeAt(s, now);
    case SessionEventKind.skipExercise:
      if (!running || s.painPrompt) return null;
      return _finishItem(s, ItemOutcome.skipped, now, cues);
    case SessionEventKind.reportPain:
      if (!s.isActive || s.phase == SessionPhase.packing || s.painPrompt) {
        return null;
      }
      final SessionState opened = s.copyWith(
        painPrompt: true,
        pausedForPain: !s.isPaused,
      );
      return s.isPaused ? opened : _pauseAt(opened, now);
    case SessionEventKind.dismissPain:
      if (!s.painPrompt) return null;
      return _closePain(s.copyWith(painPrompt: false), now);
    case SessionEventKind.acceptVariant:
      final SessionItem? variant = s.currentItem.variant;
      if (!s.painPrompt || variant == null || s.currentProgress.variantUsed) {
        return null;
      }
      final ItemProgress p = s.currentProgress;
      final int target = variant.sets > p.setsDone
          ? variant.sets
          : p.setsDone + 1;
      SessionState next = s.copyWith(
        painPrompt: false,
        progress: _withProgress(
          s.progress,
          s.index,
          p.copyWith(variantUsed: true, pain: true, setsTarget: target),
        ),
      );
      if (next.phase == SessionPhase.exercise) {
        next = next.copyWith(count: 0, clearSegment: true);
      }
      return _closePain(next, now);
    case SessionEventKind.abortExercise:
      if (!s.painPrompt) return null;
      final SessionState marked = s.copyWith(
        painPrompt: false,
        progress: _withProgress(
          s.progress,
          s.index,
          s.currentProgress.copyWith(pain: true),
        ),
      );
      final SessionState resumed = _closePain(marked, now);
      return _finishItem(resumed, ItemOutcome.skipped, now, cues);
    case SessionEventKind.end:
      if (!s.isActive) return null;
      return _close(s, SessionPhase.ended, now);
  }
}

List<ItemProgress> _withProgress(
  List<ItemProgress> list,
  int i,
  ItemProgress p,
) => List<ItemProgress>.unmodifiable(<ItemProgress>[...list]..[i] = p);

SessionState _pauseAt(SessionState s, DateTime now) {
  final DateTime? since = s.activeSince;
  return s.copyWith(
    pausedAt: now.toUtc(),
    activeMs: s.activeMs + (since == null ? 0 : _ms(since, now)),
    clearActiveSince: true,
  );
}

SessionState _resumeAt(SessionState s, DateTime now) {
  final DateTime paused = s.pausedAt!;
  final DateTime? seg = s.segmentStartedAt;
  final int add = seg == null ? 0 : _ms(_later(paused, seg), now);
  return s.copyWith(
    clearPausedAt: true,
    pausedForPain: false,
    segmentPausedMs: s.segmentPausedMs + add,
    activeSince: now.toUtc(),
  );
}

/// Sheet „Schmerz melden“ geschlossen: war die Pause vom Sheet, geht es
/// weiter, sonst bleibt die Session pausiert.
SessionState _closePain(SessionState s, DateTime now) =>
    s.pausedForPain && s.isPaused ? _resumeAt(s, now) : s;

/// Ein Satz der aktuellen Übung ist zu [at] fertig.
SessionState _completeSet(SessionState s, DateTime at, List<SessionCue> cues) {
  final ItemProgress p = s.currentProgress;
  final bool counted = s.currentTarget.kind == ExerciseKind.reps;
  final ItemProgress done = p.copyWith(
    setsDone: p.setsDone + 1,
    repCounts: counted ? <int>[...p.repCounts, s.count] : p.repCounts,
  );
  final SessionState withSet = s.copyWith(
    progress: _withProgress(s.progress, s.index, done),
    count: 0,
    clearSegment: true,
  );
  if (done.setsDone >= done.setsTarget) {
    return _finishItem(withSet, ItemOutcome.done, at, cues);
  }
  return withSet.copyWith(
    phase: SessionPhase.rest,
    segmentStartedAt: at.toUtc(),
    segmentPausedMs: 0,
    tenSecondsCued: false,
  );
}

/// Schließt die aktuelle Übung mit [outcome] und geht zur nächsten bzw.
/// beendet die Session (`finished`).
SessionState _finishItem(
  SessionState s,
  ItemOutcome outcome,
  DateTime at,
  List<SessionCue> cues,
) {
  if (outcome == ItemOutcome.done) cues.add(SessionCue.exerciseDone);
  final SessionState marked = s.copyWith(
    progress: _withProgress(
      s.progress,
      s.index,
      s.currentProgress.copyWith(outcome: outcome),
    ),
    count: 0,
    clearSegment: true,
  );
  final int next = s.index + 1;
  if (next >= s.items.length) {
    return _close(marked, SessionPhase.finished, at);
  }
  return marked.copyWith(phase: SessionPhase.exercise, index: next);
}

/// Ende ([SessionPhase.finished] bzw. [SessionPhase.ended]) zu [at]: die
/// aktive Spanne endet dort. Lag [at] vor einer laufenden Pause (Ablauf vor
/// der Pause nachgeholt), zählt die Zeit danach nicht.
SessionState _close(SessionState s, SessionPhase phase, DateTime at) {
  final DateTime? since = s.activeSince;
  final DateTime? paused = s.pausedAt;
  int active = s.activeMs + (since == null ? 0 : _ms(since, at));
  if (paused != null && at.isBefore(paused)) {
    active -= _ms(at, paused);
    if (active < 0) active = 0;
  }
  return s.copyWith(
    phase: phase,
    activeMs: active,
    clearActiveSince: true,
    clearPausedAt: true,
    painPrompt: false,
    pausedForPain: false,
    clearSegment: true,
    count: 0,
  );
}

// ---------------------------------------------------------------------------
// Ergebnisse
// ---------------------------------------------------------------------------

/// Ergebnis einer abgeschlossenen Übung für `exercise_results`.
class SessionResult {
  const SessionResult({
    required this.index,
    required this.itemId,
    required this.exerciseId,
    this.exerciseName,
    required this.outcome,
    required this.setsDone,
    this.repsDone,
  });

  final int index;

  /// Gelistete Position (Rücknahme auf Heute über `resultId(day, itemId)`).
  final String itemId;

  /// Ausgeführte Übung (bei der Variante deren Übung, E6).
  final String exerciseId;
  final String? exerciseName;
  final ItemOutcome outcome;
  final int setsDone;

  /// Zählübung: Mittel der gezählten Werte (gerundet); Zeitübung: Vorgabe
  /// `reps`, falls gesetzt; ohne Zahl bzw. übersprungen: `null`.
  final int? repsDone;
}

SessionResult resultOf(SessionState s, int i) {
  final ItemProgress p = s.progress[i];
  final SessionItem target = s.targetOf(i);
  int? reps;
  if (p.outcome == ItemOutcome.done) {
    if (p.repCounts.isNotEmpty) {
      final int sum = p.repCounts.fold<int>(0, (int a, int b) => a + b);
      reps = (sum / p.repCounts.length).round();
    } else if (target.kind == ExerciseKind.timed) {
      reps = target.reps;
    }
  }
  return SessionResult(
    index: i,
    itemId: s.items[i].itemId,
    exerciseId: target.exerciseId,
    exerciseName: target.exerciseName,
    outcome: p.outcome,
    setsDone: p.setsDone,
    repsDone: reps,
  );
}

/// Übungen, die zwischen [before] und [after] abgeschlossen wurden (erledigt
/// oder übersprungen), in Reihenfolge.
List<SessionResult> newResults(SessionState before, SessionState after) {
  if (before.sessionId != after.sessionId ||
      before.items.length != after.items.length) {
    return const <SessionResult>[];
  }
  return <SessionResult>[
    for (int i = 0; i < after.items.length; i++)
      if (before.progress[i].outcome == ItemOutcome.open &&
          after.progress[i].outcome != ItemOutcome.open)
        resultOf(after, i),
  ];
}
