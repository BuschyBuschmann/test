// Zustandsautomat der geführten Session (Plan F2-5, Abschnitt 3 und 8;
// L4-A5 bis A14): feste Uhr, Zeitstempel statt Dauern.
import 'dart:convert';

import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/session_machine.dart';
import 'package:curaone/logic/streak.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_clock.dart';
import '../support/local_day_fixtures.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

const SessionItem repsItem = SessionItem(
  itemId: 'a',
  exerciseId: 'ex-a',
  exerciseName: 'Übung a',
  sets: 2,
  reps: 10,
  pauseSec: 30,
);

const SessionItem timedItem = SessionItem(
  itemId: 'b',
  exerciseId: 'ex-b',
  exerciseName: 'Übung b',
  sets: 2,
  reps: 5,
  durationSec: 30,
  pauseSec: 20,
);

const SessionItem setsOnlyItem = SessionItem(
  itemId: 'c',
  exerciseId: 'ex-c',
  sets: 1,
);

const SessionItem variantItem = SessionItem(
  itemId: 'a',
  exerciseId: 'ex-va',
  exerciseName: 'Variante a',
  sets: 1,
  reps: 6,
);

SessionState create(
  List<SessionItem> items, {
  required DateTime now,
  bool withPacking = false,
  LocalDay day = d0,
}) => SessionState.create(
  sessionId: 'sess-1',
  patientId: 'p1',
  startDay: day,
  now: now,
  streakAtStart: const StreakState(),
  planId: 'plan-1',
  planVersion: 1,
  phaseId: 'ph1',
  items: items,
  withPacking: withPacking,
);

