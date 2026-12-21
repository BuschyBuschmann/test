// Schreibwege der Patienten-App über die Warteschlange (Plan 8.4 Abhaken,
// 8.9 Termine): jede Änderung wird lokal sofort wirksam (macht die aufrufende
// Stelle) und hier als Eintrag eingereiht und angestoßen. Offline-fähig.
//
// Schreibtor [RecordRepository.writable] (F2-4b2): ist es zu (Löschen läuft,
// Daten gelten als weg, Bindung gelöst oder Neubindung läuft), wird nichts
// eingereiht. Es wird vor **jedem** Einreihen geprüft, auch zwischen Session
// und Ergebnis.
//
// Fehler beim Speichern der Warteschlange (`enqueue` speichert): der Eintrag
// steht dann schon in der Warteschlange im Arbeitsspeicher und wird gesendet;
// der Speicher holt den vollständigen Stand beim nächsten gelungenen
// Speichern nach (`OutboxSender._persist`). [markDone] reiht deshalb das
// Ergebnis auch nach einem Speicherfehler der Session ein und wirft den
// Fehler erst danach; die Sitzung meldet ihn (`debugPrint`), der lokale
// Zustand bleibt. Ein Absturz vor dem nächsten Speichern verliert die
// Einträge (bekannte Grenze).
//
// Reihenfolge Haken/Haken zurück (F2-4b2-B2-2-K1): [markDone] wartet nach dem
// Einreihen der Session auf das Speichern und reiht das Ergebnis erst danach
// ein. Ein [undoDone] in diesem Fenster stünde sonst vor dem Einfügen, und
// die Rücknahme ginge am Server verloren. Deshalb laufen [markDone] und
// [undoDone] je Repository nacheinander ([_inTurn]): ein Schritt beginnt erst,
// wenn der vorige vollständig eingereiht (und gespeichert bzw. gescheitert)
// ist; ohne laufenden Schritt beginnt er sofort, synchron wie bisher. Das
// Schreibtor wird weiter unmittelbar vor jedem Einreihen geprüft.
//
// Bekanntes Restrisiko: Hängt ein Speichern der Session dauerhaft (nie
// fertig, nie fehlgeschlagen), blockiert es die Kette [_inTurn] dieses
// Repositorys bis zum Neustart der App; spätere Haken und Rücknahmen werden
// dann nicht mehr eingereiht. Ein Zeitlimit ist bewusst nicht eingebaut (ein
// zu früh abgebrochener Schritt würde die Reihenfolge brechen).
import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;

import '../backend/outbox_sender.dart';
import '../logic/clock.dart';
import '../logic/daily_checkup_draft.dart';
import '../logic/framework.dart';
import '../logic/ids.dart';
import '../logic/json_support.dart';
import '../logic/outbox.dart';
import '../logic/session_checkup_draft.dart' show checkupIdFor;

class RecordRepository {
  RecordRepository({
    required this.sender,
    required this.clock,
    required this.patientId,
    String Function()? newId,
    bool Function()? writable,
  }) : _newId = newId ?? newUuid,
       writable = writable ?? _always;

  static bool _always() => true;

  final OutboxSender sender;
  final Clock clock;
  final String patientId;
  final String Function() _newId;

  /// Schreibtor: `false` → es wird nichts eingereiht (Standard: immer offen).
  final bool Function() writable;

  /// Sessions, deren Einfüge-Eintrag in dieser Sitzung schon eingereiht wurde.
  /// Gilt nicht mehr, sobald die Warteschlange die Session als abgelehnt hält
  /// ([Outbox.sessionNeedsRebuild], F2-3K): dann wird sie neu aufgebaut.
  final Set<String> _sessionsQueued = <String>{};

  /// Ende des zuletzt begonnenen Abhak-Schritts ([markDone]/[undoDone]);
  /// `null`, wenn keiner läuft.
  Future<void>? _tail;

  /// Führt [body] nach dem laufenden Abhak-Schritt aus (sofort, wenn keiner
  /// läuft). Ein Fehler des vorigen Schritts hält den nächsten nicht auf.
  Future<T> _inTurn<T>(Future<T> Function() body) {
    final Future<void>? previous = _tail;
    final Future<T> run = previous == null
        ? body()
        : previous.then<T>((_) => body());
    final Future<void> tail = run.then<void>((_) {}, onError: (Object _) {});
    _tail = tail;
    unawaited(
      tail.then<void>((_) {
        if (identical(_tail, tail)) _tail = null;
      }),
    );
    return run;
  }

