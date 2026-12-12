// Erledigte Übung einer geführten Session nach Mitternacht (Plan F2-5,
// Abschnitt 3, Risiko 1; L4-A14, N-11): `applyLateSessionCheck`.
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/day_rollover.dart';
import 'package:curaone/logic/plan_training.dart';
import 'package:curaone/logic/streak.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';

const LocalDay d0 = LocalDay(2026, 7, 14);
const LocalDay d1 = LocalDay(2026, 7, 15);

/// Streak 3 mit letztem Training am Vortag des Starts, ein Freeze.
const StreakState s0Streak = StreakState(
  count: 3,
  freezes: 1,
  lastTrainingDay: LocalDay(2026, 7, 13),
  evaluatedThrough: LocalDay(2026, 7, 13),
);

AppState atStart() => AppState.initial(d0).copyWith(
  streak: s0Streak,
  path: const PathState(completedUnitIds: <String>['u0']),
  account: AccountState(
    patientId: kPatientId,
    boundAt: DateTime.utc(2026, 7, 1),
  ),
);

void main() {
  test('Tageswechsel vor dem ersten Haken: Starttag wird nachgetragen; der '
      'Freeze, den die Auswertung verbraucht hätte, bleibt', () {
    final AppState rolled = rollover(atStart(), d1).state;
    // Die Auswertung des Wechsels hat d0 als verpasst gedeckt.
    expect(rolled.streak.freezes, 0);
    expect(rolled.streak.coveredInGap, 1);
    final PlanTrainingStep r = applyLateSessionCheck(
      rolled,
      forDay: d0,
      streakAtStart: s0Streak,
      unitToComplete: 'u1',
    );
    expect(r.applied, isTrue);
    expect(r.state.streak.count, 4);
    expect(r.state.streak.lastTrainingDay, d0);
    expect(r.state.streak.freezes, 1);
    expect(r.state.streak.coveredInGap, 0);
    expect(r.state.path.completedUnitIds, <String>['u0', 'u1']);
    expect(r.state.path.pulsePending, isNull);
    expect(r.state.celebration, isNull);
    expect(r.state.day.dayKey, d1);
    expect(r.state.day.checked, isEmpty, reason: 'Programm des neuen Tages');
    // Zweiter Haken derselben Session: zählt nicht noch einmal.
    final PlanTrainingStep again = applyLateSessionCheck(
      r.state,
      forDay: d0,
      streakAtStart: s0Streak,
      unitToComplete: 'u2',
    );
    expect(again.applied, isFalse);
    expect(identical(again.state, r.state), isTrue);
  });

  test('Starttag zählte schon vor Mitternacht: nichts', () {
    final AppState checked = applyCheck(
      atStart(),
      forDay: d0,
      itemId: 'a',
      listedItemIds: const <String>['a', 'b'],
      unitToComplete: 'u1',
    ).state;
    final AppState rolled = rollover(checked, d1).state;
    final PlanTrainingStep r = applyLateSessionCheck(
      rolled,
      forDay: d0,
      streakAtStart: s0Streak,
      unitToComplete: 'u2',
    );
    expect(r.applied, isFalse);
    expect(r.state.path.completedUnitIds, <String>['u0', 'u1']);
  });

  test('am neuen Tag hat schon etwas gezählt: kein Nachtrag (kein doppelter '
      'Streak, keine zweite Einheit)', () {
    final AppState rolled = rollover(atStart(), d1).state;
    final AppState newDay = applyCheck(
      rolled,
      forDay: d1,
      itemId: 'a',
      listedItemIds: const <String>['a'],
      unitToComplete: 'u1',
    ).state;
    final PlanTrainingStep r = applyLateSessionCheck(
      newDay,
      forDay: d0,
      streakAtStart: s0Streak,
      unitToComplete: 'u2',
    );
    expect(r.applied, isFalse);
    expect(r.state.streak, newDay.streak);
  });

  test('Zustand noch am Starttag oder davor: wirkungslos', () {
    final AppState s = atStart();
    expect(
      applyLateSessionCheck(
        s,
        forDay: d0,
        streakAtStart: s0Streak,
        unitToComplete: 'u1',
      ).applied,
      isFalse,
    );
    expect(
      applyLateSessionCheck(
        s,
        forDay: d1,
        streakAtStart: s0Streak,
        unitToComplete: 'u1',
      ).applied,
      isFalse,
    );
  });
}
