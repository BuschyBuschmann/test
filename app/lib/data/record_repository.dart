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
import '../logic/framework.dart';
import '../logic/ids.dart';
import '../logic/json_support.dart';
import '../logic/outbox.dart';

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
