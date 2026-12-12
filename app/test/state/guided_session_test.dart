// Geführte Session über die Sitzung (Plan F2-5, Abschnitt 3 und 4; L4-A8 bis
// A16, A19, A20; E2). Echte Verdrahtung wie `buildProductionBackend`, dazu
// der Session-Speicher (`session_rig.dart`).
import 'dart:async';
import 'dart:convert';

import 'package:curaone/data/state_store.dart';
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/session_machine.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/framework_builders.dart';
import '../support/local_day_fixtures.dart';
import '../support/session_rig.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

Future<void> settle([int rounds = 8]) async {
  for (int i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late SessionRig r;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  void use(SessionRig rig) {
    r = rig;
    addTearDown(() => r.dispose());
  }

  AppState state() => r.controller.state;
  SessionState g() => r.session.guided!;

  Future<void> flush() async {
    await settle();
    await r.session.drainNow();
    await settle();
  }

  Future<void> ready({SessionRig? rig}) async {
    use(rig ?? SessionRig());
    await r.bind();
    await r.controller.idle;
    r.backend.sent.clear();
  }

  List<OutboxEntry> written() => <OutboxEntry>[
    ...r.backend.sent,
    ...r.session.sender.outbox.entries,
  ];

  List<OutboxEntry> training() => <OutboxEntry>[
    for (final OutboxEntry e in written())
      if (e.kind == OutboxKind.trainingSessionUpsert ||
          e.kind == OutboxKind.exerciseResultInsert ||
          e.kind == OutboxKind.exerciseResultDelete)
        e,
  ];

  List<OutboxKind> kinds(Iterable<OutboxEntry> es) => <OutboxKind>[
    for (final OutboxEntry e in es) e.kind,
  ];

  Future<void> ev(SessionEvent e) async {
    expect(await r.session.sessionEvent(e), PlanWrite.applied, reason: '$e');
  }

  /// Zählübung `a` (3 × 10) vollständig.
  Future<void> doRepsA() async {
    for (int set = 0; set < 3; set++) {
      for (int i = 0; i < 10; i++) {
        await ev(SessionEvent.tapCount);
      }
      await ev(SessionEvent.setDone);
      if (set < 2) await ev(SessionEvent.skipRest);
    }
  }

  /// Zeitübung `b` (2 × 30 s, Pause 30 s) vollständig über die Uhr.
  Future<void> doTimedB() async {
    for (int set = 0; set < 2; set++) {
      await ev(SessionEvent.startTimer);
      r.clock.advance(const Duration(seconds: 25));
      await ev(SessionEvent.tick); // 10-s-Marke
      r.clock.advance(const Duration(seconds: 5));
      await ev(SessionEvent.tick); // Ablauf
      if (set == 0) {
        r.clock.advance(const Duration(seconds: 30));
        await ev(SessionEvent.tick); // Pause abgelaufen
      }
    }
  }

  group('Ablauf und Schreibwege', () {
    test('Start, Packliste, Übungen, Abschluss: Reihenfolge, IDs, Streak '
        'und Einheit genau einmal, Ende-Upsert (L4-A8, A15, A16)', () async {
      await ready();
      final AppState s0 = state();
      final String? unit = r.session.derivedPath().unitToComplete;
      expect(unit, isNotNull);

      expect(await r.session.startSession(), PlanWrite.applied);
      expect(g().phase, SessionPhase.packing);
      expect(g().items.map((SessionItem i) => i.itemId), <String>['a', 'b']);
      expect(r.session.packingEntries().single.label, 'Band');
      expect(r.session.hasResumableSession, isTrue);
      await flush();
      expect(training(), isEmpty, reason: 'Packliste schreibt nichts');

      await ev(SessionEvent.start);
      await flush();
      expect(kinds(training()), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
      ], reason: '„Los geht’s“ legt die Session an');
      await doRepsA();
      await flush();
      expect(state().day.checked, <String>['a']);
      expect(state().streak.count, s0.streak.count + 1);
      expect(state().path.completedUnitIds, <String>[
        ...s0.path.completedUnitIds,
        unit!,
      ]);

      await doTimedB();
      await flush();
      expect(g().phase, SessionPhase.finished);
      expect(g().endQueued, isTrue);
      expect(r.session.hasResumableSession, isFalse);
      expect(state().day.checked, <String>['a', 'b']);
      expect(state().day.done, isTrue, reason: 'Abschluss');
      expect(state().streak.count, s0.streak.count + 1, reason: 'einmal');

      expect(kinds(r.backend.sent), <OutboxKind>[
        OutboxKind.trainingSessionUpsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.exerciseResultInsert,
        OutboxKind.trainingSessionUpsert,
      ]);
      final String sid = g().sessionId;
      final Json start = r.backend.sent.first.payload;
      expect(start['id'], sid);
      expect(start['mode'], 'guided');
      expect(start['local_day'], '2026-10-07');
      expect(start['ended_at'], isNull);
      expect((start['items']! as List<Object?>).length, 2);
      final Json a = r.backend.sent[1].payload;
      expect(a['id'], r.session.records!.resultId(d0, 'a'));
      expect(a['training_session_id'], sid);
      expect(a['status'], 'done');
      expect(a['sets_done'], 3);
      expect(a['reps_done'], 10);
      final Json b = r.backend.sent[2].payload;
      expect(b['sets_done'], 2);
      expect(b['reps_done'], isNull);
      final Json end = r.backend.sent.last.payload;
      expect(end['ended_early'], isFalse);
      expect(end['streak_after'], state().streak.count);
      // 3 Zählsätze ohne Zeit + 30 + 30 + 30 s.
      expect(end['active_seconds'], 90);
      expect(end['local_day'], '2026-10-07');
      expect(end['plan_id'], 'plan-1');

      // Signale: 10 s, Ende, Pause-Ende, …, Übung geschafft.
      expect(
        r.cueOutput.sounds.where(
          (SessionCue c) => c == SessionCue.exerciseDone,
        ),
        hasLength(2),
      );
      expect(
        r.cueOutput.sounds.where(
          (SessionCue c) => c == SessionCue.tenSecondsLeft,
        ),
        hasLength(2),
      );
      expect(r.cueOutput.vibrations, r.cueOutput.sounds);

      // Abgeschlossen: finishSession ist idempotent.
      expect(await r.session.finishSession(), PlanWrite.unchanged);
      expect(await r.session.startSession(), PlanWrite.unchanged);
    });

    test('Überspringen: skipped mit eigener ID, nicht abgehakt, zählt nicht '
        'für den Streak (L4-A10, A16)', () async {
      await ready();
      final AppState s0 = state();
      await r.session.startSession();
      await ev(SessionEvent.start);
      await ev(SessionEvent.skipExercise);
      await flush();
      expect(state().day.checked, isEmpty);
      expect(state().streak, s0.streak);
      final OutboxEntry skipped = r.backend.sent.last;
      expect(skipped.payload['status'], 'skipped');
      expect(
        skipped.payload['id'],
        r.session.records!.skippedResultId(g().sessionId, 'a'),
      );
      expect(
        skipped.payload['id'],
        isNot(r.session.records!.resultId(d0, 'a')),
      );
      await doTimedB();
      await flush();
      expect(state().day.checked, <String>['b']);
      expect(state().streak.count, s0.streak.count + 1);
      expect(state().day.done, isTrue);
    });

    test('Beenden (E2): angefangene Übung wird nicht gespeichert, Ende-Upsert '
        'mit ended_early, Tag bleibt offen, neue Session möglich '
        '(L4-A11)', () async {
      await ready();
      await r.session.startSession();
      await ev(SessionEvent.start);
      await doRepsA();
      await ev(SessionEvent.startTimer);
      r.clock.advance(const Duration(seconds: 10));
      final String first = g().sessionId;
      expect(await r.session.endSession(), PlanWrite.applied);
      await flush();
      expect(r.session.guided, isNull);
      expect(r.session.hasResumableSession, isFalse);
      expect(r.kv.values.containsKey(kSessionStorageKey), isFalse);
      expect(state().day.checked, <String>['a']);
      expect(state().day.done, isFalse);
      final List<OutboxEntry> results = <OutboxEntry>[
        for (final OutboxEntry e in r.backend.sent)
          if (e.kind == OutboxKind.exerciseResultInsert) e,
      ];
      expect(results.single.payload['plan_item_id'], 'a');
      final Json end = r.backend.sent.last.payload;
      expect(end['ended_early'], isTrue);
      expect(end['id'], first);
      expect(end['active_seconds'], 10);

      expect(await r.session.startSession(), PlanWrite.applied);
      expect(g().sessionId, isNot(first));
      expect(g().items.map((SessionItem i) => i.itemId), <String>['b']);
    });

    test('Beenden in der Packliste: nichts am Server', () async {
      await ready();
      await r.session.startSession();
      expect(await r.session.sessionEvent(SessionEvent.end), PlanWrite.applied);
      await flush();
      expect(training(), isEmpty);
      expect(r.session.guided, isNull);
    });

    test('Rücknahme auf Heute nach der Session löscht das Ergebnis der '
        'Session (stabile ID)', () async {
      await ready();
      final AppState s0 = state();
      await r.session.startSession();
      await ev(SessionEvent.start);
      await doRepsA();
      await flush();
      expect(
        r.backend.resultIds,
        contains(r.session.records!.resultId(d0, 'a')),
      );
      expect(await r.session.uncheckItem('a'), PlanWrite.applied);
      await flush();
      expect(r.backend.resultIds, isEmpty);
      expect(state().streak, s0.streak);
    });

    test('Schmerz melden mit Variante: Ergebnis trägt die ausgeführte Übung, '
        'die gelistete Position bleibt (E6)', () async {
      final Framework fw = sampleFramework(
        plan0: plan(
          items: <PlanItem>[
            item('a', position: 0, sets: 2, reps: 10),
            item('v', position: 1, sets: 1, reps: 5, easierVariantOf: 'a'),
          ],
        ),
      );
      await ready(rig: SessionRig(fw: fw));
      await r.session.startSession();
      expect(g().items.single.variant?.exerciseId, 'ex-v');
      await ev(SessionEvent.start);
      await ev(SessionEvent.reportPain);
      await ev(SessionEvent.acceptVariant);
      await ev(SessionEvent.tapCount);
      await ev(SessionEvent.setDone);
      await flush();
      expect(g().phase, SessionPhase.finished);
      final Json res = r.backend.sent
          .firstWhere(
            (OutboxEntry e) => e.kind == OutboxKind.exerciseResultInsert,
          )
          .payload;
      expect(res['plan_item_id'], 'a');
      expect(res['exercise_id'], 'ex-v');
      expect(res['exercise_name'], 'Übung v');
      expect(state().day.checked, <String>['a']);
      expect(g().progress.single.painDifficulty, isTrue);
    });

    test('Packliste: Tausch wie auf Heute, ersetzt die Übung in der Session; '
        'ohne Kandidat kein Tausch', () async {
      final Framework fw = sampleFramework(
        plan0: plan(
          items: <PlanItem>[
            item('a', position: 0, sets: 1, reps: 10),
            item('e', position: 1, sets: 40, reps: 40),
          ],
        ),
      );
      await ready(rig: SessionRig(fw: fw));
      await r.session.startSession();
      expect(r.session.packingSwapTargetFor('a')?.id, 'e');
      final PlanEdit edit = r.session.swapPackingItem('a');
      expect(edit.write, PlanWrite.applied);
      expect(g().items.single.itemId, 'e');
      expect(state().day.swapped, <String, String>{'a': 'e'});
      expect(r.session.swapPackingItem('zz').write, PlanWrite.unchanged);
      await ev(SessionEvent.start);
      expect(r.session.swapPackingItem('e').write, PlanWrite.unchanged);
    });

    test('Ton und Vibration aus: keine Aufrufe', () async {
      await ready();
      r.display = const DisplaySettings(sound: false, vibration: false);
      await r.session.startSession();
      await ev(SessionEvent.start);
      await doRepsA();
      await doTimedB();
      expect(r.cueOutput.sounds, isEmpty);
      expect(r.cueOutput.vibrations, isEmpty);
    });

    test('tick ohne Übergang: unverändert, nichts gespeichert', () async {
      await ready();
      await r.session.startSession();
      await ev(SessionEvent.start);
      await settle();
      final String? stored = r.kv.values[kSessionStorageKey];
      expect(stored, isNotNull);
      r.clock.advance(const Duration(seconds: 3));
      expect(
        await r.session.sessionEvent(SessionEvent.tick),
        PlanWrite.unchanged,
      );
      await settle();
      expect(r.kv.values[kSessionStorageKey], stored);
    });
  });

  group('Neustart (L4-A13)', () {
    test('gleicher Tag: pausiert an derselben Stelle, kein Öffnen von selbst, '
        'weiter über „Training fortsetzen“', () async {
      await ready();
      await r.session.startSession();
      await ev(SessionEvent.start);
      for (int i = 0; i < 7; i++) {
        await ev(SessionEvent.tapCount);
      }
      final String sid = g().sessionId;
      await flush();
      r.clock.advance(const Duration(minutes: 20));
      await r.restart();
      expect(await r.session.start(), SessionStart.ready);
      final SessionState back = g();
      expect(back.sessionId, sid);
      expect(back.isPaused, isTrue);
      expect(back.count, 7);
      expect(back.activeSecondsAt(r.clock()), 0);
      expect(r.session.hasResumableSession, isTrue);
      expect(await r.session.startSession(), PlanWrite.unchanged);
      expect(
        await r.session.sessionEvent(SessionEvent.tapCount),
        PlanWrite.unchanged,
        reason: 'pausiert',
      );
      await ev(SessionEvent.resume);
      for (int i = 0; i < 3; i++) {
        await ev(SessionEvent.tapCount);
      }
      await ev(SessionEvent.setDone);
      expect(g().progress.first.setsDone, 1);
      await r.session.ensureFramework();
      await ev(SessionEvent.skipRest);
      await doRemainingA(ev);
      await flush();
      expect(state().day.checked, <String>['a']);
      expect(
        r.backend.sent
            .where((OutboxEntry e) => e.kind == OutboxKind.exerciseResultInsert)
            .single
            .payload['training_session_id'],
        sid,
      );
    });

    test('älterer Tag: beendet mit ended_early (Zeit der letzten Änderung), '
        'kein Abschluss, verworfen', () async {
      await ready();
      await r.session.startSession();
      await ev(SessionEvent.start);
      r.clock.advance(const Duration(seconds: 40));
      await ev(SessionEvent.tapCount);
      await flush();
      final String sid = g().sessionId;
      r.clock.advanceDays(1);
      await r.restart();
      expect(await r.session.start(), SessionStart.ready);
      await flush();
      expect(r.session.guided, isNull);
      expect(r.kv.values.containsKey(kSessionStorageKey), isFalse);
      final Json end = r.backend.sent.last.payload;
      expect(end['id'], sid);
      expect(end['ended_early'], isTrue);
      expect(end['local_day'], '2026-10-07');
      expect(end['active_seconds'], 40);
      expect(
        end['ended_at'],
        DateTime(2026, 10, 7, 12, 0, 40).toUtc().toIso8601String(),
      );
      expect(state().day.done, isFalse);
    });

    test('anderes Konto: verworfen, nichts gesendet', () async {
      await ready();
      await r.session.startSession();
      await ev(SessionEvent.start);
      await flush();
      final Json doc = jsonDecode(r.kv.values[kSessionStorageKey]!) as Json;
      doc['patientId'] = 'jemand-anderes';
      r.kv.values[kSessionStorageKey] = jsonEncode(doc);
      r.backend.sent.clear();
      await r.restart();
      await r.session.start();
      await flush();
      expect(r.session.guided, isNull);
      expect(r.kv.values.containsKey(kSessionStorageKey), isFalse);
      expect(training(), isEmpty);
    });

    test('unlesbares Dokument: kein Absturz, keine Session', () async {
      await ready();
      r.kv.values[kSessionStorageKey] = '{kaputt';
      await r.restart();
      expect(await r.session.start(), SessionStart.ready);
      expect(r.session.guided, isNull);
    });
  });

  group('Mitternacht (L4-A14, Fixture f)', () {
    late Map<String, dynamic> f;
    late LocalDay startDay;
    late List<DateTime> resultTimes;

    setUp(() {
      f = readLocalDayFixture('f_session_over_midnight.json');
      final Map<String, dynamic> st =
          f['session_start'] as Map<String, dynamic>;
      startDay = LocalDay.parse(st['local_day'] as String);
      resultTimes = <DateTime>[
        for (final dynamic x in f['results'] as List<dynamic>)
          _wallClock((x as Map<String, dynamic>)['logged_at_local'] as String),
      ];
    });

    Framework fw() => sampleFramework(
      plan0: plan(
        items: <PlanItem>[
          item('a', position: 0, sets: 1),
          item('b', position: 1, sets: 1),
        ],
      ),
    );

    Future<void> startAt2350() async {
      final DateTime start = _wallClock(
        (f['session_start'] as Map<String, dynamic>)['device_time'] as String,
      );
      await ready(
        rig: SessionRig(fw: fw(), now: start),
      );
      expect(state().day.dayKey, startDay);
      await r.session.startSession();
      await ev(SessionEvent.start);
    }

    void expectAllOnStartDay() {
      final String expected =
          (f['expect'] as Map<String, dynamic>)['local_day'] as String;
      for (final OutboxEntry e in training()) {
        expect(e.payload['local_day'], expected, reason: e.kind.wire);
      }
    }

    test('erste Übung vor, zweite nach Mitternacht; Tageswechsel dazwischen '
        '(Heute fortgesetzt): alles am Starttag, Streak einmal, Session '
        'bleibt offen', () async {
      await startAt2350();
      final int streak0 = state().streak.count;
      r.clock.set(resultTimes[0]);
      await ev(SessionEvent.setDone);
      expect(state().streak.lastTrainingDay, startDay);
      // 00:05: Heute prüft den Tageswechsel.
      r.clock.set(resultTimes[0].add(const Duration(minutes: 10)));
      expect(r.controller.checkDayChange().changed, isTrue);
      expect(r.session.hasResumableSession, isTrue);
      r.clock.set(resultTimes[1]);
      await ev(SessionEvent.setDone);
      await flush();
      expect(g().phase, SessionPhase.finished);
      expectAllOnStartDay();
      expect(state().streak.count, streak0 + 1);
      expect(state().streak.lastTrainingDay, startDay);
      expect(state().day.dayKey, startDay.addDays(1));
      expect(state().day.checked, isEmpty, reason: 'neuer Tag unberührt');
      expect(state().day.done, isFalse, reason: 'kein Abschluss am neuen Tag');
      expect(kinds(r.backend.sent).last, OutboxKind.trainingSessionUpsert);
      expect(r.backend.sent.last.payload['ended_early'], isFalse);
    });

    test('erste erledigte Übung erst nach dem Tageswechsel: Streak und '
        'Einheit werden für den Starttag nachgetragen', () async {
      await startAt2350();
      final AppState s0 = state();
      final String? unit = r.session.derivedPath().unitToComplete;
      r.clock.set(resultTimes[0].add(const Duration(minutes: 10)));
      expect(r.controller.checkDayChange().changed, isTrue);
      r.clock.set(resultTimes[1]);
      await ev(SessionEvent.setDone);
      await flush();
      expect(state().streak.count, s0.streak.count + 1);
      expect(state().streak.lastTrainingDay, startDay);
      if (unit != null) {
        expect(state().path.completedUnitIds, contains(unit));
      }
      await ev(SessionEvent.skipExercise);
      await flush();
      expectAllOnStartDay();
      expect(state().streak.count, s0.streak.count + 1, reason: 'einmal');
    });
  });

  group('Schreibtor (L4-A19): kein Zustand geändert, nichts eingereiht', () {
    Future<void> expectBlocked() async {
      final int queued = r.session.sender.outbox.length;
      for (final Future<PlanWrite> Function() call
          in <Future<PlanWrite> Function()>[
            () => r.session.sessionEvent(SessionEvent.tapCount),
            () => r.session.sessionEvent(SessionEvent.setDone),
            () => r.session.sessionEvent(SessionEvent.skipExercise),
            () => r.session.sessionEvent(SessionEvent.end),
            () => r.session.endSession(),
            () => r.session.finishSession(),
            () => r.session.startSession(),
          ]) {
        // Je Aufruf: das Aufräumen kann zwischen den Aufrufen weiterlaufen.
        final AppState s1 = state();
        final SessionState? g1 = r.session.guided;
        final Future<PlanWrite> f = call();
        expect(identical(state(), s1), isTrue);
        expect(identical(r.session.guided, g1), isTrue);
        expect(await f, PlanWrite.blocked);
      }
      expect(r.session.swapPackingItem('a').write, PlanWrite.blocked);
      expect(r.session.sender.outbox.length, queued);
    }

    Future<void> running() async {
      await ready();
      await r.session.startSession();
      await ev(SessionEvent.start);
      await ev(SessionEvent.tapCount);
      await flush();
      r.backend.sent.clear();
    }

    test(
      '„Alles löschen“ läuft; danach ist die Session weg (L4-A20)',
      () async {
        await running();
        r.backend.deleteGate = Completer<void>();
        final Future<void> deleting = r.controller.deleteAll();
        await settle();
        expect(r.controller.isDeleting, isTrue);
        await expectBlocked();
        r.backend.deleteGate!.complete();
        await deleting;
        await flush();
        expect(training(), isEmpty);
        expect(r.session.guided, isNull);
        expect(r.kv.values.containsKey(kSessionStorageKey), isFalse);
      },
    );

    test('`dataGone`', () async {
      await running();
      r.kv.failRemoveKey = kFrameworkStorageKey;
      await expectLater(r.controller.deleteAll(), throwsA(anything));
      expect(r.controller.isDataGone, isTrue);
      await expectBlocked();
      await settle();
      expect(training(), isEmpty);
    });

    test('Bindung gelöst: während und nach dem Aufräumen', () async {
      await running();
      final Future<void> lost = r.session.handleBindingLost();
      await expectBlocked();
      await lost;
      await settle();
      expect(r.session.guided, isNull);
      expect(r.kv.values.containsKey(kSessionStorageKey), isFalse);
      expect(
        await r.session.sessionEvent(SessionEvent.tapCount),
        PlanWrite.blocked,
      );
      expect(training(), isEmpty);
    });

    test('Neubindung läuft', () async {
      await running();
      r.backend.redeemGate = Completer<void>();
      final Future<Object?> redeeming = r.session.redeem('ABCDE-FGHJK');
      await settle();
      await expectBlocked();
      r.backend.redeemGate!.complete();
      await redeeming;
      await flush();
      expect(training(), isEmpty);
    });

    test('Tor schließt zwischen Controller und Einreihen: Haken lokal, '
        'kein Ergebnis', () async {
      await running();
      for (int i = 0; i < 9; i++) {
        await ev(SessionEvent.tapCount);
      }
      r.backend.deleteGate = Completer<void>();
      final Future<PlanWrite> step = r.session.sessionEvent(
        SessionEvent.setDone,
      );
      final Future<void> deleting = r.controller.deleteAll();
      expect(await step, PlanWrite.applied);
      r.backend.deleteGate!.complete();
      await deleting;
      await flush();
      expect(
        kinds(training()),
        isNot(contains(OutboxKind.exerciseResultInsert)),
      );
    });
  });
}

/// Ortszeit des Fixture-Zeitpunkts (Wanduhr, ohne Versatz) als lokale Zeit
/// des Testgeräts: der lokale Tag entspricht dem `local_day` des Fixtures.
DateTime _wallClock(String withOffset) {
  final String wall = withOffset.substring(0, 19);
  return DateTime.parse(wall);
}

/// Restliche zwei Sätze von `a` (nach dem ersten), mit Pausen übersprungen.
Future<void> doRemainingA(Future<void> Function(SessionEvent) ev) async {
  for (int set = 1; set < 3; set++) {
    for (int i = 0; i < 10; i++) {
      await ev(SessionEvent.tapCount);
    }
    await ev(SessionEvent.setDone);
    if (set < 2) await ev(SessionEvent.skipRest);
  }
}
