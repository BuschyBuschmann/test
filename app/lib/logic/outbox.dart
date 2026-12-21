// Ausgangswarteschlange (Plan 8.11, m-4): Einträge, Reihenfolge, Fehlerklassen
// und Wartezeiten. Reine Dart-Logik; Senden steht in `lib/backend/`,
// Speichern in `lib/data/outbox_store.dart`.
//
// Reihenfolge: je Gerät strikt in Einfügereihenfolge (FIFO). Ein Eintrag mit
// dauerhaftem Fehler wird verworfen und blockiert die folgenden nicht; ein
// vorübergehender Fehler beendet die Runde, damit abhängige Einträge (ein
// Ergebnis gehört zu einer Session) nie vor ihrem Vorgänger gesendet werden.
//
// Abgelehnte Session (Korrektur F2-3K, Review F2-3R BLOCKER):
// Ergebnisse (`exercise_result_insert`), deren Rückgängig
// (`exercise_result_delete`) und Session-Check-ups (`session_checkup_submit`)
// hängen an ihrer Session; ohne Session-Zeile lehnt der Server sie ab
// (Trigger `set_injury_id` → `foreign_training_session`, 42501). Würde man die
// Session verwerfen, gingen alle Ergebnisse des Tages still verloren. Deshalb:
// 1. Behebbar: `23503` bei einer Session mit `phase_id` heißt „Phase gibt es
//    nicht mehr“ (veralteter Framework-Stand). Der Eintrag wird ohne Phase
//    sofort erneut gesendet ([repairRejected]); das entspricht dem, was der
//    Server beim Löschen einer Phase selbst tut (`ON DELETE SET NULL`).
// 2. Sonst wird die Session nicht verworfen, sondern gehalten
//    ([OutboxVerdict.hold], `blockedBy` = Session-ID): Sie und alle von ihr
//    abhängigen Einträge bleiben gespeichert, werden nicht gesendet und sind
//    über [Outbox.blocked] sichtbar. Neu eingereihte abhängige Einträge werden
//    sofort blockiert, solange keine neue Session-Fassung wartet.
// 3. Klärung durch Neuaufbau: Reiht die App für dieselbe Session-ID eine neue
//    Fassung ein (aktueller Plan/Phase, z. B. beim nächsten Häkchen, siehe
//    `RecordRepository`), ersetzt sie die gehaltene. Gelingt eine Fassung,
//    werden alle blockierten Einträge der Session in ihrer ursprünglichen
//    Reihenfolge freigegeben. Eine veraltete Plan-ID (`foreign_plan`) ist so
//    behebbar; der Sender selbst kennt den aktuellen Plan nicht.
// 4. Scheitert ein Ergebnis/Check-up an fehlender Session (`23503` oder
//    `foreign_training_session`), wird es ebenso gehalten statt verworfen.
// Endgültig entfernt werden gehaltene Einträge nur durch Erfolg oder „Alles
// löschen“ (wie zurückgestellte).
//
// Frage an den Physio (F2-6b2, Nutzerentscheid zu Ergänzung 5, offene
// Entscheidung 3): Eine dauerhaft abgelehnte Frage wird nicht verworfen,
// sondern gehalten ([kHeldQuestionMarker]); sie hängt an keiner Session, wird
// nie freigegeben und verschwindet nur mit „Alles löschen“ bzw. Neubindung.
// Die übrigen Fehlerklassen bleiben unverändert (`already_submitted` beim
// Tages-Check-up = Erfolg, `invalid_local_day` = zurückgestellt).
import 'backend_failure.dart';
import 'json_support.dart';

/// Arten von Einträgen (Plan 8.11). Die Namen im Dokument sind die
/// `wire`-Texte.
enum OutboxKind {
  trainingSessionUpsert('training_session_upsert'),
  exerciseResultInsert('exercise_result_insert'),
  exerciseResultDelete('exercise_result_delete'),
  sessionCheckupSubmit('session_checkup_submit'),
  dailyCheckupSubmit('daily_checkup_submit'),
  questionSubmit('question_submit'),
  appointmentUpsert('appointment_upsert'),
  appointmentDelete('appointment_delete'),