void main() {
  late FakeClock clock;
  setUp(() => clock = FakeClock(DateTime(2026, 10, 7, 12)));

  SessionState on(SessionState s, SessionEvent e) =>
      reduceSession(s, e, clock());

  group('Arten und Vorgaben', () {
    test('timed sobald duration_sec gesetzt ist (A10), sonst reps, sonst '
        'setsOnly; Pause ohne Angabe 60 s, Sätze mindestens 1', () {
      expect(timedItem.kind, ExerciseKind.timed);
      expect(repsItem.kind, ExerciseKind.reps);
      expect(setsOnlyItem.kind, ExerciseKind.setsOnly);
      final SessionItem p = SessionItem.fromPlan(
        itemId: 'x',
        exerciseId: 'ex-x',
        sets: 0,
      );
      expect(p.sets, 1);
      expect(p.pauseSec, 60);
      expect(p.kind, ExerciseKind.setsOnly);
    });
  });

  group('Packliste und Start', () {
    test('mit Material: Packliste, „Los geht’s“ startet die erste Übung; '
        'Gesamtzeit läuft erst ab dem Start', () {
      SessionState s = create(
        <SessionItem>[repsItem],
        now: clock(),
        withPacking: true,
      );
      expect(s.phase, SessionPhase.packing);
      clock.advance(const Duration(seconds: 40));
      expect(s.activeMsAt(clock()), 0);
      s = on(s, const SessionEvent.togglePacked('band'));
      expect(s.packed, <String>['band']);
      s = on(s, const SessionEvent.togglePacked('band'));
      expect(s.packed, isEmpty);
      s = on(s, SessionEvent.start);
      expect(s.phase, SessionPhase.exercise);
      expect(s.index, 0);
      clock.advance(const Duration(seconds: 5));
      expect(s.activeSecondsAt(clock()), 5);
    });

    test('ohne Material: direkt die erste Übung (A3)', () {
      final SessionState s = create(<SessionItem>[repsItem], now: clock());
      expect(s.phase, SessionPhase.exercise);
      expect(s.activeSince, isNotNull);
    });

    test('Tausch in der Packliste ersetzt die Übung an derselben Stelle; '
        'außerhalb der Packliste wirkungslos', () {
      SessionState s = create(
        <SessionItem>[repsItem, timedItem],
        now: clock(),
        withPacking: true,
      );
      s = on(s, const SessionEvent.replaceItem(0, setsOnlyItem));
      expect(s.items.first.itemId, 'c');
      expect(s.progress.first.setsTarget, 1);
      s = on(s, SessionEvent.start);
      final SessionState again = on(
        s,
        const SessionEvent.replaceItem(0, repsItem),
      );
      expect(identical(again, s), isTrue);
    });
  });

  group('Zähler (L4-A5, E4)', () {
    test('+1, −1 nie unter 0, Satz fertig erst ab 1, Pause danach, '
        'reps_done = gezählter Wert', () {
      SessionState s = create(<SessionItem>[repsItem], now: clock());
      expect(identical(on(s, SessionEvent.undoCount), s), isTrue);
      expect(identical(on(s, SessionEvent.setDone), s), isTrue);
      for (int i = 0; i < 12; i++) {
        s = on(s, SessionEvent.tapCount);
      }
      s = on(s, SessionEvent.undoCount);
      expect(s.count, 11);
      s = on(s, SessionEvent.setDone);
      expect(s.phase, SessionPhase.rest);
      expect(s.progress.first.setsDone, 1);
      expect(s.remainingMs(clock()), 30000);
      s = on(s, SessionEvent.skipRest);
      expect(s.phase, SessionPhase.exercise);
      expect(s.setNumber, 2);
      expect(s.count, 0);
      for (int i = 0; i < 9; i++) {
        s = on(s, SessionEvent.tapCount);
      }
      final SessionStep step = stepSession(s, SessionEvent.setDone, clock());
      s = step.state;
      expect(step.cues, <SessionCue>[SessionCue.exerciseDone]);
      // Letzter Satz: keine Pause, sondern Ende (einzige Übung).
      expect(s.phase, SessionPhase.finished);
      final SessionResult r = resultOf(s, 0);
      expect(r.outcome, ItemOutcome.done);
      expect(r.setsDone, 2);
      expect(r.repsDone, 10); // (11 + 9) / 2
    });

    test('Pausen-Timer: Dauer des Physios, sonst 60 s; läuft ab und geht '
        'automatisch zum nächsten Satz (L4-A7)', () {
      SessionState s = create(<SessionItem>[
        SessionItem.fromPlan(itemId: 'z', exerciseId: 'ex-z', sets: 2, reps: 3),
      ], now: clock());
      s = on(s, SessionEvent.tapCount);
      s = on(s, SessionEvent.setDone);
      expect(s.remainingMs(clock()), 60000);
      clock.advance(const Duration(seconds: 59));
      expect(identical(on(s, SessionEvent.tick), s), isTrue);
      clock.advance(const Duration(seconds: 1));
      final SessionStep step = stepSession(s, SessionEvent.tick, clock());
      expect(step.state.phase, SessionPhase.exercise);
      expect(step.state.setNumber, 2);
      expect(step.cues, <SessionCue>[SessionCue.timerEnd]);
    });
  });

  group('Zeitübung (L4-A6, E5)', () {
    test('Start von Hand, 10-s-Marke, Ende mit Signal, Pause und '
        'Hintergrund zählen nicht (feste Uhr)', () {
      SessionState s = create(<SessionItem>[timedItem], now: clock());
      expect(s.remainingMs(clock()), 30000);
      expect(identical(on(s, SessionEvent.setDone), s), isTrue);
      clock.advance(const Duration(seconds: 3));
      expect(s.remainingMs(clock()), 30000, reason: 'vor „Start“');
      s = on(s, SessionEvent.startTimer);
      expect(identical(on(s, SessionEvent.startTimer), s), isTrue);

      clock.advance(const Duration(seconds: 10));
      expect(s.remainingMs(clock()), 20000);
      // Pause (oder Hintergrund) für 5 Minuten: Restzeit und Gesamtzeit halten.
      s = on(s, SessionEvent.pause);
      final int activeAtPause = s.activeMsAt(clock());
      clock.advance(const Duration(minutes: 5));
      expect(s.remainingMs(clock()), 20000);
      expect(s.activeMsAt(clock()), activeAtPause);
      expect(identical(on(s, SessionEvent.tick), s), isTrue);
      expect(identical(on(s, SessionEvent.tapCount), s), isTrue);
      s = on(s, SessionEvent.resume);
      expect(s.remainingMs(clock()), 20000);

      clock.advance(const Duration(seconds: 9));
      SessionStep step = stepSession(s, SessionEvent.tick, clock());
      expect(step.cues, isEmpty);
      clock.advance(const Duration(seconds: 1)); // genau 10 s übrig
      step = stepSession(s, SessionEvent.tick, clock());
      expect(step.cues, <SessionCue>[SessionCue.tenSecondsLeft]);
      s = step.state;
      clock.advance(const Duration(seconds: 1));
      step = stepSession(s, SessionEvent.tick, clock());
      expect(step.cues, isEmpty, reason: 'Ansage nur einmal');
      expect(identical(step.state, s), isTrue);

      clock.advance(const Duration(seconds: 9));
      step = stepSession(s, SessionEvent.tick, clock());
      expect(step.cues, <SessionCue>[SessionCue.timerEnd]);
      s = step.state;
      expect(s.phase, SessionPhase.rest);
      expect(s.progress.first.setsDone, 1);
      expect(s.remainingMs(clock()), 20000);
      // Gesamtzeit: 3 s vor Start + 30 s Countdown, ohne die 5 Minuten.
      expect(s.activeSecondsAt(clock()), 33);
    });

    test('nachgeholter Ablauf: der nächste Abschnitt beginnt zum genauen '
        'Ablaufzeitpunkt', () {
      SessionState s = create(<SessionItem>[timedItem], now: clock());
      s = on(s, SessionEvent.startTimer);
      clock.advance(const Duration(seconds: 45)); // 30 s Übung + 15 s Pause
      final SessionStep step = stepSession(s, SessionEvent.tick, clock());
      expect(step.state.phase, SessionPhase.rest);
      expect(step.state.remainingMs(clock()), 5000);
      expect(step.cues, <SessionCue>[SessionCue.timerEnd]);
      clock.advance(const Duration(seconds: 5));
      final SessionStep next = stepSession(
        step.state,
        SessionEvent.tick,
        clock(),
      );
      expect(next.state.phase, SessionPhase.exercise);
      expect(next.state.setNumber, 2);
      expect(next.state.segmentStartedAt, isNull, reason: 'Start von Hand');
    });

    test('„Satz fertig“ bei laufendem Countdown beendet den Satz vorzeitig; '
        'vor „Start“ wirkungslos (Ergänzung 4, UI-L4-10)', () {
      SessionState s = create(<SessionItem>[timedItem], now: clock());
      expect(identical(on(s, SessionEvent.setDone), s), isTrue);
      s = on(s, SessionEvent.startTimer);
      clock.advance(const Duration(seconds: 12));
      s = on(s, SessionEvent.setDone);
      expect(s.phase, SessionPhase.rest);
      expect(s.progress.first.setsDone, 1);
      expect(s.remainingMs(clock()), 20000);
    });

    test('Zeitübung mit Vorgabe reps: reps_done ist die Vorgabe', () {
      SessionState s = create(<SessionItem>[
        const SessionItem(
          itemId: 'b',
          exerciseId: 'ex-b',
          sets: 1,
          reps: 5,
          durationSec: 15,
        ),
      ], now: clock());
      s = on(s, SessionEvent.startTimer);
      clock.advance(const Duration(seconds: 15));
      s = on(s, SessionEvent.tick);
      expect(s.phase, SessionPhase.finished);
      expect(resultOf(s, 0).repsDone, 5);
      expect(resultOf(s, 0).setsDone, 1);
    });
  });

  group('setsOnly, Überspringen, Beenden', () {
    test('ohne Zahl: nur „Satz fertig“, reps_done null', () {
      SessionState s = create(<SessionItem>[setsOnlyItem], now: clock());
      expect(identical(on(s, SessionEvent.tapCount), s), isTrue);
      s = on(s, SessionEvent.setDone);
      expect(s.phase, SessionPhase.finished);
      expect(resultOf(s, 0).repsDone, isNull);
    });

    test('Überspringen: skipped, nächste Übung, kein Erfolgssignal '
        '(L4-A10)', () {
      SessionState s = create(<SessionItem>[
        repsItem,
        setsOnlyItem,
      ], now: clock());
      final SessionStep step = stepSession(
        s,
        SessionEvent.skipExercise,
        clock(),
      );
      s = step.state;
      expect(step.cues, isEmpty);
      expect(s.progress[0].outcome, ItemOutcome.skipped);
      expect(s.index, 1);
      expect(s.skippedCount, 1);
      expect(
        newResults(
          create(<SessionItem>[repsItem, setsOnlyItem], now: clock()),
          s,
        ).single.outcome,
        ItemOutcome.skipped,
      );
    });

    test('Beenden: ended, Gesamtzeit eingefroren, danach wirkungslos', () {
      SessionState s = create(<SessionItem>[repsItem], now: clock());
      clock.advance(const Duration(seconds: 20));
      s = on(s, SessionEvent.end);
      expect(s.phase, SessionPhase.ended);
      expect(s.isActive, isFalse);
      clock.advance(const Duration(minutes: 3));
      expect(s.activeSecondsAt(clock()), 20);
      expect(identical(on(s, SessionEvent.end), s), isTrue);
      expect(identical(on(s, SessionEvent.tapCount), s), isTrue);
    });

    test('Doppelereignisse sind wirkungslos (gleiche Instanz)', () {
      SessionState s = create(<SessionItem>[repsItem], now: clock());
      s = on(s, SessionEvent.pause);
      expect(identical(on(s, SessionEvent.pause), s), isTrue);
      s = on(s, SessionEvent.resume);
      expect(identical(on(s, SessionEvent.resume), s), isTrue);
      expect(identical(on(s, SessionEvent.skipRest), s), isTrue);
      expect(identical(on(s, SessionEvent.start), s), isTrue);
      expect(identical(on(s, SessionEvent.dismissPain), s), isTrue);
      expect(identical(on(s, SessionEvent.acceptVariant), s), isTrue);
    });
  });

  group('Schmerz melden (L4-A12)', () {
    test('mit Variante: pausiert, Variante ersetzt den Rest, Ergebnis trägt '
        'die ausgeführte Übung, Merker Schmerz', () {
      const SessionItem withVariant = SessionItem(
        itemId: 'a',
        exerciseId: 'ex-a',
        exerciseName: 'Übung a',
        sets: 3,
        reps: 10,
        variant: variantItem,
      );
      SessionState s = create(<SessionItem>[withVariant], now: clock());
      s = on(s, SessionEvent.tapCount);
      s = on(s, SessionEvent.setDone);
      s = on(s, SessionEvent.skipRest);
      s = on(s, SessionEvent.tapCount);
      s = on(s, SessionEvent.reportPain);
      expect(s.painPrompt, isTrue);
      expect(s.isPaused, isTrue);
      s = on(s, SessionEvent.acceptVariant);
      expect(s.isPaused, isFalse);
      expect(s.painPrompt, isFalse);
      expect(s.currentTarget.exerciseId, 'ex-va');
      expect(s.count, 0);
      // Variante hat 1 Satz, 1 ist schon erledigt: noch genau einer.
      expect(s.currentProgress.setsTarget, 2);
      s = on(s, SessionEvent.tapCount);
      s = on(s, SessionEvent.setDone);
      expect(s.phase, SessionPhase.finished);
      final SessionResult r = resultOf(s, 0);
      expect(r.itemId, 'a');
      expect(r.exerciseId, 'ex-va');
      expect(r.exerciseName, 'Variante a');
      expect(s.progress.first.pain, isTrue);
      expect(s.progress.first.painDifficulty, isTrue);
      expect(s.progress.first.painSkipReason, isFalse);
    });

    test('ohne Variante: „Leichtere Variante“ wirkungslos, „Übung '
        'abbrechen“ = skipped mit Merker, „Zurück“ setzt fort', () {
      SessionState s = create(<SessionItem>[
        repsItem,
        setsOnlyItem,
      ], now: clock());
      s = on(s, SessionEvent.reportPain);
      expect(identical(on(s, SessionEvent.acceptVariant), s), isTrue);
      final SessionState back = on(s, SessionEvent.dismissPain);
      expect(back.isPaused, isFalse);
      expect(back.progress.first.pain, isFalse, reason: 'nichts gespeichert');
      s = on(s, SessionEvent.abortExercise);
      expect(s.progress.first.outcome, ItemOutcome.skipped);
      expect(s.progress.first.pain, isTrue);
      expect(s.progress.first.painSkipReason, isTrue);
      expect(s.progress.first.painDifficulty, isFalse);
      expect(s.index, 1);
      expect(s.isPaused, isFalse);
    });

    test('war schon pausiert: nach „Zurück“ bleibt pausiert', () {
      SessionState s = create(<SessionItem>[repsItem], now: clock());
      s = on(s, SessionEvent.pause);
      s = on(s, SessionEvent.reportPain);
      expect(identical(on(s, SessionEvent.resume), s), isTrue);
      s = on(s, SessionEvent.dismissPain);
      expect(s.isPaused, isTrue);
    });
  });

  group('Speichern und Wiederherstellen (L4-A13)', () {
    test('JSON-Rundlauf, Schema geprüft', () {
      SessionState s = create(
        <SessionItem>[repsItem, timedItem],
        now: clock(),
        withPacking: true,
      );
      s = on(s, const SessionEvent.togglePacked('band'));
      s = on(s, SessionEvent.start);
      s = on(s, SessionEvent.tapCount);
      final SessionState back = SessionState.fromJson(
        jsonDecode(s.toJsonString()) as Json,
      );
      expect(back, s);
      expect(back.toJsonString(), s.toJsonString());
      final Json broken = s.toJson()..['schema'] = 99;
      expect(
        () => SessionState.fromJson(broken),
        throwsA(isA<UnreadableDataException>()),
      );
    });

    test('Neustart: pausiert an der Stelle der letzten Änderung; die Zeit '
        'bis zum Neustart zählt nicht', () {
      SessionState s = create(<SessionItem>[timedItem], now: clock());
      clock.advance(const Duration(seconds: 2));
      s = on(s, SessionEvent.startTimer);
      // App wird 20 s später beendet und eine Stunde später neu gestartet.
      clock.advance(const Duration(hours: 1));
      final SessionState r = restorePaused(s);
      expect(r.isPaused, isTrue);
      expect(r.remainingMs(clock()), 30000);
      expect(r.activeSecondsAt(clock()), 2);
      expect(identical(restorePaused(r), r), isTrue);
    });
  });

  test('Session über Mitternacht (Fixture f): Starttag bleibt, Ergebnisse '
      'tragen ihn', () {
    final Map<String, dynamic> f = readLocalDayFixture(
      'f_session_over_midnight.json',
    );
    final Map<String, dynamic> start =
        f['session_start'] as Map<String, dynamic>;
    final LocalDay startDay = localDayAt(
      start['utc_instant'] as String,
      start['utc_offset'] as String,
    );
    final LocalDay expected = LocalDay.parse(
      (f['expect'] as Map<String, dynamic>)['local_day'] as String,
    );
    expect(startDay, expected);
    final DateTime t0 = DateTime.parse(start['utc_instant'] as String);
    clock.set(t0);
    SessionState s = create(
      <SessionItem>[setsOnlyItem, setsOnlyItem.copyAs('d')],
      now: clock(),
      day: startDay,
    );
    for (final dynamic r in f['results'] as List<dynamic>) {
      final DateTime at = DateTime.parse(
        (r as Map<String, dynamic>)['logged_at_local'] as String,
      );
      clock.set(at.toUtc());
      final SessionState before = s;
      s = on(s, SessionEvent.setDone);
      final SessionResult res = newResults(before, s).single;
      expect(s.startDay.toString(), r['local_day']);
      expect(res.outcome, ItemOutcome.done);
    }
    expect(s.phase, SessionPhase.finished);
    expect(s.startDay, expected);
  });
}

extension on SessionItem {
  SessionItem copyAs(String id) => SessionItem(
    itemId: id,
    exerciseId: 'ex-$id',
    sets: sets,
    reps: reps,
    durationSec: durationSec,
    pauseSec: pauseSec,
  );
}
