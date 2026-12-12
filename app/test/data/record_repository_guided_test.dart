// Schreibwege der geführten Session (Plan F2-5, Abschnitt 3; L4-A15,
// L4-A19, Risiko 2): Reihenfolge, IDs, `skipped` neben `done`, Schreibtor
// vor jedem Einreihen, gehaltene Session, Ende-Upsert mit allen Spalten.
import 'dart:async';

import 'package:curaone/backend/outbox_sender.dart';
import 'package:curaone/data/key_value_store.dart';
import 'package:curaone/data/outbox_store.dart';
import 'package:curaone/data/record_repository.dart';
import 'package:curaone/dev/fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/ids.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_clock.dart';
import '../support/framework_builders.dart';

const LocalDay day = LocalDay(2026, 10, 7);

final GuidedSession head = GuidedSession(
  sessionId: 'sess-guided-1',
  planId: 'plan-1',
  planVersion: 1,
  phaseId: 'ph1',
  localDay: day,
  startedAt: DateTime.utc(2026, 10, 7, 9),
  items: const <Json>[
    <String, Object?>{'plan_item_id': 'a', 'exercise_id': 'ex-a'},
    <String, Object?>{'plan_item_id': 'b', 'exercise_id': 'ex-b'},
  ],
);

class GRig {
  GRig({bool Function()? writable}) {
    sender = OutboxSender(
      store: StoreOutboxStore(MemoryKeyValueStore()),
      backend: backend,
    );
    repo = RecordRepository(
      sender: sender,
      clock: FakeClock(DateTime.utc(2026, 10, 7, 9, 30)).call,
      patientId: kPatientId,
      newId: () => newUuid(),
      writable: writable,
    );
  }

  final FakePatientBackend backend = FakePatientBackend();
  late final OutboxSender sender;
  late final RecordRepository repo;

  Future<String?> done(String itemId) => repo.recordExercise(
    session: head,
    planItemId: itemId,
    done: true,
    exerciseId: 'ex-$itemId',
    exerciseName: 'Übung $itemId',
    setsDone: 2,
    repsDone: 9,
  );

  Future<String?> skipped(String itemId) => repo.recordExercise(
    session: head,
    planItemId: itemId,
    done: false,
    exerciseId: 'ex-$itemId',
    setsDone: 1,
  );

  Future<bool> end({DateTime? at, bool early = false}) => repo.endGuided(
    session: head,
    endedAt: at ?? DateTime.utc(2026, 10, 7, 9, 20),
    activeSeconds: 600,
    endedEarly: early,
    streakAfter: 4,
  );

  Future<void> flush() async {
    for (int i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    await sender.drain();
  }

  List<OutboxKind> get sentKinds => <OutboxKind>[
    for (final OutboxEntry e in backend.sent) e.kind,
  ];
}

/// Tor, das je Abfrage den nächsten Wert liefert (danach zu).
bool Function() gate(List<bool> answers) {
  int i = 0;
  return () => i < answers.length ? answers[i++] : false;
}

const BackendFailure foreignPlan = BackendFailure(
  FailureKind.rejected,
  sqlState: '42501',
  message: 'foreign_plan',
);

void main() {
  test('Reihenfolge Session-Upsert → Ergebnisse → Ende-Upsert; done mit '
      'stabiler ID, skipped mit eigener ID; Ende mit allen Spalten', () async {
    final GRig r = GRig();
    expect(await r.repo.startGuided(head), isTrue);
    final String? a = await r.done('a');
    final String? b = await r.skipped('b');
    expect(await r.end(), isTrue);
    await r.flush();

    expect(r.sentKinds, <OutboxKind>[
      OutboxKind.trainingSessionUpsert,
      OutboxKind.exerciseResultInsert,
      OutboxKind.exerciseResultInsert,
      OutboxKind.trainingSessionUpsert,
    ]);
    expect(a, r.repo.resultId(day, 'a'));
    expect(b, r.repo.skippedResultId(head.sessionId, 'b'));
    expect(b, isNot(r.repo.resultId(day, 'b')));
    expect(isUuid(b!), isTrue);

    final Json start = r.backend.sent.first.payload;
    expect(start['mode'], 'guided');
    expect(start['id'], head.sessionId);
    expect(start['local_day'], '2026-10-07');
    expect(start['started_at'], '2026-10-07T09:00:00.000Z');
    expect(start['ended_at'], isNull);

    final Json done = r.backend.sent[1].payload;
    expect(done['status'], 'done');
    expect(done['sets_done'], 2);
    expect(done['reps_done'], 9);
    expect(done['training_session_id'], head.sessionId);
    final Json skip = r.backend.sent[2].payload;
    expect(skip['status'], 'skipped');
    expect(skip['reps_done'], isNull);

    final Json end = r.backend.sent.last.payload;
    for (final String c in <String>[
      'id',
      'patient_id',
      'plan_id',
      'local_day',
      'phase_id',
      'plan_version',
      'items',
      'mode',
      'started_at',
    ]) {
      expect(end[c], start[c], reason: c);
    }
    expect(end['ended_at'], '2026-10-07T09:20:00.000Z');
    expect(end['active_seconds'], 600);
    expect(end['ended_early'], isFalse);
    expect(end['streak_after'], 4);
    final Map<String, Object?> row = r.backend.sessionRows[head.sessionId]!;
    expect(row['mode'], 'guided');
    expect(row['ended_at'], '2026-10-07T09:20:00.000Z');
    expect(row['streak_after'], 4);
  });

  test(
    'ohne await nacheinander aufgerufen: dieselbe Reihenfolge (Kette)',
    () async {
      final GRig r = GRig();
      final List<Future<Object?>> all = <Future<Object?>>[
        r.repo.startGuided(head),
        r.done('a'),
        r.skipped('b'),
        r.end(early: true),
      ];
      await Future.wait(all);
      await r.flush();
      expect(r.sentKinds, <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.trainingSessionUpsert,
      ]);
      expect(r.backend.sent.last.payload['ended_early'], isTrue);
    },
  );