  /// Manny-Look im Konto (O-41, L3).
  mannyLookSet('manny_look_set');

  const OutboxKind(this.wire);

  final String wire;

  static OutboxKind? fromWire(String? value) {
    for (final OutboxKind k in OutboxKind.values) {
      if (k.wire == value) return k;
    }
    return null;
  }
}

class OutboxEntry {
  const OutboxEntry({
    required this.id,
    required this.kind,
    required this.payload,
    required this.createdAt,
    this.attempts = 0,
    this.deferred = false,
    this.lastError,
    this.blockedBy,
  });

  /// Unlesbare Einträge wirft [UnreadableDataException]; der Speicher
  /// überspringt sie einzeln (ein kaputter Eintrag darf die anderen nicht
  /// mitreißen).
  factory OutboxEntry.fromJson(Json j) {
    final OutboxKind? kind = OutboxKind.fromWire(reqString(j, 'kind'));
    if (kind == null) unreadable('outbox.kind: unbekannt');
    return OutboxEntry(
      id: reqString(j, 'id'),
      kind: kind,
      payload: reqJson(j, 'payload'),
      createdAt: reqInstant(j, 'createdAt'),
      attempts: inRange(
        optInt(j, 'attempts', 0),
        0,
        1 << 30,
        'outbox.attempts',
      ),
      deferred: optBool(j, 'deferred', false),
      lastError: optStringOrNull(j, 'lastError'),
      blockedBy: optStringOrNull(j, 'blockedBy'),
    );
  }

  /// Eindeutige ID des Eintrags (nicht die der Datenbankzeile).
  final String id;
  final OutboxKind kind;

  /// Spalten bzw. Funktionsparameter, siehe die Bauer-Funktionen unten.
  final Json payload;
  final DateTime createdAt;
  final int attempts;

  /// Zurückgestellt (`invalid_local_day`): bleibt gespeichert, blockiert
  /// nichts, wird bei Start und neuer Verbindung erneut versucht.
  final bool deferred;
  final String? lastError;

  /// Gehalten, weil die Session mit dieser ID abgelehnt wurde (F2-3K): wird
  /// nicht gesendet, bis eine Fassung der Session gelingt. Bei der Session
  /// selbst ist es die eigene ID.
  final String? blockedBy;

  bool get isBlocked => blockedBy != null;

  /// Eine dauerhaft abgelehnte Frage, die bis „Alles löschen“ gehalten wird.
  bool get isHeldQuestion => blockedBy == kHeldQuestionMarker;

  /// Session-ID, wenn dies ein `training_session_upsert` ist.
  String? get upsertSessionId => kind == OutboxKind.trainingSessionUpsert
      ? payload['id'] as String?
      : null;

  /// Session-ID, an der dieser Eintrag direkt hängt (Ergebnis, Check-up).
  String? get dependsOnSessionId =>
      kind == OutboxKind.exerciseResultInsert ||
          kind == OutboxKind.sessionCheckupSubmit
      ? payload['training_session_id'] as String?
      : null;

  OutboxEntry copyWith({
    int? attempts,
    bool? deferred,
    String? lastError,
    Json? payload,
    String? blockedBy,
    bool clearBlocked = false,
  }) => OutboxEntry(
    id: id,
    kind: kind,
    payload: payload ?? this.payload,
    createdAt: createdAt,
    attempts: attempts ?? this.attempts,
    deferred: deferred ?? this.deferred,
    lastError: lastError ?? this.lastError,
    blockedBy: clearBlocked ? null : (blockedBy ?? this.blockedBy),
  );

  Json toJson() => <String, Object?>{
    'id': id,
    'kind': kind.wire,
    'payload': payload,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'attempts': attempts,
    'deferred': deferred,
    'lastError': lastError,
    'blockedBy': blockedBy,
  };
}

/// Die Warteschlange als unveränderlicher Wert (FIFO).
class Outbox {
  Outbox([Iterable<OutboxEntry> entries = const <OutboxEntry>[]])
    : entries = List<OutboxEntry>.unmodifiable(entries);