  /// Gleichbleibende ID der Checklisten-Session eines Tages (Plan 8.4: „Geräte-ID
  /// je Tag“).
  String checklistSessionId(Object localDay) =>
      uuidFromSeed('session|$patientId|$localDay');

  /// Gleichbleibende ID des Ergebnisses „Position am Tag“, damit „Rückgängig“
  /// es ohne gespeicherten Zustand findet.
  String resultId(Object localDay, String planItemId) =>
      uuidFromSeed('result|$patientId|$localDay|$planItemId');

  /// Häkchen (Ablauf 3): legt bei Bedarf die Checklisten-Session des Tages an
  /// und das Ergebnis `done`. Reihenfolge: Session vor Ergebnis (FIFO).
  /// [todayItems] und [framework] bilden die Momentaufnahme der Session.
  /// Liefert die Ergebnis-ID; `null`, wenn das Schreibtor zu ist (dann wurde
  /// kein Ergebnis eingereiht). Ein Speicherfehler wird nach dem Einreihen
  /// beider Einträge geworfen (siehe Kopf der Datei).
  Future<String?> markDone({
    required Plan plan,
    required PlanItem item,
    required Exercise? exercise,
    required Object localDay,
    required List<PlanItem> todayItems,
    required Framework framework,
  }) => _inTurn<String?>(
    () => _markDone(
      plan: plan,
      item: item,
      exercise: exercise,
      localDay: localDay,
      todayItems: todayItems,
      framework: framework,
    ),
  );

  Future<String?> _markDone({
    required Plan plan,
    required PlanItem item,
    required Exercise? exercise,
    required Object localDay,
    required List<PlanItem> todayItems,
    required Framework framework,
  }) async {
    if (!writable()) return null;
    final String sessionId = checklistSessionId(localDay);
    Object? sessionError;
    StackTrace? sessionStack;
    try {
      await _ensureSession(
        plan: plan,
        sessionId: sessionId,
        localDay: localDay,
        todayItems: todayItems,
        framework: framework,
      );
    } on Object catch (e, stack) {
      // Speicherfehler: die Session steht im Arbeitsspeicher schon vorn in
      // der Warteschlange; das Ergebnis folgt ihr, der Fehler danach.
      sessionError = e;
      sessionStack = stack;
    }
    if (!writable()) return null;
    final String id = resultId(localDay, item.id);
    try {
      await sender.enqueue(
        exerciseResultInsertEntry(
          entryId: _newId(),
          now: clock(),
          resultId: id,
          patientId: patientId,
          trainingSessionId: sessionId,
          localDay: localDay,
          status: 'done',
          planItemId: item.id,
          exerciseId: item.exerciseId,
          exerciseName: exercise?.name,
          setsDone: item.sets,
          repsDone: item.reps,
        ),
      );
    } finally {
      _drain();
    }
    if (sessionError != null) {
      Error.throwWithStackTrace(sessionError, sessionStack!);
    }
    return id;
  }

  /// Rückgängig am selben Tag (B-24): löscht das Ergebnis. `false`, wenn das
  /// Schreibtor zu ist (nichts eingereiht).
  Future<bool> undoDone({required PlanItem item, required Object localDay}) =>
      _inTurn<bool>(() => _undoDone(item: item, localDay: localDay));

  Future<bool> _undoDone({
    required PlanItem item,
    required Object localDay,
  }) async {
    if (!writable()) return false;
    try {
      await sender.enqueue(
        exerciseResultDeleteEntry(
          entryId: _newId(),
          now: clock(),
          resultId: resultId(localDay, item.id),
        ),
      );
    } finally {
      _drain();
    }
    return true;
  }

  /// Stößt eine Runde an. Ein Fehler der Runde (Speichern der Warteschlange)
  /// geht an `debugPrint`, nicht als unbehandelter Fehler in die Zone; die
  /// Einträge bleiben im Arbeitsspeicher und gehen mit der nächsten Runde.
  void _drain() {
    unawaited(
      sender.drain().then<void>(
        (_) {},
        onError: (Object e) => debugPrint('Warteschlange: $e'),
      ),
    );
  }

