// Abschluss nach der Einheit (Plan F2-5, Brief v3 7.8 mit E-V3-2,
// Ergänzung 4 Abschnitt 8): Zahlen, Belohnungsvariante, „Als Nächstes“, auch
// ohne Zeit; Wochenziel nie über 4.
import 'package:curaone/logic/abschluss_view.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/path_from_phases.dart';
import 'package:curaone/logic/path_view_model.dart';
import 'package:curaone/logic/session_machine.dart';
import 'package:curaone/logic/streak.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';

const LocalDay kToday = LocalDay(2026, 10, 7);
const LocalDay ref = LocalDay(2026, 9, 1);

/// Zwei Phasen zu je zwei Wochen (Phasenpfad wie im Backend-Modus): Einheiten
/// `p1-w1-d1` … `p1-w2-goal`, `p1-end`, `p2-w1-d1` … `p2-end`, `boss`.
List<Phase> phases() => <Phase>[
  phase('p1', 0, weeks: 2),
  phase('p2', 1, weeks: 2),
];

PathViewModel model(List<String> done) => PathViewModel.fromPhasePath(
  buildPathFromPhases(
    phases: phases(),
    currentPhaseId: null,
    completedUnitIds: done,
    referenceDate: ref,
    today: kToday,
  ),
);

List<String> allIds() => <String>[
  for (final u in buildPathFromPhases(
    phases: phases(),
    currentPhaseId: null,
    completedUnitIds: const <String>[],
    referenceDate: ref,
    today: ref,
  ).units)
    u.id,
];

/// Alle IDs bis einschließlich [id] (Pfadreihenfolge).
List<String> through(String id) {
  final List<String> all = allIds();
  return all.take(all.indexOf(id) + 1).toList();
}

const SessionItem a = SessionItem(itemId: 'a', exerciseId: 'ex-a', sets: 1);
const SessionItem b = SessionItem(itemId: 'b', exerciseId: 'ex-b', sets: 1);
const SessionItem c = SessionItem(itemId: 'c', exerciseId: 'ex-c', sets: 1);

/// Fertig-für-heute-Träger: [done] von drei Übungen.
SessionState checklist({required Set<String> done, String? unit}) =>
    SessionState.closedChecklist(
      sessionId: 's',
      patientId: 'p1',
      startDay: kToday,
      now: DateTime(2026, 10, 7, 12),
      streak: const StreakState(),
      planId: 'plan',
      items: const <SessionItem>[a, b, c],
      doneItemIds: done,
      unitId: unit,
    );

/// Geführte, abgeschlossene Session mit [ms] aktiver Zeit.
SessionState guided({required int ms, String? unit}) {
  SessionState s = SessionState.create(
    sessionId: 's',
    patientId: 'p1',
    startDay: kToday,
    now: DateTime(2026, 10, 7, 12),
    streakAtStart: const StreakState(),
    planId: 'plan',
    items: const <SessionItem>[a, b, c],
    withPacking: false,
  );
  for (int i = 0; i < 3; i++) {
    s = reduceSession(s, SessionEvent.setDone, DateTime(2026, 10, 7, 12));
  }
  expect(s.phase, SessionPhase.finished);
  return s.copyWith(activeMs: ms, unitId: unit);
}

AbschlussView view(SessionState s, List<String> done, {int streak = 13}) =>
    AbschlussView.fromSession(
      s,
      model: model(done),
      fallbackWeek: 5,
      streakDays: streak,
    );