  final List<OutboxEntry> entries;

  bool get isEmpty => entries.isEmpty;
  int get length => entries.length;

  /// Zurückgestellte Einträge (NIT-2: dem Patienten dezent anzeigen).
  List<OutboxEntry> get deferred => <OutboxEntry>[
    for (final OutboxEntry e in entries)
      if (e.deferred) e,
  ];

  /// Gehaltene Einträge einer abgelehnten Session (F2-3K): dem Patienten
  /// sichtbar machen, nie still verwerfen.
  List<OutboxEntry> get blocked => <OutboxEntry>[
    for (final OutboxEntry e in entries)
      if (e.isBlocked) e,
  ];

  /// Einträge, die beim nächsten Durchlauf gesendet werden.
  int get pendingCount =>
      entries.where((OutboxEntry e) => !e.deferred && !e.isBlocked).length;

  /// Eine nicht gehaltene Fassung der Session [sessionId] wartet.
  bool _hasOpenUpsert(String sessionId) => entries.any(
    (OutboxEntry e) => !e.isBlocked && e.upsertSessionId == sessionId,
  );

  /// `true`, wenn für [sessionId] Einträge gehalten werden und keine neue
  /// Fassung der Session wartet: die App soll die Session neu einreihen.
  bool sessionNeedsRebuild(String sessionId) =>
      entries.any((OutboxEntry e) => e.blockedBy == sessionId) &&
      !_hasOpenUpsert(sessionId);

  /// Session, an der [e] hängt; beim Rückgängig über das (noch wartende)
  /// Ergebnis in dieser Warteschlange.
  String? _dependency(OutboxEntry e) {
    final String? direct = e.dependsOnSessionId;
    if (direct != null) return direct;
    if (e.kind != OutboxKind.exerciseResultDelete) return null;
    for (final OutboxEntry other in entries) {
      if (other.kind == OutboxKind.exerciseResultInsert &&
          other.payload['id'] == e.payload['id']) {
        return other.dependsOnSessionId;
      }
    }
    return null;
  }

  /// Hängt einen Eintrag hinten an. Eine neue Session-Fassung ersetzt eine
  /// gehaltene derselben ID; ein abhängiger Eintrag einer gehaltenen Session
  /// wird gleich blockiert (F2-3K). Ein Rückgängig, dessen Ergebnis gehalten
  /// wird, bleibt immer mit ihm blockiert, damit es nicht vor ihm ankommt.
  Outbox enqueue(OutboxEntry entry) {
    final String? upsert = entry.upsertSessionId;
    if (upsert != null) {
      return Outbox(<OutboxEntry>[
        for (final OutboxEntry e in entries)
          if (!(e.isBlocked && e.upsertSessionId == upsert)) e,
        entry,
      ]);
    }
    OutboxEntry added = entry;
    if (entry.kind == OutboxKind.exerciseResultDelete) {
      for (final OutboxEntry e in entries) {
        if (e.kind == OutboxKind.exerciseResultInsert &&
            e.isBlocked &&
            e.payload['id'] == entry.payload['id']) {
          added = entry.copyWith(blockedBy: e.blockedBy);
        }
      }
    } else {
      final String? session = entry.dependsOnSessionId;
      if (session != null && sessionNeedsRebuild(session)) {
        added = entry.copyWith(blockedBy: session);
      }
    }
    return Outbox(<OutboxEntry>[...entries, added]);
  }