  Future<void> _ensureSession({
    required Plan plan,
    required String sessionId,
    required Object localDay,
    required List<PlanItem> todayItems,
    required Framework framework,
  }) async {
    // Abgelehnte Session (gehalten, F2-3K): Merker zurücksetzen und mit dem
    // aktuellen Plan und der aktuellen Phase neu einreihen. Die neue Fassung
    // ersetzt die gehaltene; gelingt sie, gehen die gehaltenen Ergebnisse in
    // ihrer Reihenfolge hinterher.
    if (sender.outbox.sessionNeedsRebuild(sessionId)) {
      _sessionsQueued.remove(sessionId);
    }
    if (_sessionsQueued.contains(sessionId)) return;
    if (!writable()) return;
    final bool pending = sender.outbox.entries.any(
      (OutboxEntry e) => !e.isBlocked && e.upsertSessionId == sessionId,
    );
    _sessionsQueued.add(sessionId);
    if (pending) return;
    final Phase? phase = plan.currentPhase;
    final DateTime now = clock();
    await sender.enqueue(
      trainingSessionEntry(
        entryId: _newId(),
        now: now,
        sessionId: sessionId,
        patientId: patientId,
        planId: plan.id,
        localDay: localDay,
        mode: 'checklist',
        phaseId: phase?.id,
        planVersion: plan.version,
        items: _snapshot(todayItems, framework),
        startedAt: now,
      ),
    );
  }

  List<Json> _snapshot(List<PlanItem> items, Framework framework) => <Json>[
    for (final PlanItem i in items)
      <String, Object?>{
        'plan_item_id': i.id,
        'exercise_id': i.exerciseId,
        'name': framework.exerciseById(i.exerciseId)?.name,
        'sets': i.sets,
        'reps': i.reps,
        'duration_sec': i.durationSec,
      },
  ];

  // -------------------------------------------------------------------------
  // Geführte Session (Plan F2-5, Abschnitt 3; 8.5, 8.11)
  // -------------------------------------------------------------------------
  //
  // Reihenfolge je Gerät: Session-Upsert vor Ergebnissen vor Ende-Upsert
  // (FIFO der Warteschlange, Aufrufe in derselben Kette [_inTurn] wie Haken).
  // Das Tor [writable] wird unmittelbar vor **jedem** Einreihen geprüft.

  /// ID eines übersprungenen Ergebnisses: eigene ID je Session und Position,
  /// damit ein späteres Häkchen am selben Tag (stabile ID [resultId]) nicht
  /// am `ON CONFLICT DO NOTHING` scheitert. Ohne Gesundheitsdaten (A14).
  String skippedResultId(String sessionId, String planItemId) =>
      uuidFromSeed('result-skipped|$patientId|$sessionId|$planItemId');

  /// Start der geführten Session: Einfügen mit `mode: 'guided'` (ohne
  /// Ende-Spalten). `false`, wenn das Tor zu ist (nichts eingereiht). Schon
  /// eingereiht (und nicht gehalten): wirkungslos, `true`.
  Future<bool> startGuided(GuidedSession session) =>
      _inTurn<bool>(() => _startGuided(session));

  Future<bool> _startGuided(GuidedSession session) async {
    if (!writable()) return false;
    try {
      return await _ensureGuided(session);
    } finally {
      _drain();
    }
  }

  /// `false`: das Tor war zu (nichts eingereiht).
  Future<bool> _ensureGuided(GuidedSession session) async {
    final String sessionId = session.sessionId;
    if (sender.outbox.sessionNeedsRebuild(sessionId)) {
      _sessionsQueued.remove(sessionId);
    }
    if (_sessionsQueued.contains(sessionId)) return true;
    if (!writable()) return false;
    final bool pending = sender.outbox.entries.any(
      (OutboxEntry e) => !e.isBlocked && e.upsertSessionId == sessionId,
    );
    _sessionsQueued.add(sessionId);
    if (pending) return true;
    await sender.enqueue(_guidedEntry(session));
    return true;
  }

