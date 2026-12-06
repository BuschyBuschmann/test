// Quellen-Ableitung für Heute, Pfad und Profil (F2-3b): Beispielpfad ohne
// Framework (Demo, B-40), Phasenpfad mit Framework (Plan 8.3) und der Weg
// „Einheit erledigt“ für Trainingstag, Ziel-Training, Abschluss und RTS.
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/path_derivation.dart';
import 'package:curaone/logic/path_model.dart';
import 'package:curaone/logic/path_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';

const LocalDay today = LocalDay(2026, 10, 7);

DerivedPath fromPlan(Framework? f, List<String> done) => derivePath(
  demo: false,
  framework: f,
  injuryDate: const LocalDay(2026, 9, 7),
  completedUnitIds: done,
  today: today,
);

void main() {
  final Framework fw = sampleFramework(); // ph1 und ph2, je 2 Wochen

  group('derivePath', () {
    DerivedPath demoPath(Framework? f) => derivePath(
      demo: true,
      framework: f,
      injuryDate: const LocalDay(2026, 9, 7),
      completedUnitIds: const <String>[],
      today: today,
    );

    test('Demo-Schalter: Beispielpfad, unverändert', () {
      final DerivedPath d = demoPath(null);
      expect(d.fromPlan, isFalse);
      expect(d.phaseTitle, isNull);
      // 7. Oktober ist 30 Tage nach dem 7. September: Woche 5.
      expect(d.week, 5);
      expect(d.model.today!.id, 'w5-d1');
      expect(d.unitToComplete, 'w5-d1');
      expect(d.model.phases, hasLength(3));
    });

    test('Demo-Schalter gewinnt auch bei vorhandenem Framework', () {
      final DerivedPath d = demoPath(fw);
      expect(d.fromPlan, isFalse);
      expect(d.week, 5);
    });

    test('gebunden ohne Framework (lädt noch, nicht ladbar, kein Zwischenspeicher): '
        'nie der Beispielpfad (F2-3b-R MINOR-2)', () {
      final DerivedPath d = fromPlan(null, const <String>[]);
      expect(d.available, isFalse);
      expect(d.fromPlan, isTrue);
      expect(d.model.units, isEmpty);
      expect(d.unitToComplete, isNull);
      expect(d.week, 0);
      // Kein Leerzustand „noch kein Plan“: der Plan fehlt nur noch.
      expect(d.isEmpty, isFalse);
      // Gegenprobe: Der Beispielpfad hätte Einheiten.
      expect(demoPath(null).model.units, isNotEmpty);
    });

    test('mit Framework: Phasenpfad, Kopfzeile und Einheit des Tages', () {
      final DerivedPath d = fromPlan(fw, const <String>[]);
      expect(d.fromPlan, isTrue);
      expect(d.phase, 1);
      expect(d.phaseTitle, 'Phase ph1');
      expect(d.week, 4); // 30 Tage seit Bezugsdatum, begrenzt auf 1..4
      expect(d.model.phases, hasLength(2));
      expect(d.unitToComplete, 'ph1-w1-d1');
      expect(d.model.today!.id, d.unitToComplete);
    });

    test('ohne Plan oder ohne Phasen: Leerzustand (Regel 10)', () {
      final Framework noPlan = Framework(
        patient: fw.patient,
        injury: fw.injury,
        plan: null,
        exercises: const <Exercise>[],
        treaters: const <Treater>[],
        appointments: const <Appointment>[],
        history: const <HistoryEntry>[],
      );
      for (final Framework f in <Framework>[
        noPlan,
        sampleFramework(
          plan0: plan(phases: <Phase>[], items: <PlanItem>[]),
        ),
      ]) {
        final DerivedPath d = fromPlan(f, const <String>[]);
        expect(d.isEmpty, isTrue);
        expect(d.fromPlan, isTrue);
        expect(d.week, 0);
        expect(d.phase, 0);
        expect(d.unitToComplete, isNull);
      }
    });

    test('ausgelassene Einheit ist nie erledigbar', () {
      final Framework f2 = sampleFramework(plan0: plan(currentPhaseId: 'ph2'));
      final DerivedPath d = fromPlan(f2, const <String>[]);
      expect(d.model.phases[0].tabState, PathTabState.skipped);
      expect(d.unitToComplete, 'ph2-w1-d1');
      expect(d.model.unitById('ph1-w1-d1')!.state, UnitState.skipped);
    });
  });

  group('Einheit erledigt (Abschluss-Schreibweg, Plan 8.3)', () {
    test('Trainingstag, Ziel-Training, Abschluss und RTS gleich behandelt', () {
      List<String> done = <String>[];
      final List<String> order = <String>[];
      // Phase 1 komplett, danach Phase 2 komplett, dann RTS.
      Framework f = fw;
      for (final String phaseId in <String>['ph1', 'ph2']) {
        f = sampleFramework(plan0: plan(currentPhaseId: phaseId));
        while (true) {
          final DerivedPath d = fromPlan(f, done);
          final String? id = d.unitToComplete;
          if (id == null || id == 'boss' || order.contains(id)) break;
          final UnitView u = d.model.unitById(id)!;
          if (u.kind == UnitKind.phaseEnd) {
            // Der Abschluss erledigt die Einheit `phaseEnd`, nicht eine Woche.
            expect(id, '$phaseId-end');
          }
          done = withUnitCompleted(done, id);
          order.add(id);
        }
      }
      expect(order.where((String i) => i.endsWith('-end')), <String>[
        'ph1-end',
        'ph2-end',
      ]);
      final DerivedPath rts = fromPlan(f, done);
      expect(rts.unitToComplete, 'boss');
      expect(rts.model.goalState, GoalTabState.today);
      done = withUnitCompleted(done, rts.unitToComplete);
      final DerivedPath end = fromPlan(f, done);
      expect(end.unitToComplete, isNull);
      expect(end.model.goalState, GoalTabState.done);
      expect(end.model.allPhasesDone, isTrue);
      // Wochenziel nie über 4.
      for (final WeekView w in end.model.weeks) {
        expect(w.doneCount, lessThanOrEqualTo(4));
      }
    });

    test(
      'doppelt oder ohne Einheit: unverändert; Zurücknehmen öffnet wieder',
      () {
        expect(withUnitCompleted(<String>['a'], 'a'), <String>['a']);
        expect(withUnitCompleted(<String>['a'], null), <String>['a']);
        expect(withUnitCompleted(<String>['a'], 'b'), <String>['a', 'b']);
        expect(withUnitReopened(<String>['a', 'b'], 'b'), <String>['a']);
        expect(withUnitReopened(<String>['a'], 'x'), <String>['a']);
      },
    );
  });
}
