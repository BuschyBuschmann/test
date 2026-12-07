// Pfad-Sicht für v3 (Paket V3-L): Beispielpfad und Phasenpfad über dieselbe
// Schnittstelle. Feste Uhr, keine UI.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/path_from_phases.dart';
import 'package:curaone/logic/path_generator.dart';
import 'package:curaone/logic/path_model.dart';
import 'package:curaone/logic/path_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/builders.dart';
import '../support/framework_builders.dart';

// ---------- Beispielpfad ----------

/// Alle IDs des Beispielpfads bis einschließlich [id].
List<String> through(String id) {
  final int i = kSamplePath.indexWhere((PathUnit u) => u.id == id);
  return <String>[for (final PathUnit u in kSamplePath.take(i + 1)) u.id];
}

PathViewModel sample({List<String> done = const <String>[], int daysAgo = 0}) =>
    PathViewModel.fromProgress(
      computePathProgress(
        injuryDate: kToday.addDays(-daysAgo),
        today: kToday,
        completedUnitIds: done,
      ),
    );

// ---------- Phasenpfad ----------

const LocalDay ref = LocalDay(2026, 9, 1);

List<String> phaseIds(List<Phase> phases) => <String>[
  for (final PathUnit u in buildPathFromPhases(
    phases: phases,
    currentPhaseId: null,
    completedUnitIds: const <String>[],
    referenceDate: ref,
    today: ref,
  ).units)
    u.id,
];

/// Alle IDs bis einschließlich [id] (Pfadreihenfolge).
List<String> phaseThrough(List<Phase> phases, String id) {
  final List<String> all = phaseIds(phases);
  return all.take(all.indexOf(id) + 1).toList();
}

/// Alle IDs der Einheiten der Phase [phaseId] (Pfadreihenfolge, ohne Boss).
List<String> phaseIdsOf(List<Phase> phases, String phaseId) => <String>[
  for (final String id in phaseIds(phases))
    if (id.startsWith('$phaseId-')) id,
];

PathViewModel phased(
  List<Phase> phases, {
  String? current,
  List<String> done = const <String>[],
  LocalDay? today,
}) => PathViewModel.fromPhasePath(
  buildPathFromPhases(
    phases: phases,
    currentPhaseId: current,
    completedUnitIds: done,
    referenceDate: ref,
    today: today ?? ref,
  ),
);

List<Phase> phasesOf(List<int> weeks) => <Phase>[
  for (int i = 0; i < weeks.length; i++) phase('p${i + 1}', i, weeks: weeks[i]),
];

/// Invarianten der Reiter (B-38, E-V3-7, B-37).
void _expectTabInvariants(PathViewModel v) {
  expect(v.tabs.last.isGoal, isTrue);
  expect(v.tabs.last.state, isNot(PathTabState.skipped));
  for (final PhaseView p in v.phases) {
    if (p.isComplete) {
      expect(
        p.tabState,
        isNot(PathTabState.skipped),
        reason: 'phase ${p.number}',
      );
    }
    if (v.today != null && p.units.any((UnitView u) => u.id == v.today!.id)) {
      expect(p.tabState, isNot(PathTabState.skipped), reason: 'heutige Phase');
    }
  }
  final int start = v.startTabIndex;
  expect(v.tabs[start].state, isNot(PathTabState.skipped));
  expect(v.tabs[start].state, isNot(PathTabState.locked));
}