void main() {
  group('Zahlen', () {
    test('geführte Session: Zeit in vollen Minuten (gerundet, mindestens 1), '
        'Übungen N von M, Streak', () {
      final List<String> done = through('p1-w1-d1');
      AbschlussView v = view(guided(ms: 19 * 60000, unit: 'p1-w1-d1'), done);
      expect(v.way, SessionWay.guided);
      expect(v.minutes, 19);
      expect(v.showsTime, isTrue);
      expect(v.doneCount, 3);
      expect(v.totalCount, 3);
      expect(v.isPartial, isFalse);
      expect(v.streakDays, 13);
      expect(view(guided(ms: 0, unit: 'p1-w1-d1'), done).minutes, 1);
      expect(view(guided(ms: 29000, unit: 'p1-w1-d1'), done).minutes, 1);
      expect(view(guided(ms: 90000, unit: 'p1-w1-d1'), done).minutes, 2);
      expect(minutesFromMs(89999), 1);
      v = view(guided(ms: 61000, unit: 'p1-w1-d1'), done);
      expect(v.minutes, 1);
    });

    test('„Fertig für heute“: keine Zeit (kein 0, kein Platzhalter); '
        'vorzeitig „1 von 3“, der Abschluss bleibt derselbe', () {
      final AbschlussView v = view(
        checklist(done: <String>{'a'}, unit: 'p1-w1-d1'),
        through('p1-w1-d1'),
      );
      expect(v.way, SessionWay.checklist);
      expect(v.minutes, isNull);
      expect(v.showsTime, isFalse);
      expect(v.doneCount, 1);
      expect(v.totalCount, 3);
      expect(v.isPartial, isTrue);
      expect(v.unitName, 'Trainingstag 1');
      expect(v.reward, AbschlussReward.weekProgress);
    });
  });

  group('Belohnung (E-V3-2)', () {
    test('Trainingstag: Wochenziel N von 4 mit „Als Nächstes“, ohne Stern', () {
      final AbschlussView v = view(
        checklist(done: <String>{'a', 'b', 'c'}, unit: 'p1-w2-d2'),
        through('p1-w2-d2'),
      );
      expect(v.reward, AbschlussReward.weekProgress);
      expect(v.unitName, 'Trainingstag 2');
      expect(v.week, 2);
      expect(v.weekDone, 2, reason: 'Woche 2: Trainingstag 1 und 2 erledigt');
      expect(v.weekTotal, 4);
      expect(v.nextName, 'Trainingstag 3');
      expect(v.weekGoalReached, isFalse);
    });

    test('drittes Training: als Nächstes das Ziel-Training', () {
      final AbschlussView v = view(
        checklist(done: <String>{'a'}, unit: 'p1-w1-d3'),
        through('p1-w1-d3'),
      );
      expect(v.weekDone, 3);
      expect(v.nextName, 'Ziel-Training');
    });

    test('Ziel-Training bei 4 von 4: „Wochenziel geschafft“, ohne Folge '
        'keine Zeile', () {
      final AbschlussView v = view(
        checklist(done: <String>{'a'}, unit: 'p1-w1-goal'),
        through('p1-w1-goal'),
      );
      expect(v.reward, AbschlussReward.weekGoal);
      expect(v.unitName, 'Ziel-Training');
      expect(v.weekDone, 4);
      expect(v.weekGoalReached, isTrue);
      expect(
        v.nextName,
        isNull,
        reason: 'Woche 2 folgt: kein Phasen-Abschluss',
      );
    });

    test('Ziel-Training einer Woche mit Phasen-Abschluss: darunter „Als '
        'Nächstes: Phasen-Abschluss“', () {
      final AbschlussView v = view(
        checklist(done: <String>{'a'}, unit: 'p1-w2-goal'),
        through('p1-w2-goal'),
      );
      expect(v.reward, AbschlussReward.weekGoal);
      expect(v.nextName, 'Phasen-Abschluss');
    });

    test('Ziel-Training ohne alle vier Trainings der Woche zählt nicht als '
        '„Wochenziel geschafft“ (Trainingstage ausgelassen)', () {
      final List<String> done = <String>[...through('p1-w1-goal')]
        ..remove('p1-w1-d1');
      final AbschlussView v = view(
        checklist(done: <String>{'a'}, unit: 'p1-w1-goal'),
        done,
      );
      expect(v.reward, AbschlussReward.weekProgress);
      expect(v.weekDone, 3);
      expect(v.weekGoalReached, isFalse);
    });

    test('Phasen-Abschluss: „Phase N geschafft“, zählt nicht fürs Wochenziel '
        '(nie über 4)', () {
      final AbschlussView v = view(
        checklist(done: <String>{'a'}, unit: 'p1-end'),
        through('p1-end'),
      );
      expect(v.reward, AbschlussReward.phaseDone);
      expect(v.phase, 1);
      expect(v.unitName, 'Phasen-Abschluss');
      expect(v.weekDone, 4);
      expect(v.nextName, isNull);
    });

    test('Return to Sport: eigene Belohnung', () {
      final AbschlussView v = view(
        checklist(done: <String>{'a'}, unit: 'boss'),
        through('boss'),
      );
      expect(v.reward, AbschlussReward.returnToSport);
      expect(v.unitName, 'Return to Sport');
      expect(v.weekDone, 4);
      expect(v.nextName, isNull);
    });

    test('Wochenziel nie über 4, auch bei vollständig erledigtem Pfad', () {
      for (final String id in allIds()) {
        final AbschlussView v = view(
          checklist(done: <String>{'a'}, unit: id),
          through(id),
        );
        expect(v.weekDone, inInclusiveRange(0, 4), reason: id);
      }
    });

    test('Einheit unbekannt (Uhr zurückgestellt, S25): Abschluss ohne '
        'Einheit und Belohnung, Woche aus der Kopfzeile', () {
      final AbschlussView v = view(checklist(done: <String>{'a'}), const []);
      expect(v.unitName, isNull);
      expect(v.week, 5);
      expect(v.reward, AbschlussReward.weekProgress);
      expect(v.nextName, isNull);
    });
  });

  test('Dokument: Rundlauf mit den neuen Feldern, ältere Dokumente lesbar', () {
    final SessionState s = checklist(
      done: <String>{'a'},
      unit: 'p1-w1-d1',
    ).copyWith(checkupStage: CheckupStage.later, checkupDay: kToday);
    final SessionState back = SessionState.fromJson(s.toJson());
    expect(back.way, SessionWay.checklist);
    expect(back.unitId, 'p1-w1-d1');
    expect(back.checkupStage, CheckupStage.later);
    expect(back.checkupDay, kToday);
    expect(back, s);
    final Map<String, Object?> old = s.toJson()
      ..remove('way')
      ..remove('unitId')
      ..remove('checkupStage')
      ..remove('checkupDay');
    final SessionState legacy = SessionState.fromJson(old);
    expect(legacy.way, SessionWay.guided);
    expect(legacy.unitId, isNull);
    expect(legacy.checkupStage, CheckupStage.pending);
    expect(legacy.checkupDay, isNull);
  });
}