  /// Hält den Eintrag [entryId] (Urteil [OutboxVerdict.hold]) und blockiert
  /// die abhängigen Einträge seiner Session, die vor der nächsten wartenden
  /// Session-Fassung stehen. Eine ältere gehaltene Fassung derselben Session
  /// entfällt (die neuere ersetzt sie).
  Outbox hold(String entryId, {String? lastError}) {
    final OutboxEntry? target = byId(entryId);
    if (target == null) return this;
    if (target.kind == OutboxKind.questionSubmit) {
      // Frage: an keiner Session, gehalten bis „Alles löschen“.
      return replace(
        target.copyWith(
          attempts: target.attempts + 1,
          lastError: lastError,
          blockedBy: kHeldQuestionMarker,
        ),
      );
    }
    final String? session = target.upsertSessionId ?? _dependency(target);
    if (session == null) return this;
    final OutboxEntry held = target.copyWith(
      attempts: target.attempts + 1,
      lastError: lastError,
      blockedBy: session,
    );
    final List<OutboxEntry> list = <OutboxEntry>[
      for (final OutboxEntry e in entries)
        if (e.id == entryId)
          held
        else if (!(target.upsertSessionId != null &&
            e.isBlocked &&
            e.upsertSessionId == session))
          e,
    ];
    // Abhängige vor der nächsten offenen Fassung blockieren.
    final Set<Object?> heldResults = <Object?>{};
    bool beforeOpenUpsert = true;
    for (int i = 0; i < list.length; i++) {
      final OutboxEntry e = list[i];
      if (!e.isBlocked && e.upsertSessionId == session) {
        beforeOpenUpsert = false;
      }
      if (e.dependsOnSessionId == session && !e.isBlocked && beforeOpenUpsert) {
        list[i] = e.copyWith(blockedBy: session);
      }
      final OutboxEntry now = list[i];
      if (now.kind == OutboxKind.exerciseResultInsert &&
          now.blockedBy == session) {
        heldResults.add(now.payload['id']);
      }
      if (now.kind == OutboxKind.exerciseResultDelete &&
          !now.isBlocked &&
          heldResults.contains(now.payload['id'])) {
        list[i] = now.copyWith(blockedBy: session);
      }
    }
    return Outbox(list);
  }

  /// Eine Fassung der Session [sessionId] ist angekommen: gehaltene ältere
  /// Fassungen entfallen, alle übrigen gehaltenen Einträge der Session werden
  /// in ihrer Reihenfolge freigegeben.
  Outbox releaseSession(String sessionId) => Outbox(<OutboxEntry>[
    for (final OutboxEntry e in entries)
      if (e.blockedBy != sessionId)
        e
      else if (e.upsertSessionId != sessionId)
        e.copyWith(clearBlocked: true),
  ]);

  Outbox remove(String entryId) => Outbox(<OutboxEntry>[
    for (final OutboxEntry e in entries)
      if (e.id != entryId) e,
  ]);

  Outbox replace(OutboxEntry entry) => Outbox(<OutboxEntry>[
    for (final OutboxEntry e in entries) e.id == entry.id ? entry : e,
  ]);

  OutboxEntry? byId(String entryId) {
    for (final OutboxEntry e in entries) {
      if (e.id == entryId) return e;
    }
    return null;
  }

  /// Nächster Eintrag in Einfügereihenfolge, der nicht in [skip] steht, nicht
  /// gehalten wird und (bei [includeDeferred] `false`) nicht zurückgestellt
  /// ist.
  OutboxEntry? next({
    Set<String> skip = const <String>{},
    bool includeDeferred = false,
  }) {
    for (final OutboxEntry e in entries) {
      if (skip.contains(e.id)) continue;
      if (e.isBlocked) continue;
      if (e.deferred && !includeDeferred) continue;
      return e;
    }
    return null;
  }

  Json toJson() => <String, Object?>{
    'schema': 1,
    'entries': <Json>[for (final OutboxEntry e in entries) e.toJson()],
  };
}

/// Liest das Warteschlangen-Dokument. Unlesbare einzelne Einträge werden
/// übersprungen und gezählt; ein unbrauchbares Gesamtdokument wirft
/// [UnreadableDataException].
({Outbox outbox, int skipped}) decodeOutbox(Object? decoded) {
  final Json doc = asJson(decoded, 'Warteschlange');
  final Object? list = doc['entries'];
  if (list == null) return (outbox: Outbox(), skipped: 0);
  if (list is! List) unreadable('entries: Liste erwartet');
  final List<OutboxEntry> out = <OutboxEntry>[];
  int skipped = 0;
  for (final Object? item in list) {
    try {
      out.add(OutboxEntry.fromJson(asJson(item, 'entry')));
    } on UnreadableDataException {
      skipped++;
    }
  }
  return (outbox: Outbox(out), skipped: skipped);
}

