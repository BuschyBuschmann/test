import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/injury_history.dart';
import 'package:flutter_test/flutter_test.dart';

InjuryRecord rec(
  String id,
  LocalDay start, {
  LocalDay? end,
  int training = 0,
  List<Phase> phases = const <Phase>[],
  String? current,
}) => InjuryRecord(
  injuryId: id,
  label: 'V$id',
  startedOn: start,
  closedOn: end,
  trainingDays: training,
  phases: phases,
  currentPhaseId: current,
);

void main() {
  const LocalDay today = LocalDay(2026, 12, 21);

  test('abgeschlossen: Beginn und Abschlusstag zählen mit', () {
    final InjurySummary s = summarizeInjury(
      rec(
        'a',
        const LocalDay(2026, 11, 3),
        end: const LocalDay(2026, 12, 19),
        training: 31,
      ),
      today,
    );
    expect(s.durationDays, 47);
    expect(s.trainingPercent, 66);
    expect(s.isActive, isFalse);
    expect(s.endDay, const LocalDay(2026, 12, 19));
    expect(s.spansYears, isFalse);
  });

  test('laufend: bis heute, 31 von 50 Tagen = 62 %', () {
    final InjurySummary s = summarizeInjury(
      rec('a', today.addDays(-49), training: 31),
      today,
    );
    expect(s.durationDays, 50);
    expect(s.trainingPercent, 62);
    expect(s.isActive, isTrue);
  });

  test('nie über 100 Prozent, nie unter 0, ein Tag Dauer mindestens', () {
    final InjurySummary a = summarizeInjury(
      rec('a', today.addDays(-1), training: 9),
      today,
    );
    expect(a.durationDays, 2);
    expect(a.trainingDays, 2);
    expect(a.trainingPercent, 100);
    final InjurySummary b = summarizeInjury(
      rec('b', today.addDays(5), training: 3),
      today,
    );
    expect(b.durationDays, 1);
    expect(b.trainingPercent, 100);
    final InjurySummary c = summarizeInjury(
      rec('c', today.addDays(-9), training: -4),
      today,
    );
    expect(c.trainingDays, 0);
    expect(c.trainingPercent, 0);
    expect(c.hasNoTraining, isTrue);
  });

  test('Prozent kaufmännisch gerundet', () {
    expect(percentOf(1, 8), 13); // 12,5
    expect(percentOf(1, 3), 33);
    expect(percentOf(2, 3), 67);
    expect(percentOf(0, 5), 0);
    expect(percentOf(5, 5), 100);
    expect(percentOf(1, 0), 0);
  });

  test('Jahreswechsel', () {
    final InjurySummary s = summarizeInjury(
      rec('a', const LocalDay(2026, 12, 20), end: const LocalDay(2027, 1, 3)),
      today,
    );
    expect(s.spansYears, isTrue);
    expect(s.durationDays, 15);
  });

  test('Phasenstand und kein Plan', () {
    final InjurySummary withPlan = summarizeInjury(
      rec(
        'a',
        today.addDays(-10),
        phases: <Phase>[
          const Phase(id: 'p1', position: 0, title: 'A', plannedWeeks: 2),
          const Phase(id: 'p2', position: 1, title: 'B', plannedWeeks: 2),
          const Phase(id: 'p3', position: 2, title: 'C', plannedWeeks: 2),
        ],
        current: 'p2',
      ),
      today,
    );
    expect(withPlan.phaseNumber, 2);
    expect(withPlan.phaseCount, 3);
    final InjurySummary noPlan = summarizeInjury(rec('b', today), today);
    expect(noPlan.phaseNumber, isNull);
    expect(noPlan.phaseCount, 0);
  });

  test('Sortierung: aktiv zuerst, dann neueste zuerst, stabil nach ID', () {
    final List<InjuryRecord> out = sortInjuries(<InjuryRecord>[
      rec('old', const LocalDay(2026, 1, 1), end: const LocalDay(2026, 3, 1)),
      rec('new', const LocalDay(2026, 6, 1), end: const LocalDay(2026, 9, 1)),
      rec('act', const LocalDay(2026, 10, 1)),
      rec('b', const LocalDay(2026, 6, 1), end: const LocalDay(2026, 9, 1)),
    ]);
    expect(out.map((InjuryRecord r) => r.injuryId), <String>[
      'act',
      'b',
      'new',
      'old',
    ]);
    expect(summarizeHistory(out, today).length, 4);
  });

  test('Zeile der Sicht mit Phasen aus jsonb', () {
    final InjuryRecord r = InjuryRecord.fromViewRow(<String, Object?>{
      'injury_id': 'i1',
      'label': 'Kreuzband',
      'started_on': '2026-11-03',
      'closed_on': null,
      'reference_date': '2026-11-01',
      'plan_id': 'pl',
      'current_phase_id': 'p1',
      'phases': <Object?>[
        <String, Object?>{
          'id': 'p1',
          'position': 0,
          'title': 'Start',
          'planned_weeks': 4,
          'item_count': 5,
        },
      ],
      'training_days': 4,
      'note_count': 2,
    });
    expect(r.isActive, isTrue);
    expect(r.phases.single.plannedWeeks, 4);
    expect(r.noteCount, 2);
    expect(r.referenceDate, const LocalDay(2026, 11, 1));
    expect(r.itemCounts, <String, int>{'p1': 5});
    final summary = r.phaseSummary(const LocalDay(2026, 12, 21));
    expect(summary.current!.itemCount, 5);
    expect(summary.week, 8);
  });
}