void main() {
  group('Beispielpfad: heutige und nächste Einheit', () {
    test(
      'Start: Trainingstag 1, danach Trainingstag 2, Wochenziel 0 von 4',
      () {
        final PathViewModel v = sample();
        expect(v.today!.id, 'w1-d1');
        expect(v.today!.name, S.unitTrainingDay(1));
        expect(v.today!.state, UnitState.today);
        expect(v.next!.id, 'w1-d2');
        expect(v.next!.name, S.unitTrainingDay(2));
        expect(v.weekGoalWeek, 1);
        expect(v.weekGoalDone, 0);
        expect(v.weekGoalTotal, 4);
        expect(v.weekGoalReached, isFalse);
        expect(v.lastReward, isNull);
        expect(v.isEmpty, isFalse);
      },
    );

    test(
      'Tag 1, 2, 3 und Ziel-Training in Folge: Zähler 1 bis 3, dann Ziel',
      () {
        final List<(String, String, String, int)> steps =
            <(String, String, String, int)>[
              // erledigt bis, heute, nächste, Zähler
              ('w1-d1', 'w1-d2', 'w1-d3', 1),
              ('w1-d2', 'w1-d3', 'w1-goal', 2),
              ('w1-d3', 'w1-goal', 'w2-d1', 3),
            ];
        for (final (String upTo, String t, String n, int c) in steps) {
          final PathViewModel v = sample(done: through(upTo));
          expect(v.today!.id, t, reason: upTo);
          expect(v.next!.id, n, reason: upTo);
          expect(v.weekGoalDone, c, reason: upTo);
          expect(v.weekGoalReached, isFalse, reason: upTo);
        }
        expect(sample(done: through('w1-d3')).today!.name, S.unitGoalTraining);
      },
    );

    test(
      'nach dem Ziel-Training: neue Woche beginnt bei 0, Belohnung Stern',
      () {
        final PathViewModel v = sample(done: through('w1-goal'));
        expect(v.today!.id, 'w2-d1');
        expect(v.weekGoalWeek, 2);
        expect(v.weekGoalDone, 0);
        expect(v.lastReward!.kind, RewardKind.star);
        expect(v.lastReward!.unit.id, 'w1-goal');
        expect(v.lastReward!.weekDone, 4);
        expect(v.lastReward!.weekGoalReached, isTrue);
        expect(v.lastReward!.next!.id, 'w2-d1');
      },
    );

    test('Trainingstag erledigt: keine Belohnung, Zähler der Woche', () {
      final PathViewModel v = sample(done: through('w1-d2'));
      expect(v.lastReward!.kind, RewardKind.none);
      expect(v.lastReward!.weekDone, 2);
      expect(v.lastReward!.next!.id, 'w1-d3');
    });

    test('Ziel-Training mit folgendem Phasen-Abschluss (Woche 4)', () {
      final PathViewModel v = sample(done: through('w4-d3'));
      expect(v.today!.id, 'w4-goal');
      expect(v.next!.id, 'p1-end');
      expect(v.next!.name, S.unitPhaseEnd);
      expect(v.weekGoalDone, 3);

      final PathViewModel g = sample(done: through('w4-goal'));
      expect(g.today!.id, 'p1-end');
      expect(g.today!.name, S.unitPhaseEnd);
      expect(g.next!.id, 'w5-d1');
      expect(g.weekGoalWeek, 4);
      expect(g.weekGoalDone, 4);
      expect(g.weekGoalReached, isTrue);
      expect(g.lastReward!.kind, RewardKind.star);
      expect(g.lastReward!.next!.id, 'p1-end');

      final PathViewModel e = sample(done: through('p1-end'));
      expect(e.today!.id, 'w5-d1');
      expect(e.weekGoalWeek, 5);
      expect(e.weekGoalDone, 0);
      expect(e.lastReward!.kind, RewardKind.trophy);
      expect(e.lastReward!.phase, 1);
    });

    test('Wochenziel nie über 4 und bei Phasen-Abschluss/RTS genau 4', () {
      for (int i = 0; i <= kSamplePath.length; i++) {
        final PathViewModel v = sample(
          done: <String>[for (final PathUnit u in kSamplePath.take(i)) u.id],
        );
        expect(v.weekGoalDone, inInclusiveRange(0, 4), reason: 'Stand $i');
        final UnitView? t = v.today;
        if (t != null &&
            (t.kind == UnitKind.phaseEnd || t.kind == UnitKind.boss)) {
          expect(v.weekGoalDone, 4, reason: t.id);
        }
        if (t == null) expect(v.weekGoalDone, 4);
      }
    });
  });

  group('Beispielpfad: Woche 12 mit Ziel-Training, Phasen-Abschluss, RTS', () {
    test('Schritt für Schritt', () {
      // Ziel-Training steht an.
      PathViewModel v = sample(done: through('w12-d3'));
      expect(v.today!.id, 'w12-goal');
      expect(v.next!.id, 'p3-end');
      expect(v.weekGoalDone, 3);
      expect(v.startTabIndex, 2);
      expect(v.goalState, GoalTabState.locked);

      // Nach dem Ziel-Training: 4 von 4, Phasen-Abschluss heute, RTS danach.
      v = sample(done: through('w12-goal'));
      expect(v.today!.id, 'p3-end');
      expect(v.next!.id, 'boss');
      expect(v.weekGoalWeek, 12);
      expect(v.weekGoalDone, 4);
      expect(v.weekGoalReached, isTrue);
      expect(v.lastReward!.kind, RewardKind.star);
      expect(v.lastReward!.weekDone, 4);
      expect(v.startTabIndex, 2);
      expect(v.goalState, GoalTabState.locked);

      // Nach dem Phasen-Abschluss: RTS heute, Wochenziel bleibt 4 von 4.
      v = sample(done: through('p3-end'));
      expect(v.today!.id, 'boss');
      expect(v.today!.name, S.unitBoss);
      expect(v.next, isNull);
      expect(v.weekGoalDone, 4);
      expect(v.lastReward!.kind, RewardKind.trophy);
      expect(v.lastReward!.phase, 3);
      expect(v.lastReward!.next!.id, 'boss');
      expect(v.goalState, GoalTabState.today);
      expect(v.startTabIndex, 3);
      expect(v.tabs.last.isGoal, isTrue);
      expect(v.tabs.last.state, PathTabState.current);
      expect(
        v.tabs.take(3).map((PathTab t) => t.state),
        everyElement(PathTabState.done),
      );

      // Nach RTS: Endfall, letzte Woche, 4 von 4.
      v = sample(done: through('boss'));
      expect(v.today, isNull);
      expect(v.next, isNull);
      expect(v.weekGoalWeek, 12);
      expect(v.weekGoalDone, 4);
      expect(v.lastReward!.kind, RewardKind.trophy);
      expect(v.lastReward!.unit.id, 'boss');
      expect(v.lastReward!.next, isNull);
      expect(v.goalState, GoalTabState.done);
      expect(v.startTabIndex, 3);
      expect(v.tabs.last.state, PathTabState.done);
    });
  });

  group('Beispielpfad: Zustände, Kalender, Knoten', () {
    test('kalendarisch erledigte Vorwochen (Woche 5)', () {
      final PathViewModel v = sample(daysAgo: 28);
      expect(v.calendarWeek, 5);
      expect(v.today!.id, 'w5-d1');
      expect(v.weekGoalWeek, 5);
      expect(v.weekGoalDone, 0);
      expect(v.phases[0].tabState, PathTabState.done);
      expect(v.phases[1].tabState, PathTabState.current);
      expect(v.phases[2].tabState, PathTabState.locked);
      expect(v.startTabIndex, 1);
      for (final WeekView w in v.phases[0].weeks) {
        expect(w.nodeState, UnitState.done);
        expect(w.doneCount, 4);
      }
      expect(v.phases[0].end.state, UnitState.done);
      expect(v.lastReward!.unit.id, 'p1-end');
    });

    test(
      'Zähler in Woche mit kalendarischem Stand und erledigten Trainings',
      () {
        final PathViewModel v = sample(
          daysAgo: 28,
          done: <String>['w5-d1', 'w5-d2'],
        );
        expect(v.today!.id, 'w5-d3');
        expect(v.weekGoalDone, 2);
      },
    );

    test('Wochenziel 0 bis 4 von 4', () {
      final List<String> ids = <String>['w3-d1', 'w3-d2', 'w3-d3', 'w3-goal'];
      for (int n = 0; n <= 4; n++) {
        final PathViewModel v = sample(daysAgo: 14, done: ids.take(n).toList());
        if (n < 4) {
          expect(v.weekGoalWeek, 3);
          expect(v.weekGoalDone, n);
        } else {
          expect(v.weekGoalWeek, 4);
          expect(v.weekGoalDone, 0);
        }
      }
    });

    test('Knoten erledigt nur mit Ziel-Training', () {
      PathViewModel v = sample(done: through('w1-d3'));
      WeekView w1 = v.phases[0].weeks[0];
      expect(w1.doneCount, 3);
      expect(w1.nodeState, UnitState.today);
      expect(w1.goal.state, UnitState.today);
      v = sample(done: through('w1-goal'));
      w1 = v.phases[0].weeks[0];
      expect(w1.nodeState, UnitState.done);
      expect(v.phases[0].weeks[1].nodeState, UnitState.today);
      expect(v.phases[0].weeks[2].nodeState, UnitState.open);
    });

    test('Zustände der Einheiten: offen, heute, erledigt', () {
      final PathViewModel v = sample(done: through('w1-d1'));
      final WeekView w = v.phases[0].weeks[0];
      expect(w.days.map((UnitView u) => u.state), <UnitState>[
        UnitState.done,
        UnitState.today,
        UnitState.open,
      ]);
      expect(w.days.map((UnitView u) => u.unit.dayNumber), <int>[1, 2, 3]);
      expect(w.goal.state, UnitState.open);
      expect(v.phases[0].end.state, UnitState.open);
      expect(v.boss!.state, UnitState.open);
    });

    test('Phasen, Wochennummern und Reiter', () {
      final PathViewModel v = sample();
      expect(v.phases, hasLength(3));
      expect(v.tabs, hasLength(4));
      expect(v.phases.map((PhaseView p) => p.weekCount), <int>[4, 4, 4]);
      expect(v.phases[1].weekNumbers, <int>[5, 6, 7, 8]);
      expect(v.phases[1].firstWeek, 5);
      expect(v.phases[2].firstWeek, 9);
      expect(v.phases[1].endAfterWeek, 8);
      expect(v.phases.any((PhaseView p) => p.tooLong), isFalse);
      expect(v.tabs.map((PathTab t) => t.state), <PathTabState>[
        PathTabState.current,
        PathTabState.locked,
        PathTabState.locked,
        PathTabState.locked,
      ]);
      expect(v.tabs.map((PathTab t) => t.phase), <int?>[1, 2, 3, null]);
      expect(v.weeks, hasLength(12));
      expect(v.units, hasLength(52));
    });

    test('Belohnung nach ID', () {
      final PathViewModel v = sample(done: through('p1-end'));
      expect(v.rewardFor('w2-d1'), isNotNull);
      expect(v.rewardFor('gibt-es-nicht'), isNull);
      expect(v.rewardFor('w1-goal')!.kind, RewardKind.star);
      expect(v.rewardFor('p1-end')!.kind, RewardKind.trophy);
      expect(v.rewardFor('w1-d3')!.kind, RewardKind.none);
      expect(v.unitById('boss')!.kind, UnitKind.boss);
      expect(v.unitById('nope'), isNull);
    });
  });

  group('Phasenpfad', () {
    test('Phasen mit 3, 5 und 13 Wochen: Wochenzahl, Nummern, „zu lang“', () {
      final List<Phase> ph = phasesOf(<int>[3, 5, 13]);
      final PathViewModel v = phased(ph, current: 'p1');
      expect(v.phases.map((PhaseView p) => p.weekCount), <int>[3, 5, 13]);
      expect(v.phases.map((PhaseView p) => p.firstWeek), <int>[1, 4, 9]);
      expect(v.phases[0].weekNumbers, <int>[1, 2, 3]);
      expect(v.phases[1].weekNumbers, <int>[4, 5, 6, 7, 8]);
      expect(v.phases[2].weekNumbers.first, 9);
      expect(v.phases[2].weekNumbers.last, 21);
      expect(v.phases.map((PhaseView p) => p.tooLong), <bool>[
        false,
        false,
        true,
      ]);
      expect(v.phases.map((PhaseView p) => p.endAfterWeek), <int>[3, 8, 21]);
      expect(v.tabs, hasLength(4));
    });

    test('12 Wochen sind nicht zu lang', () {
      final PathViewModel v = phased(phasesOf(<int>[12]), current: 'p1');
      expect(v.phases.single.tooLong, isFalse);
    });

    test('Phase ohne Wochen', () {
      final List<Phase> ph = phasesOf(<int>[2, 0, 3]);
      final PathViewModel v = phased(ph, current: 'p1');
      expect(v.phases, hasLength(3));
      expect(v.phases[1].weekCount, 0);
      expect(v.phases[1].weekNumbers, isEmpty);
      expect(v.phases[1].weeks, isEmpty);
      expect(v.phases[1].tooLong, isFalse);
      expect(v.phases[1].firstWeek, 3);
      expect(v.phases[1].endAfterWeek, 2);
      expect(v.phases[2].firstWeek, 3);
      expect(v.phases[2].weekNumbers, <int>[3, 4, 5]);
      expect(v.tabs, hasLength(4));

      // Aktuelle Phase ohne Wochen: heute ist ihr Phasen-Abschluss.
      final PathViewModel m = phased(
        ph,
        current: 'p2',
        done: phaseThrough(ph, 'p1-end'),
      );
      expect(m.today!.id, 'p2-end');
      expect(m.today!.name, S.unitPhaseEnd);
      expect(m.startTabIndex, 1);
      expect(m.tabs.map((PathTab t) => t.state), <PathTabState>[
        PathTabState.done,
        PathTabState.current,
        PathTabState.locked,
        PathTabState.locked,
      ]);
    });

    test('Pfad ganz ohne Wochen und am Anfang ohne Wochen', () {
      final PathViewModel a = phased(phasesOf(<int>[0, 0]), current: 'p1');
      expect(a.today!.id, 'p1-end');
      expect(a.weekGoalDone, 0);
      expect(a.weekGoalWeek, 0);
      expect(a.weeks, isEmpty);
      expect(a.phases[0].endAfterWeek, 0);
      expect(a.startTabIndex, 0);

      final PathViewModel b = phased(phasesOf(<int>[0, 2]), current: 'p2');
      expect(b.phases[0].weekCount, 0);
      expect(b.phases[1].firstWeek, 1);
      expect(b.today!.id, 'p2-w1-d1');
    });

    test('Leerzustand ohne Phasen', () {
      final PathViewModel v = PathViewModel.fromPhasePath(PhasePath.empty);
      expect(v.isEmpty, isTrue);
      expect(v.phases, isEmpty);
      expect(v.tabs, isEmpty);
      expect(v.today, isNull);
      expect(v.weekGoalDone, 0);
      expect(v.lastReward, isNull);
    });

    test(
      'Einheiten heute und nächste, Wochenziel nur aus completedUnitIds',
      () {
        final List<Phase> ph = phasesOf(<int>[2, 2]);
        PathViewModel v = phased(ph, current: 'p1');
        expect(v.today!.id, 'p1-w1-d1');
        expect(v.next!.id, 'p1-w1-d2');
        expect(v.weekGoalDone, 0);

        // Kalender allein erledigt im Phasenpfad nichts.
        v = phased(ph, current: 'p1', today: ref.addDays(30));
        expect(v.today!.id, 'p1-w1-d1');
        expect(v.weekGoalDone, 0);
        expect(v.phases[0].weeks[0].nodeState, UnitState.today);

        v = phased(ph, current: 'p1', done: phaseThrough(ph, 'p1-w1-d2'));
        expect(v.today!.id, 'p1-w1-d3');
        expect(v.next!.id, 'p1-w1-goal');
        expect(v.weekGoalDone, 2);

        v = phased(ph, current: 'p1', done: phaseThrough(ph, 'p1-w1-d3'));
        expect(v.today!.name, S.unitGoalTraining);
        expect(v.weekGoalDone, 3);

        v = phased(ph, current: 'p1', done: phaseThrough(ph, 'p1-w1-goal'));
        expect(v.today!.id, 'p1-w2-d1');
        expect(v.weekGoalWeek, 2);
        expect(v.weekGoalDone, 0);
        expect(v.lastReward!.kind, RewardKind.star);
      },
    );

    test('Phasen-Abschluss zählt nicht zum Wochenziel', () {
      final List<Phase> ph = phasesOf(<int>[2, 2]);
      final PathViewModel v = phased(
        ph,
        current: 'p1',
        done: phaseThrough(ph, 'p1-w2-goal'),
      );
      expect(v.today!.id, 'p1-end');
      expect(v.weekGoalWeek, 2);
      expect(v.weekGoalDone, 4);
      expect(v.weekGoalReached, isTrue);
      expect(v.next!.id, 'p2-w1-d1');
    });

    test(
      'Zwischen zwei Phasen: keine heutige Einheit, Wochenziel der Phase',
      () {
        final List<Phase> ph = phasesOf(<int>[2, 2]);
        final PathViewModel v = phased(
          ph,
          current: 'p1',
          done: phaseThrough(ph, 'p1-end'),
        );
        expect(v.today, isNull);
        expect(v.next, isNull);
        expect(v.weekGoalWeek, 2);
        expect(v.weekGoalDone, 4);
        expect(v.startTabIndex, 0);
        expect(v.tabs.first.state, PathTabState.current);
        expect(v.goalState, GoalTabState.locked);
        expect(v.lastReward!.kind, RewardKind.trophy);
        expect(v.lastReward!.phase, 1);
      },
    );

    test('Woche 12 mit Ziel-Training, Phasen-Abschluss und RTS', () {
      final List<Phase> ph = phasesOf(<int>[4, 4, 4]);
      PathViewModel v = phased(
        ph,
        current: 'p3',
        done: phaseThrough(ph, 'p3-w4-d3'),
      );
      expect(v.today!.id, 'p3-w4-goal');
      expect(v.next!.id, 'p3-end');
      expect(v.weekGoalWeek, 12);
      expect(v.weekGoalDone, 3);

      v = phased(ph, current: 'p3', done: phaseThrough(ph, 'p3-w4-goal'));
      expect(v.today!.id, 'p3-end');
      expect(v.next!.id, 'boss');
      expect(v.weekGoalDone, 4);
      expect(v.lastReward!.kind, RewardKind.star);
      expect(v.goalState, GoalTabState.locked);
      expect(v.startTabIndex, 2);

      v = phased(ph, current: 'p3', done: phaseThrough(ph, 'p3-end'));
      expect(v.today!.id, 'boss');
      expect(v.next, isNull);
      expect(v.weekGoalDone, 4);
      expect(v.lastReward!.kind, RewardKind.trophy);
      expect(v.goalState, GoalTabState.today);
      expect(v.startTabIndex, 3);
      expect(v.tabs.map((PathTab t) => t.state), <PathTabState>[
        PathTabState.done,
        PathTabState.done,
        PathTabState.done,
        PathTabState.current,
      ]);

      v = phased(ph, current: 'p3', done: phaseThrough(ph, 'boss'));
      expect(v.today, isNull);
      expect(v.weekGoalWeek, 12);
      expect(v.weekGoalDone, 4);
      expect(v.goalState, GoalTabState.done);
      expect(v.startTabIndex, 3);
      expect(v.tabs.last.state, PathTabState.done);
      expect(v.lastReward!.unit.id, 'boss');
    });

    test('RTS bleibt gesperrt, solange eine frühere Phase aktuell ist', () {
      final List<Phase> ph = phasesOf(<int>[2, 2]);
      final PathViewModel v = phased(
        ph,
        current: 'p1',
        done: phaseThrough(ph, 'p1-end'),
      );
      expect(v.boss!.state, UnitState.open);
      expect(v.goalState, GoalTabState.locked);
      expect(v.tabs.last.state, PathTabState.locked);
    });

    test('ausgelassene Tage früherer Phasen (UI-V3-85, B-38)', () {
      final List<Phase> ph = phasesOf(<int>[2, 2, 2]);
      // Phase 1: nur Tag 1 und 2 der ersten Woche erledigt; Physio schaltet
      // Phase 2 vor.
      final PathViewModel v = phased(
        ph,
        current: 'p2',
        done: <String>['p1-w1-d1', 'p1-w1-d2'],
      );
      expect(v.today!.id, 'p2-w1-d1');
      expect(v.startTabIndex, 1);
      final WeekView w1 = v.phases[0].weeks[0];
      expect(w1.days.map((UnitView u) => u.state), <UnitState>[
        UnitState.done,
        UnitState.done,
        UnitState.skipped,
      ]);
      expect(w1.goal.state, UnitState.skipped);
      expect(w1.nodeState, UnitState.skipped);
      expect(w1.doneCount, 2);
      expect(v.phases[0].end.state, UnitState.skipped);
      // Nicht vollständig erledigt: nie „geschafft“, sondern `skipped`,
      // teilweise erledigt.
      expect(v.phases[0].tabState, PathTabState.skipped);
      expect(v.phases[0].partlyDone, isTrue);
      expect(v.phases[0].isComplete, isFalse);
      expect(v.phases[1].tabState, PathTabState.current);
      expect(v.phases[1].partlyDone, isFalse);
      expect(v.phases[2].tabState, PathTabState.locked);
      expect(v.tabs.map((PathTab t) => t.state), <PathTabState>[
        PathTabState.skipped,
        PathTabState.current,
        PathTabState.locked,
        PathTabState.locked,
      ]);
      expect(v.allPhasesDone, isFalse);
      expect(v.phasesDoneCount, 0);
      // Wochenziel bezieht sich auf die heutige Woche, nicht auf Ausgelassenes.
      expect(v.weekGoalWeek, 3);
      expect(v.weekGoalDone, 0);
    });

    test('vor der aktiven Phase: ausgelassen, teilweise, geschafft', () {
      final List<Phase> ph = phasesOf(<int>[1, 1, 1, 1]);
      // Phase 1 nichts, Phase 2 teilweise, Phase 3 vollständig; Phase 4 aktiv.
      final PathViewModel v = phased(
        ph,
        current: 'p4',
        done: <String>['p2-w1-d1', ...phaseIdsOf(ph, 'p3')],
      );
      expect(v.tabs.map((PathTab t) => t.state), <PathTabState>[
        PathTabState.skipped,
        PathTabState.skipped,
        PathTabState.done,
        PathTabState.current,
        PathTabState.locked,
      ]);
      expect(v.phases[0].partlyDone, isFalse); // ausgelassen
      expect(v.phases[1].partlyDone, isTrue); // teilweise
      expect(v.phases[2].partlyDone, isFalse); // geschafft
      expect(v.phases[2].isComplete, isTrue);
      expect(v.phasesDoneCount, 1);
      expect(v.allPhasesDone, isFalse);
      // Der Reiter „Ziel“ ist nie `skipped`.
      expect(v.tabs.last.isGoal, isTrue);
      expect(v.tabs.last.state, PathTabState.locked);
      expect(v.goalState, GoalTabState.locked);
    });

    test('Phase nach der aktiven bleibt locked, auch wenn vollständig erledigt '
        '(UI-V3-85)', () {
      final List<Phase> ph = phasesOf(<int>[2, 2, 2]);
      final PathViewModel v = phased(
        ph,
        current: 'p1',
        done: phaseIdsOf(ph, 'p3'),
      );
      expect(v.today!.id, 'p1-w1-d1');
      expect(v.phases[2].isComplete, isTrue);
      expect(v.phases[2].tabState, PathTabState.locked);
      expect(v.tabs[2].state, PathTabState.locked);
      expect(v.phases[2].outcome, PhaseOutcome.open);
      expect(v.phases[2].partlyDone, isFalse);
      expect(v.tabs[1].state, PathTabState.locked);
      expect(v.tabs.last.state, PathTabState.locked);
      expect(v.allPhasesDone, isFalse);
      _expectTabInvariants(v);
    });

    test('PhaseOutcome: geschafft, teilweise, ausgelassen, offen', () {
      final List<Phase> ph = phasesOf(<int>[1, 1, 1, 1]);
      final PathViewModel v = phased(
        ph,
        current: 'p4',
        done: <String>['p2-w1-d1', ...phaseIdsOf(ph, 'p3')],
      );
      expect(v.phases.map((PhaseView p) => p.outcome), <PhaseOutcome>[
        PhaseOutcome.skipped,
        PhaseOutcome.partial,
        PhaseOutcome.done,
        PhaseOutcome.open,
      ]);
      // Aktuelle Phase mit erledigter Einheit: teilweise, nie „ausgelassen“.
      final PathViewModel w = phased(
        ph,
        current: 'p1',
        done: <String>['p1-w1-d1'],
      );
      expect(w.phases[0].outcome, PhaseOutcome.partial);
      expect(w.phases[0].partlyDone, isFalse);
    });

    test(
      'Wochenmarkierung: ausgelassen, teilweise, Vorrang erledigt/heute',
      () {
        final List<Phase> ph = phasesOf(<int>[3, 1]);
        // Phase 1: Woche 1 nichts, Woche 2 zwei Tage, Woche 3 alles erledigt;
        // Phase 2 aktiv.
        final PathViewModel v = phased(
          ph,
          current: 'p2',
          done: <String>[
            'p1-w2-d1',
            'p1-w2-d2',
            'p1-w3-d1',
            'p1-w3-d2',
            'p1-w3-d3',
            'p1-w3-goal',
          ],
        );
        final List<WeekView> w = v.phases[0].weeks;
        expect(w[0].mark, WeekMark.skipped);
        expect(w[1].mark, WeekMark.partial);
        expect(w[2].goalReached, isTrue);
        expect(w[2].mark, WeekMark.none);
        // Heutige Woche: nie markiert.
        expect(v.phases[1].weeks.single.hasToday, isTrue);
        expect(v.phases[1].weeks.single.mark, WeekMark.none);
      },
    );

    test('Ziel-Reiter nie skipped; RTS startbar trotz ausgelassener Phase', () {
      final List<Phase> ph = phasesOf(<int>[1, 1]);
      // Phase 2 aktuell und vollständig erledigt, Phase 1 übersprungen.
      PathViewModel v = phased(ph, current: 'p2', done: phaseIdsOf(ph, 'p2'));
      expect(v.today!.id, 'boss');
      expect(v.goalState, GoalTabState.today);
      expect(v.tabs.last.state, PathTabState.current);
      expect(v.tabs.first.state, PathTabState.skipped);
      expect(v.allPhasesDone, isFalse);
      expect(v.phasesDoneCount, 1);

      // Nach RTS: Ziel geschafft, aber nicht „alle Phasen geschafft“.
      v = phased(
        ph,
        current: 'p2',
        done: <String>[...phaseIdsOf(ph, 'p2'), 'boss'],
      );
      expect(v.tabs.last.state, PathTabState.done);
      expect(v.tabs.first.state, PathTabState.skipped);
      expect(v.allPhasesDone, isFalse);

      // Alles erledigt: alle Phasen geschafft.
      v = phased(
        ph,
        current: 'p2',
        done: <String>[...phaseIdsOf(ph, 'p1'), ...phaseIdsOf(ph, 'p2')],
      );
      expect(v.tabs.map((PathTab t) => t.state), <PathTabState>[
        PathTabState.done,
        PathTabState.done,
        PathTabState.current,
      ]);
      expect(v.allPhasesDone, isTrue);
      expect(v.phasesDoneCount, 2);
    });

    test('F2-3b-K: RTS erledigt, Physio schaltet zurück: Phase der heutigen '
        'Einheit bleibt aktiv, nie skipped (E-V3-7, B-37)', () {
      final List<Phase> ph = phasesOf(<int>[1, 1]);
      final PathViewModel v = phased(
        ph,
        current: 'p1',
        done: <String>[...phaseIdsOf(ph, 'p2'), 'boss'],
      );
      expect(v.today!.id, 'p1-w1-d1');
      expect(v.goalState, GoalTabState.done);
      expect(v.tabs.first.state, PathTabState.current);
      expect(v.phases[0].tabState, PathTabState.current);
      expect(v.startTabIndex, 0);
      expect(v.tabs.last.state, PathTabState.done);
      // Phase 2 ist vollständig erledigt, liegt aber nach der aktiven Phase:
      // Gesperrt zählt nicht als geschafft (Ziel-Karte, F2-4b1-K).
      expect(v.phasesDoneCount, 0);
      expect(v.allPhasesDone, isFalse);
      expect(v.phases[1].countsAsDone, isFalse);
      // sie bleibt gesperrt und sagt nichts über ein Ergebnis.
      expect(v.phases[1].isComplete, isTrue);
      expect(v.tabs[1].state, PathTabState.locked);
      expect(v.phases[1].outcome, PhaseOutcome.open);
      expect(v.weekGoalWeek, v.today!.week);
      _expectTabInvariants(v);
    });

    test('F2-3b-K: Beispielpfad mit RTS erledigt, Kalenderwoche fällt zurück: '
        'Phase der heutigen Einheit nicht skipped (B-40)', () {
      final PathViewModel v = sample(done: <String>['boss']);
      expect(v.today!.id, 'w1-d1');
      expect(v.goalState, GoalTabState.done);
      expect(v.tabs.first.state, PathTabState.current);
      expect(v.startTabIndex, 0);
      expect(v.tabs.last.state, PathTabState.done);
      _expectTabInvariants(v);
    });

    test('F2-3b-K: Invarianten über viele Zustände (nie skipped bei '
        'isComplete, Ziel-Reiter nie skipped, heutige Phase nie skipped)', () {
      final List<Phase> ph = phasesOf(<int>[1, 2, 1]);
      final List<String> all = phaseIds(ph);
      int n = 0;
      for (final String cur in <String?>['p1', 'p2', 'p3', 'x'].cast()) {
        for (int mask = 0; mask < 64; mask++) {
          // Deterministische Teilmengen: jede Einheit, deren Index-Bit passt.
          final List<String> done = <String>[
            for (int i = 0; i < all.length; i++)
              if (((mask * 2654435761 + i * 40503) >> (i % 7)) & 1 == 1) all[i],
          ];
          _expectTabInvariants(phased(ph, current: cur, done: done));
          n++;
        }
      }
      expect(n, 256);
    });

    test('Abschluss erledigt, Wochenziel unverändert (B-23, RF-B2)', () {
      final List<Phase> ph = phasesOf(<int>[2, 2]);
      final List<String> beforeEnd = phaseThrough(ph, 'p2-w2-goal');
      final PathViewModel a = phased(ph, current: 'p2', done: beforeEnd);
      expect(a.today!.id, 'p2-end');
      expect(a.weekGoalDone, 4);
      expect(a.weekGoalReached, isTrue);

      final PathViewModel b = phased(
        ph,
        current: 'p2',
        done: <String>[...beforeEnd, 'p2-end'],
      );
      expect(b.today!.id, 'boss');
      expect(b.phases[1].end.state, UnitState.done);
      // Der Abschluss trägt die Woche 4, zählt aber nicht mit.
      expect(b.weekGoalDone, 4);
      expect(b.weekGoalDone, a.weekGoalDone);
      expect(b.phases[1].weeks.last.doneCount, 4);
      expect(b.rewardFor('p2-end')!.weekDone, 4);
      expect(b.rewardFor('p2-end')!.kind, RewardKind.trophy);

      // RTS ändert die Zählung ebenfalls nicht; nie über 4.
      final PathViewModel c = phased(
        ph,
        current: 'p2',
        done: <String>[...beforeEnd, 'p2-end', 'boss'],
      );
      expect(c.weekGoalDone, 4);
      for (final WeekView w in c.weeks) {
        expect(w.doneCount, lessThanOrEqualTo(kWeekGoalTotal));
      }
      expect(c.weekGoalDone, lessThanOrEqualTo(c.weekGoalTotal));
      expect(c.rewardFor('boss')!.weekDone, 4);

      // Abschluss einer Phase mitten im Pfad: Wochenziel der nächsten Woche
      // bleibt 0 von 4.
      final PathViewModel d = phased(
        ph,
        current: 'p2',
        done: phaseThrough(ph, 'p1-end'),
      );
      expect(d.today!.id, 'p2-w1-d1');
      expect(d.weekGoalDone, 0);
    });

    test('5 und mehr Phasen: Reiter und Startreiter', () {
      final List<Phase> ph = phasesOf(<int>[2, 2, 2, 2, 2, 2]);
      PathViewModel v = phased(ph, current: 'p4');
      expect(v.phases, hasLength(6));
      expect(v.tabs, hasLength(7));
      expect(v.startTabIndex, 3);
      // Nichts erledigt und Phase 4 aktiv: Phasen 1 bis 3 sind ausgelassen.
      expect(v.tabs.map((PathTab t) => t.state), <PathTabState>[
        PathTabState.skipped,
        PathTabState.skipped,
        PathTabState.skipped,
        PathTabState.current,
        PathTabState.locked,
        PathTabState.locked,
        PathTabState.locked,
      ]);
      expect(v.phases[3].firstWeek, 7);
      expect(v.phases[3].weekNumbers, <int>[7, 8]);
      expect(v.today!.id, 'p4-w1-d1');

      v = phased(ph, current: 'p6', done: phaseThrough(ph, 'p6-end'));
      expect(v.today!.id, 'boss');
      expect(v.startTabIndex, 6);
      expect(v.tabs.last.isGoal, isTrue);
    });

    test('unbekannte aktuelle Phase: erste Phase', () {
      final PathViewModel v = phased(phasesOf(<int>[2, 2]), current: 'x');
      expect(v.startTabIndex, 0);
      expect(v.today!.id, 'p1-w1-d1');
    });
  });
}