  OutboxEntry _guidedEntry(
    GuidedSession session, {
    DateTime? endedAt,
    int? activeSeconds,
    bool? endedEarly,
    int? streakAfter,
  }) => trainingSessionEntry(
    entryId: _newId(),
    now: clock(),
    sessionId: session.sessionId,
    patientId: patientId,
    planId: session.planId,
    localDay: session.localDay,
    mode: 'guided',
    phaseId: session.phaseId,
    planVersion: session.planVersion,
    items: session.items,
    startedAt: session.startedAt,
    endedAt: endedAt,
    activeSeconds: activeSeconds,
    endedEarly: endedEarly,
    streakAfter: streakAfter,
  );

  /// Ergebnis einer Übung der geführten Session: `done` mit den tatsächlichen
  /// Werten (stabile ID [resultId] am Starttag, damit „Rückgängig“ auf Heute
  /// es findet) bzw. `skipped` (eigene ID [skippedResultId]). Baut eine
  /// gehaltene bzw. in dieser Sitzung noch nicht eingereihte Session vorher
  /// (neu) auf. Liefert die Ergebnis-ID; `null`, wenn das Tor zu ist. Ein
  /// Speicherfehler der Session wird wie bei [markDone] nach dem Einreihen
  /// des Ergebnisses geworfen.
  Future<String?> recordExercise({
    required GuidedSession session,
    required String planItemId,
    required bool done,
    String? exerciseId,
    String? exerciseName,
    int? setsDone,
    int? repsDone,
  }) => _inTurn<String?>(
    () => _recordExercise(
      session: session,
      planItemId: planItemId,
      done: done,
      exerciseId: exerciseId,
      exerciseName: exerciseName,
      setsDone: setsDone,
      repsDone: repsDone,
    ),
  );

  Future<String?> _recordExercise({
    required GuidedSession session,
    required String planItemId,
    required bool done,
    String? exerciseId,
    String? exerciseName,
    int? setsDone,
    int? repsDone,
  }) async {
    if (!writable()) return null;
    Object? sessionError;
    StackTrace? sessionStack;
    try {
      await _ensureGuided(session);
    } on Object catch (e, stack) {
      sessionError = e;
      sessionStack = stack;
    }
    if (!writable()) return null;
    final String id = done
        ? resultId(session.localDay, planItemId)
        : skippedResultId(session.sessionId, planItemId);
    try {
      await sender.enqueue(
        exerciseResultInsertEntry(
          entryId: _newId(),
          now: clock(),
          resultId: id,
          patientId: patientId,
          trainingSessionId: session.sessionId,
          localDay: session.localDay,
          status: done ? 'done' : 'skipped',
          planItemId: planItemId,
          exerciseId: exerciseId,
          exerciseName: exerciseName,
          setsDone: setsDone,
          repsDone: repsDone,
        ),
      );
    } finally {
      _drain();
    }
    if (sessionError != null) {
      Error.throwWithStackTrace(sessionError, sessionStack!);
    }
    return id;
  }

  /// Ende der geführten Session: Upsert mit **allen** Spalten und den
  /// Ende-Spalten (`ended_at`, `active_seconds`, `ended_early`,
  /// `streak_after`). So ersetzt er eine gehaltene frühere Fassung vollständig
  /// (`Outbox.enqueue`) und legt die Zeile an, falls der Start nie ankam.
  /// `ended_at` ist nie vor `started_at` (Datenbank-Prüfung, Uhr
  /// zurückgestellt). `false`, wenn das Tor zu ist (nichts eingereiht).
  Future<bool> endGuided({
    required GuidedSession session,
    required DateTime endedAt,
    required int activeSeconds,
    required bool endedEarly,
    int? streakAfter,
  }) => _inTurn<bool>(
    () => _endGuided(
      session: session,
      endedAt: endedAt,
      activeSeconds: activeSeconds,
      endedEarly: endedEarly,
      streakAfter: streakAfter,
    ),
  );

  Future<bool> _endGuided({
    required GuidedSession session,
    required DateTime endedAt,
    required int activeSeconds,
    required bool endedEarly,
    int? streakAfter,
  }) async {
    if (!writable()) return false;
    final DateTime end = endedAt.isBefore(session.startedAt)
        ? session.startedAt
        : endedAt;
    try {
      await sender.enqueue(
        _guidedEntry(
          session,
          endedAt: end,
          activeSeconds: activeSeconds < 0 ? 0 : activeSeconds,
          endedEarly: endedEarly,
          streakAfter: streakAfter == null || streakAfter < 0
              ? null
              : streakAfter,
        ),
      );
      _sessionsQueued.add(session.sessionId);
    } finally {
      _drain();
    }
    return true;
  }

