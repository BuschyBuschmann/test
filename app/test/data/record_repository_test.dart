// Abhaken, Rückgängig, Termine über die Warteschlange (Plan 8.4, 8.9).
import 'package:curaone/backend/outbox_sender.dart';
import 'package:curaone/data/key_value_store.dart';
import 'package:curaone/data/outbox_store.dart';
import 'package:curaone/data/record_repository.dart';
import 'package:curaone/dev/fake_backend.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/ids.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/path_derivation.dart';
import 'package:curaone/logic/path_model.dart';
import 'package:curaone/logic/path_view_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:curaone/logic/backend_failure.dart';

import '../support/fake_clock.dart';
import '../support/framework_builders.dart';

const LocalDay day = LocalDay(2026, 10, 7);

class Rig {
  Rig({Framework? fw, bool Function()? writable, MemoryKeyValueStore? store})
    : framework = fw ?? sampleFramework(),
      kv = store ?? MemoryKeyValueStore() {
    sender = OutboxSender(store: StoreOutboxStore(kv), backend: backend);
    repo = RecordRepository(
      sender: sender,
      clock: FakeClock(DateTime.utc(2026, 10, 7, 9)).call,
      patientId: kPatientId,
      newId: () => newUuid(),
      writable: writable,
    );
  }

  final MemoryKeyValueStore kv;
  final FakePatientBackend backend = FakePatientBackend();
  late final OutboxSender sender;
  late final RecordRepository repo;
  final Framework framework;

  Plan get plan => framework.plan!;
  PlanItem get a => plan.itemById('a')!;
  PlanItem get b => plan.itemById('b')!;

  Future<String> done(PlanItem item) async => (await repo.markDone(
    plan: plan,
    item: item,
    exercise: framework.exerciseById(item.exerciseId),
    localDay: day,
    todayItems: <PlanItem>[a, b],
    framework: framework,
  ))!;
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

/// Speicher, dessen Schreiben scheitert, solange [fail] gesetzt ist.
class FailingWriteStore extends MemoryKeyValueStore {
  bool fail = false;

  @override
  Future<void> write(String key, String value) async {
    if (fail) throw StateError('voll');
    return super.write(key, value);
  }
}

void main() {
  test(
    'Abhaken legt Session (checklist) und Ergebnis an, Session zuerst',
    () async {
      final Rig r = Rig();
      final String resultId = await r.done(r.a);
      await settle();
      await r.sender.drain();
      expect(r.backend.sent.map((OutboxEntry e) => e.kind), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
      ]);
      final OutboxEntry session = r.backend.sent.first;
      expect(session.payload['mode'], 'checklist');
      expect(session.payload['local_day'], '2026-10-07');
      expect(session.payload['patient_id'], kPatientId);
      expect(session.payload['plan_id'], 'plan-1');
      expect(session.payload['plan_version'], 1);
      expect(session.payload['phase_id'], 'ph1');
      final List<Object?> items = session.payload['items']! as List<Object?>;
      expect(items.length, 2);
      expect((items.first! as Map<String, Object?>)['name'], 'Übung a');
      final OutboxEntry result = r.backend.sent.last;
      expect(result.payload['id'], resultId);
      expect(result.payload['status'], 'done');
      expect(result.payload['exercise_name'], 'Übung a');
      expect(result.payload['training_session_id'], session.payload['id']);
      expect(r.backend.resultIds, contains(resultId));
    },
  );

  test(
    'weitere Übung am selben Tag: dieselbe Session, nur ein Einfüge-Eintrag',
    () async {
      final Rig r = Rig();
      await r.done(r.a);
      await r.done(r.b);
      await settle();
      await r.sender.drain();
      expect(
        r.backend.sent
            .where(
              (OutboxEntry e) => e.kind == OutboxKind.trainingSessionUpsert,
            )
            .length,
        1,
      );
      expect(r.backend.resultIds.length, 2);
    },
  );

  test(
    'IDs sind gleichbleibend: Session je Tag, Ergebnis je Tag und Position',
    () async {
      final Rig r = Rig();
      expect(r.repo.checklistSessionId(day), r.repo.checklistSessionId(day));
      expect(
        r.repo.checklistSessionId(day),
        isNot(r.repo.checklistSessionId(day.addDays(1))),
      );
      expect(r.repo.resultId(day, 'a'), isNot(r.repo.resultId(day, 'b')));
      expect(isUuid(r.repo.resultId(day, 'a')), isTrue);
      expect(isUuid(r.repo.checklistSessionId(day)), isTrue);
    },
  );

  test('Rückgängig am selben Tag löscht genau dieses Ergebnis', () async {
    final Rig r = Rig();
    final String id = await r.done(r.a);
    await r.done(r.b);
    await settle();
    await r.sender.drain();
    await r.repo.undoDone(item: r.a, localDay: day);
    await settle();
    await r.sender.drain();
    expect(r.backend.resultIds, isNot(contains(id)));
    expect(r.backend.resultIds.length, 1);
  });

