// Abhaken im Backend-Modus über die Sitzung (F2-4b2 Paket B2-2; B2-A2, B2-A4,
// B2-A12, B2-A15; Plan 8.4, 8.11, B-23, S25, O-47). Läuft über die echte
// Verdrahtung (`buildProductionBackend`) mit `FakePatientBackend`.
import 'dart:async';

import 'package:curaone/data/state_store.dart';
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/backend_rig.dart';
import '../support/framework_builders.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

Future<void> settle([int rounds = 5]) async {
  for (int i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

const BackendFailure foreignPlan = BackendFailure(
  FailureKind.rejected,
  sqlState: '42501',
  message: 'foreign_plan',
);

void main() {
  late Rig r;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    r = Rig();
    addTearDown(() => r.dispose());
  });

  AppState state() => r.controller.state;

  /// Gesendet und noch wartend, in Reihenfolge.
  List<OutboxEntry> written() => <OutboxEntry>[
    ...r.backend.sent,
    ...r.session.sender.outbox.entries,
  ];

  List<OutboxEntry> trainingEntries() => <OutboxEntry>[
    for (final OutboxEntry e in written())
      if (e.kind == OutboxKind.trainingSessionUpsert ||
          e.kind == OutboxKind.exerciseResultInsert ||
          e.kind == OutboxKind.exerciseResultDelete)
        e,
  ];

  List<OutboxKind> kinds(Iterable<OutboxEntry> entries) => <OutboxKind>[
    for (final OutboxEntry e in entries) e.kind,
  ];

  Future<void> flush() async {
    await settle();
    await r.session.drainNow();
    await settle();
  }

  /// Gebunden, Plan geladen, bisher Gesendetes vergessen.
  Future<void> ready() async {
    await r.bind();
    await r.controller.idle;
    r.backend.sent.clear();
  }

  group('Schreibweg (B2-A2)', () {
    test('Session `checklist` vor Ergebnis, feste IDs je Tag, kein '
        '`logged_at`; Streak und Einheit genau einmal', () async {
      await ready();
      final AppState s0 = state();
      final String? unit = r.session.derivedPath().unitToComplete;
      expect(unit, isNotNull);

      expect(await r.session.checkItem('a'), PlanWrite.applied);
      expect(await r.session.checkItem('b'), PlanWrite.applied);
      await flush();

      expect(state().day.checked, <String>['a', 'b']);
      expect(state().streak.count, s0.streak.count + 1);
      expect(state().streak.lastTrainingDay, d0);
      expect(state().path.completedUnitIds, <String>[
        ...s0.path.completedUnitIds,
        unit!,
      ]);
      expect(state().day.undoBase?.streak, s0.streak);

      expect(kinds(r.backend.sent), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.exerciseResultInsert,
      ]);
      final OutboxEntry session = r.backend.sent[0];
      final String sessionId = r.session.records!.checklistSessionId(d0);
      expect(session.payload['id'], sessionId);
      expect(session.payload['mode'], 'checklist');
      expect(session.payload['local_day'], '2026-10-07');
      final List<Object?> snapshot = session.payload['items']! as List<Object?>;
      expect(snapshot.length, 2);
      expect(
        r.backend.sent[1].payload['id'],
        r.session.records!.resultId(d0, 'a'),
      );
      expect(
        r.backend.sent[2].payload['id'],
        r.session.records!.resultId(d0, 'b'),
      );
      for (final OutboxEntry e in r.backend.sent.skip(1)) {
        expect(e.payload['training_session_id'], sessionId);
        expect(e.payload['local_day'], '2026-10-07');
        expect(e.payload['status'], 'done');
      }
      for (final OutboxEntry e in r.backend.sent) {
        expect(e.payload.containsKey('logged_at'), isFalse);
      }
    });

    test('`forDay` einer anderen Sicht: wirkungslos, nichts geändert, nichts '
        'eingereiht', () async {
      await ready();
      final AppState before = state();
      expect(
        await r.session.checkItem('a', forDay: d0.addDays(-1)),
        PlanWrite.unchanged,
      );
      expect(state().day.checked, isEmpty);
      expect(state().streak, before.streak);
      await flush();
      expect(trainingEntries(), isEmpty);

      expect(await r.session.checkItem('a', forDay: d0), PlanWrite.applied);
      expect(
        await r.session.uncheckItem('a', forDay: d0.addDays(1)),
        PlanWrite.unchanged,
      );
      expect(state().day.checked, <String>['a']);
      expect(await r.session.uncheckItem('a', forDay: d0), PlanWrite.applied);
      expect(state().day.checked, isEmpty);
    });

    test('Doppeltipp: ein Ergebnis, Streak einmal', () async {
      await ready();
      final int before = state().streak.count;
      final List<PlanWrite> results = await Future.wait(<Future<PlanWrite>>[
        r.session.checkItem('a'),
        r.session.checkItem('a'),
      ]);
      expect(results, <PlanWrite>[PlanWrite.applied, PlanWrite.unchanged]);
      await flush();
      expect(kinds(r.backend.sent), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
      ]);
      expect(state().streak.count, before + 1);
      expect(await r.session.uncheckItem('a'), PlanWrite.applied);
      expect(await r.session.uncheckItem('a'), PlanWrite.unchanged);
      await flush();
      expect(
        kinds(r.backend.sent)
            .where((OutboxKind k) => k == OutboxKind.exerciseResultDelete),
        hasLength(1),
      );
    });

    test('Haken zurück löscht das Ergebnis; letzter Haken zurück: Einheit und '
        'Streak zurück, Rücknahmebasis leer', () async {
      await ready();
      final AppState s0 = state();
      await r.session.checkItem('a');
      await r.session.checkItem('b');
      await flush();
      expect(await r.session.uncheckItem('b'), PlanWrite.applied);
      await flush();
      expect(r.backend.resultIds, <String>{
        r.session.records!.resultId(d0, 'a'),
      });
      expect(state().streak.count, s0.streak.count + 1);

      expect(await r.session.uncheckItem('a'), PlanWrite.applied);
      await flush();
      expect(r.backend.resultIds, isEmpty);
      expect(state().streak, s0.streak);
      expect(state().path, s0.path);
      expect(state().celebration, s0.celebration);
      expect(state().day.checked, isEmpty);
      expect(state().day.undoBase, isNull);
      expect(kinds(r.backend.sent).last, OutboxKind.exerciseResultDelete);
    });

    test('„Fertig für heute“ schreibt nichts zum Server; ein entfernter Haken '
        'öffnet den Tag wieder, nur lokal (O-47)', () async {
      await ready();
      expect(await r.session.finishToday(), PlanWrite.unchanged);
      await r.session.checkItem('a');
      await r.session.checkItem('b');
      await flush();
      final int sent = r.backend.sent.length;
      final List<String> calls = List<String>.of(r.backend.calls);

      expect(await r.session.finishToday(), PlanWrite.applied);
      expect(state().day.done, isTrue);
      expect(await r.session.finishToday(), PlanWrite.unchanged);
      await flush();
      expect(r.backend.sent.length, sent);
      expect(
        r.backend.calls
            .skip(calls.length)
            .where((String c) => c.startsWith('send')),
        isEmpty,
      );

      expect(await r.session.uncheckItem('b'), PlanWrite.applied);
      expect(state().day.done, isFalse);
      await flush();
      // Nur die Löschung des Ergebnisses, keine neue Session.
      expect(kinds(r.backend.sent.skip(sent)), <OutboxKind>[
        OutboxKind.exerciseResultDelete,
      ]);
    });

    test('nicht gelistete Positionen sind wirkungslos; ein abgehakter, nicht '
        'mehr gelisteter Eintrag wird nicht zurückgenommen', () async {
      await ready();
      final AppState s0 = state();
      // c: vorbereitet, erst ab 20.10. freigegeben; d: Phase 2; zzz: unbekannt.
      for (final String id in <String>['c', 'd', 'zzz']) {
        expect(await r.session.checkItem(id), PlanWrite.unchanged, reason: id);
      }
      expect(state(), s0);
      await flush();
      expect(trainingEntries(), isEmpty);

      await r.session.checkItem('a');
      await flush();
      final AppState checked = state();
      // Der Physio nimmt `a` aus dem Plan.
      final Framework fw = sampleFramework();
      r.backend.framework = sampleFramework(
        plan0: plan(
          items: <PlanItem>[
            for (final PlanItem i in fw.plan!.items)
              if (i.id != 'a') i,
          ],
        ),
      );
      await r.session.refreshFramework();
      expect(r.session.framework!.plan!.itemById('a'), isNull);
      final int sent = r.backend.sent.length;
      expect(await r.session.uncheckItem('a'), PlanWrite.unchanged);
      await flush();
      expect(state(), checked);
      expect(r.backend.sent.length, sent);
    });

    test('offline: lokal sofort, Einträge warten in Reihenfolge und gehen '
        'später', () async {
      await ready();
      // Kein Netz für jeden Versuch dieser Phase.
      r.backend.scriptedFailures.addAll(List<Object?>.filled(50, netFail));
      await r.session.checkItem('a');
      await r.session.checkItem('b');
      await r.session.uncheckItem('b');
      await settle();
      expect(state().day.checked, <String>['a']);
      expect(r.backend.sent, isEmpty);
      expect(kinds(r.session.sender.outbox.entries), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.exerciseResultDelete,
      ]);
      r.backend.scriptedFailures.clear(); // wieder online
      await flush();
      expect(kinds(r.backend.sent), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.exerciseResultDelete,
      ]);
      expect(r.session.sender.outbox.isEmpty, isTrue);
      expect(r.backend.resultIds, <String>{
        r.session.records!.resultId(d0, 'a'),
      });
    });

    test('gehaltene Session wird beim nächsten Haken desselben Tages neu '
        'aufgebaut, Session vor Ergebnis (F2-3K)', () async {
      await ready();
      r.backend.scriptedFailures.add(foreignPlan);
      await r.session.checkItem('a');
      await flush();
      expect(r.session.blockedCount, 2);
      expect(r.backend.sent, isEmpty);

      await r.session.checkItem('b');
      await flush();
      final String sessionId = r.session.records!.checklistSessionId(d0);
      expect(kinds(r.backend.sent), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.exerciseResultInsert,
      ]);
      expect(r.backend.sessionIds, <String>{sessionId});
      expect(r.backend.resultIds, <String>{
        r.session.records!.resultId(d0, 'a'),
        r.session.records!.resultId(d0, 'b'),
      });
      expect(r.session.sender.outbox.isEmpty, isTrue);
      expect(r.session.blockedCount, 0);
    });

    test('Speicherfehler der Warteschlange: lokaler Zustand bleibt, Meldung an '
        'debugPrint, Einträge gehen später in Reihenfolge', () async {
      await ready();
      final List<String> logs = <String>[];
      final DebugPrintCallback previous = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) logs.add(message);
      };
      addTearDown(() => debugPrint = previous);
      r.kv.failWriteKey = kOutboxStorageKey;

      expect(await r.session.checkItem('a'), PlanWrite.applied);
      await settle();
      expect(state().day.checked, <String>['a']);
      expect(state().streak.count, 1);
      expect(
        logs.where((String l) => l.startsWith('Häkchen nicht gespeichert')),
        hasLength(1),
      );

      r.kv.failWriteKey = null;
      await flush();
      expect(kinds(trainingEntries()), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
      ]);
      expect(r.backend.resultIds, <String>{
        r.session.records!.resultId(d0, 'a'),
      });
    });
  });

  group('Tag und Uhr (B2-A4, B2-A15)', () {
    test('Mitternacht: der Haken am angezeigten Vortag zählt für den Vortag, '
        'danach Tageswechsel mit leeren Häkchen', () async {
      await ready();
      final String? unit = r.session.derivedPath().unitToComplete;
      r.clock.set(DateTime(2026, 10, 8, 0, 5));
      expect(state().day.dayKey, d0);

      expect(await r.session.checkItem('a'), PlanWrite.applied);
      expect(state().day.dayKey, d0.addDays(1));
      expect(state().day.checked, isEmpty);
      expect(state().day.undoBase, isNull);
      expect(state().streak.count, 1);
      expect(state().streak.lastTrainingDay, d0);
      expect(state().path.completedUnitIds, contains(unit));
      await flush();
      final List<OutboxEntry> entries = trainingEntries();
      expect(kinds(entries), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
      ]);
      for (final OutboxEntry e in entries) {
        expect(e.payload['local_day'], '2026-10-07');
      }
      expect(
        entries.first.payload['id'],
        r.session.records!.checklistSessionId(d0),
      );

      // Am neuen Tag: neue Session, Streak 2.
      expect(await r.session.checkItem('a'), PlanWrite.applied);
      expect(state().streak.count, 2);
      await flush();
      final List<OutboxEntry> after = trainingEntries();
      expect(after.length, 4);
      expect(
        after[2].payload['id'],
        r.session.records!.checklistSessionId(d0.addDays(1)),
      );
      expect(after[3].payload['local_day'], '2026-10-08');
    });

    test('S25: zurückgestellte Uhr zählt nicht für den Streak; Häkchen und '
        'Ergebnis gelten', () async {
      await ready();
      await r.session.checkItem('a');
      final AppState s1 = state();
      expect(s1.streak.count, 1);

      r.clock.set(DateTime(2026, 10, 6, 12));
      r.controller.checkDayChange();
      expect(state().day.dayKey, d0.addDays(-1));
      final List<String> units = state().path.completedUnitIds;

      expect(await r.session.checkItem('a'), PlanWrite.applied);
      expect(state().day.checked, <String>['a']);
      expect(state().streak.count, 1);
      expect(state().streak.lastTrainingDay, d0);
      expect(state().path.completedUnitIds, units);
      expect(state().celebration, isNull);
      await flush();
      expect(trainingEntries().last.payload['local_day'], '2026-10-06');
    });

    test('Rücknahmebasis nach Neustart: letzter Haken zurück stellt Einheit '
        'und Streak wieder her', () async {
      await ready();
      final AppState s0 = state();
      await r.session.checkItem('a');
      await flush();
      await r.controller.idle;

      await r.restart();
      expect(await r.session.start(), SessionStart.ready);
      await r.session.ensureFramework();
      expect(state().day.checked, <String>['a']);
      expect(state().day.undoBase, isNotNull);
      expect(state().streak.count, s0.streak.count + 1);

      expect(await r.session.uncheckItem('a'), PlanWrite.applied);
      expect(state().streak, s0.streak);
      expect(state().path, s0.path);
      expect(state().day.undoBase, isNull);
      await flush();
      expect(r.backend.resultIds, isEmpty);

      // Auch die Rücknahme ist gespeichert.
      await r.restart();
      await r.session.start();
      expect(state().streak, s0.streak);
      expect(state().day.checked, isEmpty);
    });
  });

  group('Schreibtor (B2-A12): nichts geschrieben, keine Zustandsänderung', () {
    /// Prüft alle drei Wege bei geschlossenem Tor: Ergebnis `blocked`, der
    /// Zustand ist unmittelbar nach dem Aufruf unverändert.
    Future<void> expectBlocked() async {
      final AppState before = state();
      for (final Future<PlanWrite> Function() call
          in <Future<PlanWrite> Function()>[
            () => r.session.checkItem('a'),
            () => r.session.uncheckItem('a'),
            () => r.session.finishToday(),
          ]) {
        final Future<PlanWrite> f = call();
        expect(identical(state(), before), isTrue);
        expect(await f, PlanWrite.blocked);
      }
      expect(r.session.canWrite, isFalse);
    }

    test('Kontrolle: offenes Tor schreibt', () async {
      await ready();
      expect(r.session.canWrite, isTrue);
      expect(await r.session.checkItem('a'), PlanWrite.applied);
      await flush();
      expect(trainingEntries(), isNotEmpty);
    });

    test('„Alles löschen“ läuft', () async {
      await ready();
      r.backend.deleteGate = Completer<void>();
      final Future<void> deleting = r.controller.deleteAll();
      await settle();
      expect(r.controller.isDeleting, isTrue);
      await expectBlocked();
      r.backend.deleteGate!.complete();
      await deleting;
      await flush();
      expect(trainingEntries(), isEmpty);
      expect(r.session.sender.outbox.isEmpty, isTrue);
    });

    test('`dataGone` (Konto gelöscht, lokales Aufräumen offen)', () async {
      await ready();
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await expectLater(r.controller.deleteAll(), throwsA(anything));
      expect(r.controller.isDataGone, isTrue);
      await expectBlocked();
      await settle();
      expect(trainingEntries(), isEmpty);
    });

    test('Bindung gelöst: während des Aufräumens', () async {
      await ready();
      final Future<void> lost = r.session.handleBindingLost();
      expect(r.session.isBound, isTrue);
      await expectBlocked();
      await lost;
      await settle();
      expect(trainingEntries(), isEmpty);
      expect(r.session.isBound, isFalse);
    });

    test('Neubindung läuft', () async {
      await ready();
      r.backend.redeemGate = Completer<void>();
      final Future<Object?> redeeming = r.session.redeem('ABCDE-FGHJK');
      await settle();
      expect(r.session.isBound, isTrue);
      await expectBlocked();
      r.backend.redeemGate!.complete();
      await redeeming;
      await flush();
      expect(trainingEntries(), isEmpty);
    });

    test('Tor schließt zwischen Session und Ergebnis: kein Ergebnis', () async {
      await ready();
      // Das Speichern der Session wartet; inzwischen beginnt „Alles löschen“.
      r.backend.deleteGate = Completer<void>();
      final Future<PlanWrite> checking = r.session.checkItem('a');
      final Future<void> deleting = r.controller.deleteAll();
      expect(await checking, PlanWrite.applied);
      expect(
        kinds(r.session.sender.outbox.entries),
        isNot(contains(OutboxKind.exerciseResultInsert)),
      );
      r.backend.deleteGate!.complete();
      await deleting;
      await flush();
      expect(
        kinds(written()),
        isNot(contains(OutboxKind.exerciseResultInsert)),
      );
    });
  });

  // F2-4b2-B2-2-K1: Haken und Haken zurück kurz hintereinander, ohne
  // dazwischen zu warten. Die Rücknahme darf nicht vor dem Einfügen in der
  // Warteschlange landen (B2-A2 „Haken zurück löscht das Ergebnis“).
  group('Schnelles Wechseln (K1)', () {
    String id(String item) => r.session.records!.resultId(d0, item);

    test(
      'erster Haken des Tages, sofort zurück: am Server kein Ergebnis',
      () async {
        await ready();
        final Future<PlanWrite> f = r.session.checkItem('a');
        final Future<PlanWrite> g = r.session.uncheckItem('a');
        expect(await f, PlanWrite.applied);
        expect(await g, PlanWrite.applied);
        await flush();
        expect(kinds(r.backend.sent), <OutboxKind>[
          OutboxKind.trainingSessionUpsert,
          OutboxKind.exerciseResultInsert,
          OutboxKind.exerciseResultDelete,
        ]);
        expect(state().day.checked, isEmpty);
        expect(r.backend.resultIds, isEmpty);
      },
    );

    test(
      'Session schon eingereiht, sofort zurück: am Server kein Ergebnis',
      () async {
        await ready();
        await r.session.checkItem('a');
        await flush();
        final Future<PlanWrite> f = r.session.checkItem('b');
        final Future<PlanWrite> g = r.session.uncheckItem('b');
        await f;
        await g;
        await flush();
        expect(r.backend.resultIds, <String>{id('a')});
        expect(kinds(r.backend.sent).last, OutboxKind.exerciseResultDelete);
      },
    );

    test('Haken zurück, sofort wieder Haken: Ergebnis bleibt', () async {
      await ready();
      await r.session.checkItem('a');
      await r.session.checkItem('b');
      await flush();
      final Future<PlanWrite> g = r.session.uncheckItem('a');
      final Future<PlanWrite> f = r.session.checkItem('a');
      expect(await g, PlanWrite.applied);
      expect(await f, PlanWrite.applied);
      await flush();
      expect(r.backend.resultIds, <String>{id('a'), id('b')});
      expect(kinds(r.backend.sent).last, OutboxKind.exerciseResultInsert);
    });

    test('mehrfaches Wechseln: der Server folgt dem letzten Stand', () async {
      await ready();
      final List<Future<PlanWrite>> steps = <Future<PlanWrite>>[
        r.session.checkItem('a'),
        r.session.uncheckItem('a'),
        r.session.checkItem('a'),
        r.session.uncheckItem('a'),
        r.session.checkItem('a'),
      ];
      for (final Future<PlanWrite> s in steps) {
        expect(await s, PlanWrite.applied);
      }
      await flush();
      expect(state().day.checked, <String>['a']);
      expect(r.backend.resultIds, <String>{id('a')});

      final Future<PlanWrite> u = r.session.uncheckItem('a');
      final Future<PlanWrite> c = r.session.checkItem('a');
      final Future<PlanWrite> u2 = r.session.uncheckItem('a');
      await Future.wait(<Future<PlanWrite>>[u, c, u2]);
      await flush();
      expect(state().day.checked, isEmpty);
      expect(r.backend.resultIds, isEmpty);
    });
  });
}