// ---------------------------------------------------------------------------
// Fehlerklassen (Plan 8.11)
// ---------------------------------------------------------------------------

/// `blockedBy` einer dauerhaft abgelehnten Frage (keine Session-ID: die
/// Session-IDs sind UUIDs, dieser Wert kollidiert nie mit ihnen; so gibt
/// [Outbox.releaseSession] die Frage nie frei).
const String kHeldQuestionMarker = 'question';

/// Antwort des Servers auf einen gesendeten Eintrag, soweit die App sie
/// braucht (F2-6b2, Rückkanal). Nur `submit_daily_checkup` liefert etwas:
/// `warning_raised` (Warnzeichen mit `notify_patient` für genau diesen
/// Check-up). Ein als Erfolg gewerteter Fehler (`23505`,
/// `already_submitted`) liefert [none]. Kein Wert, kein Grund, keine Zahl.
class SendAnswer {
  const SendAnswer({this.warningRaised = false});

  static const SendAnswer none = SendAnswer();

  final bool warningRaised;
}

/// Ein erfolgreich gesendeter Eintrag mit der Antwort des Servers
/// ([OutboxSender] meldet ihn synchron, bevor er die Warteschlange verlässt).
class OutboxDelivery {
  const OutboxDelivery(this.entry, this.answer);

  final OutboxEntry entry;
  final SendAnswer answer;
}

/// Was mit einem Eintrag nach einer Antwort geschieht.
enum OutboxVerdict {
  /// Gesendet oder idempotent bereits vorhanden: entfernen.
  success,

  /// Später erneut (Netz, Zeitüberschreitung, 5xx, `40001`, `40P01`); beendet
  /// die Runde, damit die Reihenfolge erhalten bleibt.
  retryLater,

  /// 401: erst Sitzung erneuern, dann erneut.
  refreshSession,

  /// `invalid_local_day`: zurückstellen, nicht verwerfen.
  defer,

  /// Dauerhaft (`42501`, andere 4xx): verwerfen; blockiert die folgenden nicht.
  /// Nicht für Fragen an den Physio (die werden gehalten, [hold]).
  discard,

  /// Session dauerhaft abgelehnt bzw. Ergebnis ohne Session (F2-3K): nicht
  /// verwerfen, sondern mit den abhängigen Einträgen halten, bis die Session
  /// neu aufgebaut ist ([Outbox.hold]). Blockiert unabhängige Einträge nicht.
  /// Eine dauerhaft abgelehnte Frage wird ebenso gehalten, aber nie
  /// freigegeben ([kHeldQuestionMarker]).
  hold,
}

/// SQLSTATEs, bei denen die Datenbank selbst zum Wiederholen rät: Serialisierungs-
/// fehler und Deadlock. `40P01` ist wie `40001` wiederholbar (L3-Hinweis aus
/// `supabase/tests/README.md`).
const Set<String> kRetryableSqlStates = <String>{'40001', '40P01'};

/// Ordnet einen Fehler ein. Reihenfolge der Regeln: fachliche Meldung und
/// SQLSTATE vor der HTTP-Art, damit ein `23505` oder `40P01` unabhängig vom
/// Statuscode richtig behandelt wird.
OutboxVerdict classifyFailure(OutboxKind kind, BackendFailure failure) {
  if (failure.hasMessage('invalid_local_day')) return OutboxVerdict.defer;
  if (failure.sqlState == '23505') return OutboxVerdict.success;
  if (kind == OutboxKind.dailyCheckupSubmit &&
      failure.hasMessage('already_submitted')) {
    return OutboxVerdict.success;
  }
  if (kRetryableSqlStates.contains(failure.sqlState)) {
    return OutboxVerdict.retryLater;
  }
  switch (failure.kind) {
    case FailureKind.auth:
      return OutboxVerdict.refreshSession;
    case FailureKind.unreachable:
    case FailureKind.timeout:
    case FailureKind.server:
      return OutboxVerdict.retryLater;
    case FailureKind.rejected:
      if (kind == OutboxKind.trainingSessionUpsert) return OutboxVerdict.hold;
      if ((kind == OutboxKind.exerciseResultInsert ||
              kind == OutboxKind.sessionCheckupSubmit) &&
          (failure.sqlState == '23503' ||
              failure.hasMessage('foreign_training_session'))) {
        return OutboxVerdict.hold;
      }
      // Frage an den Physio: halten bis „Alles löschen“ (Nutzerentscheid).
      if (kind == OutboxKind.questionSubmit) return OutboxVerdict.hold;
      return OutboxVerdict.discard;
  }
}