  test(
    'Abhaken, Rückgängig und erneutes Abhaken offline bleiben in Reihenfolge',
    () async {
      final Rig r = Rig();
      r.backend.scriptedFailures.add(
        const BackendFailure(FailureKind.unreachable),
      );
      await r.done(r.a);
      await r.repo.undoDone(item: r.a, localDay: day);
      final String again = await r.done(r.a);
      for (int i = 0; i < 3; i++) {
        await settle();
        await r.sender.drain(); // der erste Versuch scheitert am Netz
      }
      expect(r.backend.sent.map((OutboxEntry e) => e.kind), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.exerciseResultDelete,
        OutboxKind.exerciseResultInsert,
      ]);
      expect(r.backend.resultIds, <String>{again});
      expect(r.sender.outbox.isEmpty, isTrue);
    },
  );

  test('F2-3K: abgelehnte Session wird beim nächsten Häkchen neu aufgebaut, kein Ergebnis geht verloren', () async {
    final Rig r = Rig();
    r.backend.scriptedFailures.add(
      const BackendFailure(
        FailureKind.rejected,
        sqlState: '42501',
        message: 'foreign_plan',
      ),
    );
    final String first = await r.done(r.a);
    await settle();
    await r.sender.drain();
    // Session und Ergebnis gehalten, nichts verworfen.
    expect(r.sender.outbox.length, 2);
    expect(r.sender.blockedCount, 2);
    final String sessionId = r.repo.checklistSessionId(day);
    expect(r.sender.outbox.sessionNeedsRebuild(sessionId), isTrue);

    // Vor der Korrektur: kein neuer Session-Eintrag, Ergebnisse verworfen.
    final String second = await r.done(r.b);
    await settle();
    await r.sender.drain();
    expect(r.backend.sessionIds, <String>{sessionId});
    expect(r.backend.resultIds, <String>{first, second});
    expect(r.sender.outbox.isEmpty, isTrue);
    expect(r.backend.sent.map((OutboxEntry e) => e.kind), <OutboxKind>[
      OutboxKind.trainingSessionUpsert,
      OutboxKind.exerciseResultInsert,
      OutboxKind.exerciseResultInsert,
    ]);
  });

  test('Abschluss (phaseEnd) und RTS (boss): derselbe Schreibweg wie jede '
      'Einheit, ohne Zeitstempel des Geräts', () async {
    // Phase 1 bis auf den Abschluss erledigt (heute: `ph1-end`), bzw. alle
    // Einheiten erledigt bei aktueller Phase 2 (heute: `boss`).
    final Map<String, UnitKind> expected = <String, UnitKind>{
      'ph1-end': UnitKind.phaseEnd,
      'boss': UnitKind.boss,
    };
    for (final MapEntry<String, UnitKind> e in expected.entries) {
      final Framework fw = sampleFramework(
        plan0: plan(
          items: sampleFramework().plan!.items,
          currentPhaseId: e.key == 'boss' ? 'ph2' : 'ph1',
        ),
      );
      final List<String> allIds = <String>[
        for (final UnitView v in derivePath(
          demo: false,
          framework: fw,
          injuryDate: null,
          completedUnitIds: const <String>[],
          today: day,
        ).model.units)
          v.unit.id,
      ];
      final Rig r = Rig(fw: fw);
      final DerivedPath path = derivePath(
        demo: false,
        framework: r.framework,
        injuryDate: null,
        completedUnitIds: allIds.take(allIds.indexOf(e.key)).toList(),
        today: day,
      );
      expect(path.unitToComplete, e.key);
      expect(path.model.today!.kind, e.value);
      final String resultId = await r.done(r.a);
      await settle();
      await r.sender.drain();
      // Session und Ergebnis, wie bei einem Trainingstag; die Einheit selbst
      // steht nicht auf dem Server (Fortschritt bleibt lokal, B-9/B-14).
      expect(r.backend.sent.map((OutboxEntry x) => x.kind), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
      ], reason: e.key);
      final OutboxEntry result = r.backend.sent.last;
      expect(result.payload['id'], resultId);
      expect(result.payload.containsKey('unit_id'), isFalse);
      // `logged_at` setzt der Server (Nutzerentscheidung 2026-12-06).
      expect(result.payload.containsKey('logged_at'), isFalse);
      expect(r.backend.sent.first.payload.containsKey('logged_at'), isFalse);
    }
  });

  test('Termine: anlegen, ändern, löschen', () async {
    final Rig r = Rig();
    final String id = (await r.repo.saveAppointment(
      startsAt: DateTime.utc(2026, 11, 3, 9, 30),
      title: 'Arzt',
      location: 'Praxis',
    ))!;
    expect(isUuid(id), isTrue);
    final String? same = await r.repo.saveAppointment(
      appointmentId: id,
      startsAt: DateTime.utc(2026, 11, 3, 10),
      title: 'Arzt neu',
    );
    expect(same, id);
    await r.repo.deleteAppointment(id);
    await settle();
    await r.sender.drain();
    expect(r.backend.sent.map((OutboxEntry e) => e.kind), <OutboxKind>[
      OutboxKind.appointmentUpsert,
      OutboxKind.appointmentUpsert,
      OutboxKind.appointmentDelete,
    ]);
    expect(r.backend.sent[1].payload['title'], 'Arzt neu');
    expect(r.backend.appointmentIds, isEmpty);
    expect(r.backend.sent.first.payload['patient_id'], kPatientId);
  });

  group('Schreibtor `writable` (F2-4b2)', () {
    test('zu: nichts eingereiht, Rückgabe zeigt es an', () async {
      bool open = false;
      final Rig r = Rig(writable: () => open);
      expect(
        await r.repo.markDone(
          plan: r.plan,
          item: r.a,
          exercise: null,
          localDay: day,
          todayItems: <PlanItem>[r.a],
          framework: r.framework,
        ),
        isNull,
      );
      expect(await r.repo.undoDone(item: r.a, localDay: day), isFalse);
      expect(
        await r.repo.saveAppointment(
          startsAt: DateTime.utc(2026, 11, 3, 9),
          title: 'Arzt',
        ),
        isNull,
      );
      expect(await r.repo.deleteAppointment('x'), isFalse);
      await settle();
      expect(r.sender.outbox.isEmpty, isTrue);
      expect(r.backend.sent, isEmpty);

      // Kontrolle: offen wird geschrieben.
      open = true;
      expect(await r.done(r.a), isNotEmpty);
      expect(r.sender.outbox.isEmpty, isFalse);
    });

    test('Standard ist offen', () async {
      final Rig r = Rig();
      expect(r.repo.writable(), isTrue);
    });
  });

  test(
    'Speicherfehler der Session: das Ergebnis folgt ihr trotzdem in der '
    'Warteschlange, der Fehler kommt danach; gesendet wird in Reihenfolge',
    () async {
      final FailingWriteStore store = FailingWriteStore()..fail = true;
      final Rig r = Rig(store: store);
      final List<String> logs = <String>[];
      final DebugPrintCallback previous = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) logs.add(message);
      };
      addTearDown(() => debugPrint = previous);

      await expectLater(r.done(r.a), throwsStateError);
      await settle();
      // Die Runde scheitert am Speichern: gemeldet, nicht unbehandelt.
      expect(
        logs.where((String l) => l.startsWith('Warteschlange')),
        isNotEmpty,
      );

      store.fail = false;
      await r.sender.drain();
      expect(
        <OutboxKind>[
          for (final OutboxEntry e in <OutboxEntry>[
            ...r.backend.sent,
            ...r.sender.outbox.entries,
          ])
            e.kind,
        ],
        <OutboxKind>[
          OutboxKind.trainingSessionUpsert,
          OutboxKind.exerciseResultInsert,
        ],
      );
      expect(r.backend.resultIds, <String>{r.repo.resultId(day, 'a')});
    },
  );

  test('K1: Rückgängig im Speicherfenster von markDone steht hinter dem '
      'Einfügen; am Server kein Ergebnis', () async {
    final Rig r = Rig();
    final Future<String> f = r.done(r.a);
    final Future<bool> g = r.repo.undoDone(item: r.a, localDay: day);
    await f;
    expect(await g, isTrue);
    await r.sender.drain();
    expect(
      <OutboxKind>[for (final OutboxEntry e in r.backend.sent) e.kind],
      <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.exerciseResultDelete,
      ],
    );
    expect(r.backend.resultIds, isEmpty);
  });

  test('K4: Speicherfehler bei Terminen: die Runde wird trotzdem angestoßen '
      '(wie bei markDone/undoDone)', () async {
    final FailingWriteStore store = FailingWriteStore()..fail = true;
    final Rig r = Rig(store: store);

    await expectLater(
      r.repo.saveAppointment(
        startsAt: DateTime.utc(2026, 11, 3, 9),
        title: 'Arzt',
      ),
      throwsStateError,
    );
    await expectLater(r.repo.deleteAppointment('x'), throwsStateError);
    for (int i = 0; i < 5; i++) {
      await settle();
    }
    // Ohne erneuten Anstoß von außen gesendet: beide Aufrufe haben die Runde
    // angestoßen, obwohl das Speichern scheiterte.
    expect(
      <OutboxKind>[for (final OutboxEntry e in r.backend.sent) e.kind],
      <OutboxKind>[OutboxKind.appointmentUpsert, OutboxKind.appointmentDelete],
    );
  });
}