  // -------------------------------------------------------------------------
  // Check-up nach der Einheit (Plan F2-5, 8.6, A8; Migration 08)
  // -------------------------------------------------------------------------

  /// Reiht den Check-up der Session [sessionId] ein (`submit_session_checkup`):
  /// ID aus der Session-ID abgeleitet ([checkupIdFor], A8), in derselben Kette
  /// [_inTurn] wie Haken und Session-Schritte, also **nach** Session-Upsert,
  /// Ergebnissen und Ende-Upsert, und mit dem Schreibtor unmittelbar vor dem
  /// Einreihen. Idempotent: steht schon ein Eintrag mit dieser Check-up-ID in
  /// der Warteschlange (auch ein gehaltener), wird nichts doppelt eingereiht
  /// (`true`). `false`, wenn das Tor zu ist (nichts eingereiht). Der Server
  /// nimmt einen zweiten Check-up derselben Session nicht an (`UNIQUE`; 23505
  /// gilt in der Warteschlange als Erfolg).
  Future<bool> submitCheckup({
    required String sessionId,
    required Object localDay,
    required int rating,
    required List<Json> items,
    Plan? checklistPlan,
    List<PlanItem> checklistItems = const <PlanItem>[],
    Framework? checklistFramework,
  }) => _inTurn<bool>(
    () => _submitCheckup(
      sessionId: sessionId,
      localDay: localDay,
      rating: rating,
      items: items,
      checklistPlan: checklistPlan,
      checklistItems: checklistItems,
      checklistFramework: checklistFramework,
    ),
  );

  Future<bool> _submitCheckup({
    required String sessionId,
    required Object localDay,
    required int rating,
    required List<Json> items,
    Plan? checklistPlan,
    List<PlanItem> checklistItems = const <PlanItem>[],
    Framework? checklistFramework,
  }) async {
    if (!writable()) return false;
    // Check-up einer Checklisten-Session ("Fertig für heute"): Die Session
    // muss am Server existieren, sonst hält der Server den Check-up dauerhaft
    // (`foreign_training_session`). Das ist der Fall, wenn alle Haken aus einer
    // geführten Session stammen und nie ein Haken die Checkliste angelegt hat.
    // Der Session-Upsert ist idempotent und steht vor dem Check-up.
    if (checklistPlan != null &&
        checklistFramework != null &&
        sessionId == checklistSessionId(localDay)) {
      try {
        await _ensureSession(
          plan: checklistPlan,
          sessionId: sessionId,
          localDay: localDay,
          todayItems: checklistItems,
          framework: checklistFramework,
        );
      } on Object catch (e) {
        // Speicherfehler: der Upsert steht schon im Arbeitsspeicher vorn in
        // der Warteschlange; der Check-up folgt ihm (wie bei `_markDone`).
        debugPrint(
          'Session für den Check-up nicht gespeichert: ${e.runtimeType}',
        );
      }
      // Das Tor kann sich während des Wartens geschlossen haben.
      if (!writable()) return false;
    }
    final String id = checkupIdFor(sessionId);
    final bool queued = sender.outbox.entries.any(
      (OutboxEntry e) =>
          e.kind == OutboxKind.sessionCheckupSubmit && e.payload['id'] == id,
    );
    if (queued) return true;
    try {
      await sender.enqueue(
        sessionCheckupEntry(
          entryId: _newId(),
          now: clock(),
          checkupId: id,
          trainingSessionId: sessionId,
          localDay: localDay,
          rating: rating,
          items: items,
        ),
      );
    } finally {
      _drain();
    }
    return true;
  }

  // -------------------------------------------------------------------------
  // Tages-Check-up und Frage an den Physio (Plan F2-6, 8.6, 8.8; Migration 09)
  // -------------------------------------------------------------------------