/// Behebbare Ablehnung (F2-3K): eine Session mit `phase_id`, die am
/// Fremdschlüssel scheitert (`23503`, Phase inzwischen gelöscht), wird ohne
/// Phase erneut gesendet. Liefert die korrigierte Fassung oder `null`.
OutboxEntry? repairRejected(OutboxEntry entry, BackendFailure failure) {
  if (entry.kind != OutboxKind.trainingSessionUpsert) return null;
  if (failure.kind != FailureKind.rejected || failure.sqlState != '23503') {
    return null;
  }
  if (entry.payload['phase_id'] == null) return null;
  return entry.copyWith(
    payload: <String, Object?>{...entry.payload, 'phase_id': null},
  );
}

/// Wartezeit nach dem [attempts]-ten gescheiterten Versuch: 2, 4, 8 … Sekunden,
/// höchstens 5 Minuten (technischer Richtwert, Annahme; der Plan verlangt nur
/// „steigende Wartezeit“).
Duration backoffFor(int attempts) {
  final int a = attempts < 1 ? 1 : attempts;
  final int seconds = a >= 8 ? 300 : (1 << a);
  return Duration(seconds: seconds > 300 ? 300 : seconds);
}

// ---------------------------------------------------------------------------
// Bauer-Funktionen: Form der Nutzlast je Art
//
// Die Schlüssel sind die Spaltennamen der Tabellen (snake_case) bzw. die
// Parameternamen der Funktionen ohne das Präfix `p_`. `patient_id` steht in der
// Nutzlast, weil die RLS-Prüfung `patient_id = app.current_patient_id()`
// verlangt; die Warteschlange gehört zur aktuellen Bindung und wird bei
// Neubindung verworfen (B-11).
// ---------------------------------------------------------------------------

String _day(Object day) => day.toString();

OutboxEntry _entry(
  String entryId,
  OutboxKind kind,
  Json payload,
  DateTime now,
) => OutboxEntry(
  id: entryId,
  kind: kind,
  payload: payload,
  createdAt: now.toUtc(),
);

/// Start oder Ende einer Session (`training_sessions`). Ohne Ende-Felder nur
/// Einfügen; mit Ende-Feldern zusätzlich Aktualisieren der vier erlaubten
/// Spalten (`ended_at`, `active_seconds`, `ended_early`, `streak_after`).
/// `mode`: `guided` oder `checklist`.
OutboxEntry trainingSessionEntry({
  required String entryId,
  required DateTime now,
  required String sessionId,
  required String patientId,
  required String planId,
  required Object localDay,
  required String mode,
  String? phaseId,
  int? planVersion,
  List<Json> items = const <Json>[],
  DateTime? startedAt,
  DateTime? endedAt,
  int? activeSeconds,
  bool? endedEarly,
  int? streakAfter,
}) => _entry(entryId, OutboxKind.trainingSessionUpsert, <String, Object?>{
  'id': sessionId,
  'patient_id': patientId,
  'plan_id': planId,
  'local_day': _day(localDay),
  'phase_id': phaseId,
  'plan_version': planVersion,
  'items': items,
  'mode': mode,
  'started_at': startedAt?.toUtc().toIso8601String(),
  'ended_at': endedAt?.toUtc().toIso8601String(),
  'active_seconds': activeSeconds,
  'ended_early': endedEarly,
  'streak_after': streakAfter,
}, now);

