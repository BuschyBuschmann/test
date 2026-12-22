import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/phase_summary.dart';
import 'package:flutter_test/flutter_test.dart';

Phase ph(String id, int pos, int weeks, [String? title]) =>
    Phase(id: id, position: pos, title: title ?? 'T$id', plannedWeeks: weeks);

void main() {
  const LocalDay today = LocalDay(2026, 12, 21);

  group('weekNumberSince', () {
    test('Woche 1 ab Bezugsdatum, 7-Tage-Schritte', () {
      expect(weekNumberSince(today, today), 1);
      expect(weekNumberSince(today.addDays(-6), today), 1);
      expect(weekNumberSince(today.addDays(-7), today), 2);
      expect(weekNumberSince(today.addDays(-41), today), 6);
    });
    test('ohne oder nach Bezugsdatum null', () {
      expect(weekNumberSince(null, today), isNull);
      expect(weekNumberSince(today.addDays(1), today), isNull);
    });
  });

  test('aktuelle Phase, Woche, geplant bis, nächstes Ziel', () {
    final PhaseSummary s = summarizePhases(
      phases: <Phase>[ph('c', 2, 4), ph('a', 0, 4), ph('b', 1, 2, 'Aufbau')],
      currentPhaseId: 'b',
      referenceDate: today.addDays(-41),
      today: today,
      itemCounts: const <String, int>{'b': 5},
    );
    expect(s.kind, PhaseSummaryKind.current);
    expect(s.current!.number, 2);
    expect(s.phaseCount, 3);
    expect(s.week, 6);
    expect(s.plannedUntilWeek, 6);
    expect(s.nextGoalTitle, 'Tc');
    expect(s.isLastPhase, isFalse);
    expect(s.rows.map((PhaseRow r) => r.phase.id), <String>['a', 'b', 'c']);
    expect(s.rows[1].isCurrent, isTrue);
    expect(s.rows[1].itemCount, 5);
    expect(s.rows[0].itemCount, isNull);
    expect(s.isBeyondPlan, isFalse);
  });

  test('Woche über der Planung bleibt sachlich', () {
    final PhaseSummary s = summarizePhases(
      phases: <Phase>[ph('a', 0, 4), ph('b', 1, 4)],
      currentPhaseId: 'a',
      referenceDate: today.addDays(-63),
      today: today,
    );
    expect(s.week, 10);
    expect(s.plannedUntilWeek, 4);
    expect(s.isBeyondPlan, isTrue);
  });

  test('letzte Phase hat kein nächstes Ziel', () {
    final PhaseSummary s = summarizePhases(
      phases: <Phase>[ph('a', 0, 4), ph('b', 1, 4)],
      currentPhaseId: 'b',
      referenceDate: today,
      today: today,
    );
    expect(s.isLastPhase, isTrue);
    expect(s.nextGoalTitle, isNull);
    expect(s.plannedUntilWeek, 8);
  });

  test('keine aktuelle Phase, auch bei unbekannter ID', () {
    for (final String? id in <String?>[null, 'zzz']) {
      final PhaseSummary s = summarizePhases(
        phases: <Phase>[ph('a', 0, 4)],
        currentPhaseId: id,
        referenceDate: today,
        today: today,
      );
      expect(s.kind, PhaseSummaryKind.noCurrentPhase);
      expect(s.hasCurrent, isFalse);
      expect(s.current, isNull);
      expect(s.phaseCount, 1);
      expect(s.week, isNull);
    }
  });

  test('leerer Plan', () {
    final PhaseSummary s = summarizePhases(
      phases: const <Phase>[],
      currentPhaseId: null,
      referenceDate: today,
      today: today,
    );
    expect(s.kind, PhaseSummaryKind.emptyPlan);
    expect(s.rows, isEmpty);
  });

  test('ohne Bezugsdatum keine Woche', () {
    final PhaseSummary s = summarizePhases(
      phases: <Phase>[ph('a', 0, 4)],
      currentPhaseId: 'a',
      referenceDate: null,
      today: today,
    );
    expect(s.week, isNull);
    expect(s.plannedUntilWeek, 4);
    expect(s.isBeyondPlan, isFalse);
  });

  test('gleiche Position: Eingabereihenfolge bleibt', () {
    final PhaseSummary s = summarizePhases(
      phases: <Phase>[ph('x', 1, 1), ph('y', 1, 1), ph('z', 1, 1)],
      currentPhaseId: null,
      referenceDate: null,
      today: today,
    );
    expect(s.rows.map((PhaseRow r) => r.phase.id), <String>['x', 'y', 'z']);
  });
}