  /// Reiht den Tages-Check-up [draft] ein (`submit_daily_checkup`, Fabrik
  /// `dailyCheckupEntry`): ID aus Patient und Tag des **Öffnens**
  /// ([dailyCheckupIdFor]), in der Kette [_inTurn], mit dem Schreibtor
  /// unmittelbar vor dem Einreihen. Idempotent: steht schon ein Eintrag mit
  /// dieser ID in der Warteschlange, wird nichts doppelt eingereiht (`true`).
  /// `false`, wenn das Tor zu ist oder der Entwurf unvollständig ist (nichts
  /// eingereiht). Ein Speicherfehler der Warteschlange wird geworfen (der
  /// Eintrag steht dann im Arbeitsspeicher und wird gesendet).
  Future<bool> submitDailyCheckup(DailyCheckupDraft draft) =>
      _inTurn<bool>(() => _submitDailyCheckup(draft));

  Future<bool> _submitDailyCheckup(DailyCheckupDraft draft) async {
    if (!writable()) return false;
    final String id = draft.checkupId(patientId);
    final bool queued = sender.outbox.entries.any(
      (OutboxEntry e) =>
          e.kind == OutboxKind.dailyCheckupSubmit && e.payload['id'] == id,
    );
    if (queued) return true;
    final OutboxEntry? entry = draft.toEntry(
      entryId: _newId(),
      now: clock(),
      patientId: patientId,
    );
    if (entry == null) return false;
    try {
      await sender.enqueue(entry);
    } finally {
      _drain();
    }
    return true;
  }

  /// Reiht die Frage [text] mit der ID [questionId] ein (`ask_physio`,
  /// Fabrik `questionEntry`), in der Kette [_inTurn], Tor unmittelbar vor
  /// dem Einreihen. Idempotent je [questionId]. `false`, wenn das Tor zu ist
  /// (nichts eingereiht). Prüfung von Länge und Inhalt macht der Aufrufer.
  Future<bool> submitQuestion({
    required String questionId,
    required String text,
  }) => _inTurn<bool>(() async {
    if (!writable()) return false;
    final bool queued = sender.outbox.entries.any(
      (OutboxEntry e) =>
          e.kind == OutboxKind.questionSubmit && e.payload['id'] == questionId,
    );
    if (queued) return true;
    try {
      await sender.enqueue(
        questionEntry(
          entryId: _newId(),
          now: clock(),
          questionId: questionId,
          text: text,
        ),
      );
    } finally {
      _drain();
    }
    return true;
  });

  /// Eigener Termin (Plan 8.9): neu (ohne [appointmentId]) oder ändern.
  /// Liefert die ID; `null`, wenn das Schreibtor zu ist (nichts eingereiht).
  Future<String?> saveAppointment({
    String? appointmentId,
    required DateTime startsAt,
    required String title,
    String? treaterId,
    String? location,
  }) async {
    if (!writable()) return null;
    final String id = appointmentId ?? _newId();
    try {
      await sender.enqueue(
        appointmentUpsertEntry(
          entryId: _newId(),
          now: clock(),
          appointmentId: id,
          patientId: patientId,
          startsAt: startsAt,
          title: title,
          treaterId: treaterId,
          location: location,
        ),
      );
    } finally {
      _drain();
    }
    return id;
  }

  /// `false`, wenn das Schreibtor zu ist (nichts eingereiht).
  Future<bool> deleteAppointment(String appointmentId) async {
    if (!writable()) return false;
    try {
      await sender.enqueue(
        appointmentDeleteEntry(
          entryId: _newId(),
          now: clock(),
          appointmentId: appointmentId,
        ),
      );
    } finally {
      _drain();
    }
    return true;
  }
}

/// Kopf einer geführten Session für die Schreibwege (Momentaufnahme beim
/// Start; die Sitzung baut ihn aus dem `SessionState`).
class GuidedSession {
  const GuidedSession({
    required this.sessionId,
    required this.planId,
    this.planVersion,
    this.phaseId,
    required this.localDay,
    required this.startedAt,
    this.items = const <Json>[],
  });

  final String sessionId;
  final String planId;
  final int? planVersion;
  final String? phaseId;

  /// Tag des Starts (auch nach Mitternacht, RF-3).
  final Object localDay;
  final DateTime startedAt;

  /// Momentaufnahme der Übungen (`training_sessions.items`).
  final List<Json> items;
}