  test(
    'Ergebnis ohne vorherigen Start: Session wird zuerst eingereiht',
    () async {
      final GRig r = GRig();
      await r.done('a');
      await r.flush();
      expect(r.sentKinds, <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
      ]);
    },
  );

  group('Schreibtor vor jedem Einreihen (L4-A19)', () {
    test('zu vor allem: nichts eingereiht', () async {
      final GRig r = GRig(writable: () => false);
      expect(await r.repo.startGuided(head), isFalse);
      expect(await r.done('a'), isNull);
      expect(await r.skipped('b'), isNull);
      expect(await r.end(), isFalse);
      expect(r.sender.outbox.isEmpty, isTrue);
    });

    test(
      'schließt zwischen Session und Ergebnis: Session ja, Ergebnis nein',
      () async {
        // Abfragen: Kopf von recordExercise, _ensureGuided, vor dem Ergebnis.
        final GRig r = GRig(writable: gate(<bool>[true, true, false]));
        expect(await r.done('a'), isNull);
        expect(
          r.sender.outbox.entries.map((OutboxEntry e) => e.kind),
          <OutboxKind>[OutboxKind.trainingSessionUpsert],
        );
      },
    );

    test('schließt vor der Session: weder Session noch Ergebnis', () async {
      final GRig r = GRig(writable: gate(<bool>[true, false]));
      expect(await r.done('a'), isNull);
      expect(r.sender.outbox.isEmpty, isTrue);
    });

    test('startGuided: schließt nach dem Kopf → nichts eingereiht', () async {
      final GRig r = GRig(writable: gate(<bool>[true, false]));
      expect(await r.repo.startGuided(head), isFalse);
      expect(r.sender.outbox.isEmpty, isTrue);
    });
  });

  test('gehaltene Session (F2-3K): das nächste Ergebnis baut sie neu auf, '
      'nichts geht verloren', () async {
    final GRig r = GRig();
    r.backend.scriptedFailures.add(foreignPlan);
    await r.repo.startGuided(head);
    final String? a = await r.done('a');
    await r.flush();
    expect(r.sender.blockedCount, 2);
    expect(r.sender.outbox.sessionNeedsRebuild(head.sessionId), isTrue);
    final String? b = await r.skipped('b');
    await r.flush();
    expect(r.sender.outbox.isEmpty, isTrue);
    expect(r.backend.resultIds, <String>{a!, b!});
  });

  test('Ende-Upsert ersetzt eine gehaltene Fassung vollständig; danach gehen '
      'die gehaltenen Ergebnisse (L4-A15)', () async {
    final GRig r = GRig();
    r.backend.scriptedFailures.add(foreignPlan);
    await r.repo.startGuided(head);
    final String? a = await r.done('a');
    await r.flush();
    expect(r.sender.blockedCount, 2);
    await r.end(early: true);
    // Die gehaltene Fassung ist ersetzt: genau ein Session-Eintrag wartet.
    expect(
      r.sender.outbox.entries
          .where((OutboxEntry e) => e.upsertSessionId == head.sessionId)
          .length,
      1,
    );
    await r.flush();
    expect(r.sender.outbox.isEmpty, isTrue);
    expect(r.backend.resultIds, <String>{a!});
    final Map<String, Object?> row = r.backend.sessionRows[head.sessionId]!;
    expect(row['plan_id'], 'plan-1');
    expect(row['mode'], 'guided');
    expect(row['local_day'], '2026-10-07');
    expect(row['ended_early'], isTrue);
    expect(row['active_seconds'], 600);
  });

  test('ended_at nie vor started_at (Uhr zurückgestellt)', () async {
    final GRig r = GRig();
    await r.end(at: DateTime.utc(2026, 10, 7, 8));
    await r.flush();
    expect(
      r.backend.sent.single.payload['ended_at'],
      r.backend.sent.single.payload['started_at'],
    );
  });

  test('skipped und späteres Häkchen am selben Tag: beide Ergebnisse kommen '
      'an (verschiedene IDs)', () async {
    final GRig r = GRig();
    final String? skippedId = await r.skipped('a');
    final Framework fw = sampleFramework();
    final PlanItem a = fw.plan!.itemById('a')!;
    final String? doneId = await r.repo.markDone(
      plan: fw.plan!,
      item: a,
      exercise: fw.exerciseById(a.exerciseId),
      localDay: day,
      todayItems: <PlanItem>[a],
      framework: fw,
    );
    await r.flush();
    expect(skippedId, isNot(doneId));
    expect(r.backend.resultIds, <String>{skippedId!, doneId!});
  });

  test(
    'Speicherfehler beim Start: unverändert über die Kette gemeldet',
    () async {
      final GRig r = GRig();
      final Completer<void> gateSend = Completer<void>();
      r.backend.onSend = (_) => gateSend.future;
      final Future<void> drain = r.sender.drain();
      await r.repo.startGuided(head);
      gateSend.complete();
      await drain;
      await r.flush();
      expect(r.sentKinds, <OutboxKind>[OutboxKind.trainingSessionUpsert]);
    },
  );
}