/// Ergebnis einer Übung (`exercise_results`), `status`: `done` oder `skipped`.
OutboxEntry exerciseResultInsertEntry({
  required String entryId,
  required DateTime now,
  required String resultId,
  required String patientId,
  required String trainingSessionId,
  required Object localDay,
  required String status,
  String? planItemId,
  String? exerciseId,
  String? exerciseName,
  int? setsDone,
  int? repsDone,
}) => _entry(entryId, OutboxKind.exerciseResultInsert, <String, Object?>{
  'id': resultId,
  'patient_id': patientId,
  'training_session_id': trainingSessionId,
  'local_day': _day(localDay),
  'plan_item_id': planItemId,
  'exercise_id': exerciseId,
  'exercise_name': exerciseName,
  'status': status,
  'sets_done': setsDone,
  'reps_done': repsDone,
  // `logged_at` setzt der Server (Spalten-Default `now()`, wie bei den
  // Sessions); der Zeitpunkt des Geräts wird nicht gesendet.
}, now);

/// Rückgängig am selben Tag (B-24).
OutboxEntry exerciseResultDeleteEntry({
  required String entryId,
  required DateTime now,
  required String resultId,
}) => _entry(entryId, OutboxKind.exerciseResultDelete, <String, Object?>{
  'id': resultId,
}, now);

/// `submit_daily_checkup` (L5).
OutboxEntry dailyCheckupEntry({
  required String entryId,
  required DateTime now,
  required String checkupId,
  required Object localDay,
  required int pain,
  required int wellbeing,
  required int motivation,
  required int swelling,
  required String limitations,
  required int mood,
}) => _entry(entryId, OutboxKind.dailyCheckupSubmit, <String, Object?>{
  'id': checkupId,
  'local_day': _day(localDay),
  'pain': pain,
  'wellbeing': wellbeing,
  'motivation': motivation,
  'swelling': swelling,
  'limitations': limitations,
  'mood': mood,
}, now);

/// `submit_session_checkup` (L4).
OutboxEntry sessionCheckupEntry({
  required String entryId,
  required DateTime now,
  required String checkupId,
  required String trainingSessionId,
  required Object localDay,
  required int rating,
  List<Json> items = const <Json>[],
}) => _entry(entryId, OutboxKind.sessionCheckupSubmit, <String, Object?>{
  'id': checkupId,
  'training_session_id': trainingSessionId,
  'local_day': _day(localDay),
  'rating': rating,
  'items': items,
}, now);

/// `ask_physio` (L5).
OutboxEntry questionEntry({
  required String entryId,
  required DateTime now,
  required String questionId,
  required String text,
}) => _entry(entryId, OutboxKind.questionSubmit, <String, Object?>{
  'id': questionId,
  'text': text,
}, now);

/// Eigener Termin (`appointments`): Einfügen, bei vorhandener ID zusätzlich
/// Aktualisieren von `treater_id`, `starts_at`, `title`, `location`.
OutboxEntry appointmentUpsertEntry({
  required String entryId,
  required DateTime now,
  required String appointmentId,
  required String patientId,
  required DateTime startsAt,
  required String title,
  String? treaterId,
  String? location,
}) => _entry(entryId, OutboxKind.appointmentUpsert, <String, Object?>{
  'id': appointmentId,
  'patient_id': patientId,
  'treater_id': treaterId,
  'starts_at': startsAt.toUtc().toIso8601String(),
  'title': title,
  'location': location,
}, now);

OutboxEntry appointmentDeleteEntry({
  required String entryId,
  required DateTime now,
  required String appointmentId,
}) => _entry(entryId, OutboxKind.appointmentDelete, <String, Object?>{
  'id': appointmentId,
}, now);

/// `set_manny_look(look)`; `look`: `brille` oder `ohne`.
OutboxEntry mannyLookSetEntry({
  required String entryId,
  required DateTime now,
  required String look,
}) => _entry(entryId, OutboxKind.mannyLookSet, <String, Object?>{
  'look': look,
}, now);
