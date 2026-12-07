// Datenbezug von „Heute“ (F2-4b2 B2-3; B2-A1, A3, A6, A7, A8, A10, A13):
// `TodayData.fromPlan` und `resolveTodayData`. Pläne wie in
// `lib/dev/scenarios_path_plan.dart` (A: ausgelassene Phase 1, C: Return to
// Sport dran), hier mit Positionen in der aktuellen Phase.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/exercise_duration.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/path_derivation.dart';
import 'package:curaone/logic/path_model.dart' show UnitKind;
import 'package:curaone/logic/plan_training.dart';
import 'package:curaone/logic/streak.dart';
import 'package:curaone/state/app_scope.dart';
import 'package:curaone/state/session_scope.dart';
import 'package:curaone/ui/today/components/today_board.dart';
import 'package:curaone/ui/today/today_data.dart';
import 'package:curaone/ui/today/today_resolve.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/backend_rig.dart';
import '../support/controller_harness.dart';
import '../support/framework_builders.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

List<String> week(String phase, int week, {int days = 3}) => <String>[
  for (int d = 1; d <= days; d++) '$phase-w$week-d$d',
  '$phase-w$week-goal',
];

List<String> phaseIds(String phase, int weeks) => <String>[
  for (int w = 1; w <= weeks; w++) ...week(phase, w),
  '$phase-end',
];

/// Plan mit Phasen zu [weeks] Wochen, aktuell Phase [current] (1-basiert),
/// Positionen [items] (in der aktuellen Phase). Das Bezugsdatum liegt
/// [weeksAgo] Wochen vor heute (Woche `weeksAgo + 1`).
Framework fw({
  required List<int> weeks,
  required int current,
  List<PlanItem>? items,
  int weeksAgo = 4,
}) {
  final Framework base = sampleFramework(
    plan0: plan(
      phases: <Phase>[
        for (int i = 0; i < weeks.length; i++)
          phase('p${i + 1}', i, weeks: weeks[i]),
      ],
      currentPhaseId: 'p$current',
      items:
          items ??
          <PlanItem>[
            item('a', phaseId: 'p$current', position: 0, sets: 3, reps: 10),
            item(
              'b',
              phaseId: 'p$current',
              position: 1,
              sets: 2,
              durationSec: 30,
            ),
          ],
    ),
  );
  final LocalDay ref = d0.addDays(-7 * weeksAgo);
  return Framework(
    patient: base.patient,
    injury: Injury(
      id: 'inj-1',
      label: 'Kreuzband',
      referenceDate: ref,
      startedOn: ref,
    ),
    plan: base.plan,
    exercises: base.exercises,
    treaters: base.treaters,
    appointments: base.appointments,
    history: base.history,
  );
}

Framework planA({List<PlanItem>? items}) =>
    fw(weeks: const <int>[2, 2, 2, 2], current: 3, items: items);

AppState stateOf({List<String> done = const <String>[], StreakState? streak}) =>
    AppState.initial(d0).copyWith(
      path: PathState(completedUnitIds: done),
      streak: streak,
    );

DerivedPath derive(Framework f, AppState s) => derivePath(
  demo: false,
  framework: f,
  injuryDate: null,
  completedUnitIds: s.path.completedUnitIds,
  today: d0,
);

TodayData dataOf(
  Framework? f,
  AppState s, {
  bool stale = false,
  DateTime? staleSince,
  int unsent = 0,
}) => TodayData.fromPlan(
  state: s,
  today: d0,
  framework: f,
  derived: f == null ? DerivedPath.unavailable() : derive(f, s),
  stale: stale,
  staleSince: staleSince,
  unsentCount: unsent,
);

List<String> listedIds(TodayData d) => <String>[
  for (final e in d.exercises) e.id,
];

AppState check(Framework f, AppState s, String id) {
  final DerivedPath p = derive(f, s);
  final PlanTrainingStep r = applyCheck(
    s,
    forDay: d0,
    itemId: id,
    listedItemIds: listedIds(dataOf(f, s)),
    unitToComplete: p.unitToComplete,
  );
  expect(r.applied, isTrue);
  return r.state;
}

AppState uncheck(Framework f, AppState s, String id) {
  final PlanTrainingStep r = applyUncheck(
    s,
    forDay: d0,
    itemId: id,
    listedItemIds: listedIds(dataOf(f, s)),
  );
  expect(r.applied, isTrue);
  return r.state;
}

AppState finish(Framework f, AppState s) {
  final PlanTrainingStep r = applyFinish(
    s,
    forDay: d0,
    listedItemIds: listedIds(dataOf(f, s)),
  );
  expect(r.applied, isTrue);
  return r.state;
}

void main() {
  group('Liste (B2-A1)', () {
    test('Name aus Exercise, Menge aus dem Plan, Minuten geschätzt', () {
      final Framework f = planA();
      final TodayData d = dataOf(f, stateOf());
      expect(d.content, TodayContent.items);
      expect(listedIds(d), <String>['a', 'b']);
      expect(d.exercises[0].name, 'Übung a');
      expect(d.exercises[0].reps, '3 × 10 Wdh.');
      expect(d.exercises[1].reps, '2 × 30 Sek.');
      expect(
        d.exercises[0].minutes,
        estimateItemMinutes(f.plan!.itemById('a')!),
      );
      expect(d.exercises.every((e) => !e.isCustom), isTrue);
      expect(d.bound, isTrue);
    });

    test('leichtere Variante und nicht freigegebene Position fehlen', () {
      final Framework f = planA(
        items: <PlanItem>[
          item('a', phaseId: 'p3', position: 0, sets: 3, reps: 10),
          item(
            'av',
            phaseId: 'p3',
            position: 1,
            sets: 3,
            reps: 5,
            easierVariantOf: 'a',
          ),
          item(
            'later',
            phaseId: 'p3',
            position: 2,
            sets: 1,
            reps: 5,
            release: Release.prepared,
            releaseOn: d0.addDays(3),
          ),
          item('b', phaseId: 'p3', position: 3, sets: 2, reps: 8),
          item('other', phaseId: 'p4', position: 4, sets: 2, reps: 8),
        ],
      );
      final TodayData d = dataOf(f, stateOf());
      expect(listedIds(d), <String>['a', 'b']);
    });

    test('fehlt die Übung im Katalog, steht „Übung“', () {
      final Framework base = planA();
      final Framework f = Framework(
        patient: base.patient,
        injury: base.injury,
        plan: base.plan,
        exercises: const <Exercise>[],
        treaters: base.treaters,
        appointments: base.appointments,
        history: base.history,
      );
      expect(dataOf(f, stateOf()).exercises.first.name, S.categoryExercise);
    });

    test('checked enthält nur Positionen, die noch auf der Liste stehen', () {
      final Framework f = planA();
      AppState s = check(f, stateOf(), 'a');
      s = s.copyWith(day: s.day.copyWith(checked: <String>['a', 'gone']));
      final TodayData d = dataOf(f, s);
      expect(d.checked, <String>{'a'});
      expect(d.checkedCount, 1);
      expect(dataOf(f, stateOf()).checked, isEmpty);
    });
  });

  group('Zustände (B2-A8, B2-A10)', () {
    test('Plan ohne Phasen', () {
      final Framework f = fw(weeks: const <int>[], current: 1, items: []);
      // `currentPhaseId` zeigt auf keine Phase; die Liste ist leer.
      final TodayData d = dataOf(f, stateOf());
      expect(d.content, TodayContent.noPhases);
      expect(d.exercises, isEmpty);
    });

    test('Plan ohne Plan', () {
      final Framework base = planA();
      final Framework f = Framework(
        patient: base.patient,
        injury: base.injury,
        plan: null,
        exercises: const <Exercise>[],
        treaters: base.treaters,
        appointments: base.appointments,
        history: base.history,
      );
      expect(dataOf(f, stateOf()).content, TodayContent.noPhases);
    });

    test('Plan ohne freigegebene Position: nichts geplant', () {
      final Framework f = planA(
        items: <PlanItem>[
          item(
            'later',
            phaseId: 'p3',
            position: 0,
            sets: 1,
            reps: 5,
            release: Release.prepared,
            releaseOn: d0.addDays(3),
          ),
        ],
      );
      final TodayData d = dataOf(f, stateOf());
      expect(d.content, TodayContent.nothingPlanned);
      expect(d.exercises, isEmpty);
      expect(d.unitName, isNotNull);
    });

    test('Plan nicht da: nicht verfügbar, nie Demo-Daten', () {
      final TodayData d = dataOf(null, stateOf());
      expect(d.content, TodayContent.unavailable);
      expect(d.exercises, isEmpty);
      expect(d.bound, isTrue);
      expect(d.unit, isNull);
    });

    test('Zwischenspeicher und nicht gesendete Einträge', () {
      final DateTime at = DateTime.utc(2026, 10, 6, 8);
      final TodayData d = dataOf(
        planA(),
        stateOf(),
        stale: true,
        staleSince: at,
        unsent: 3,
      );
      expect(d.stale, isTrue);
      expect(d.staleSince, at);
      expect(d.unsentCount, 3);
      final TodayData fresh = dataOf(planA(), stateOf());
      expect(fresh.stale, isFalse);
      expect(fresh.unsentCount, 0);
    });
  });

  group('Wochenziel (B2-A3)', () {
    test('Haken ohne Abschluss: Zahl unverändert, nach Abschluss +1', () {
      final Framework f = planA();
      // Tag 1 der Woche 5 ist erledigt; heute ist Tag 2.
      AppState s = stateOf(done: <String>['p3-w1-d1']);
      TodayData d = dataOf(f, s);
      expect(d.unitName, S.unitTrainingDay(2));
      expect(d.weekDone, 1);
      expect(d.todayCountsForGoal, isTrue);
      expect(d.todayIndex, 1);

      s = check(f, s, 'a');
      expect(s.path.completedUnitIds, contains('p3-w1-d2'));
      d = dataOf(f, s);
      expect(d.unitName, S.unitTrainingDay(2), reason: 'bleibt die heutige');
      expect(d.nextName, S.unitTrainingDay(3));
      expect(d.weekDone, 1, reason: 'zählt erst nach „Fertig für heute“');
      expect(d.todayCountsForGoal, isTrue);
      expect(d.todayIndex, 1);

      s = check(f, s, 'b');
      expect(dataOf(f, s).weekDone, 1);

      s = finish(f, s);
      d = dataOf(f, s);
      expect(d.weekDone, 2);
      expect(d.dayDone, isTrue);
      expect(d.todayCountsForGoal, isFalse);
      expect(d.todayIndex, isNull);
      expect(d.unitName, S.unitTrainingDay(2));

      // Haken zurück öffnet den Tag wieder: wieder ein Rahmen.
      s = uncheck(f, s, 'b');
      d = dataOf(f, s);
      expect(d.weekDone, 1);
      expect(d.todayCountsForGoal, isTrue);
      // Letzter Haken zurück: Einheit wieder offen, Zahl unverändert.
      s = uncheck(f, s, 'a');
      d = dataOf(f, s);
      expect(d.weekDone, 1);
      expect(d.unitName, S.unitTrainingDay(2));
      expect(s.path.completedUnitIds, <String>['p3-w1-d1']);
    });

    test('nie über 4: Ziel-Training schließt die Woche', () {
      final Framework f = planA();
      AppState s = stateOf(done: <String>['p3-w1-d1', 'p3-w1-d2', 'p3-w1-d3']);
      TodayData d = dataOf(f, s);
      expect(d.unitName, S.unitGoalTraining);
      expect(d.weekDone, 3);
      expect(d.unitSymbol, UnitSymbol.star);
      s = check(f, s, 'a');
      expect(dataOf(f, s).weekDone, 3);
      s = finish(f, s);
      d = dataOf(f, s);
      expect(d.weekDone, 4);
      expect(d.weekDone, lessThanOrEqualTo(d.weekTotal));
      expect(d.goalReached, isTrue);
      expect(d.todayIndex, isNull);
    });

    test('Phasen-Abschluss ändert das Wochenziel nie', () {
      final Framework f = fw(weeks: const <int>[1, 1], current: 2);
      final List<String> done = <String>[
        ...phaseIds('p1', 1),
        ...week('p2', 1),
      ];
      AppState s = stateOf(done: done);
      TodayData d = dataOf(f, s);
      expect(d.unit?.kind, UnitKind.phaseEnd);
      expect(d.unitSymbol, UnitSymbol.trophy);
      final int before = d.weekDone;
      expect(d.todayCountsForGoal, isFalse);
      s = check(f, s, 'a');
      expect(s.path.completedUnitIds, contains('p2-end'));
      d = dataOf(f, s);
      expect(d.weekDone, before);
      expect(d.unit?.kind, UnitKind.phaseEnd);
      s = finish(f, s);
      expect(dataOf(f, s).weekDone, before);
    });

    test('Return to Sport ändert das Wochenziel nie (B2-A7)', () {
      final Framework f = fw(weeks: const <int>[1, 1], current: 2);
      final List<String> done = <String>[
        ...phaseIds('p1', 1),
        ...phaseIds('p2', 1),
      ];
      AppState s = stateOf(done: done);
      TodayData d = dataOf(f, s);
      expect(d.unit?.kind, UnitKind.boss);
      expect(d.rtsToday, isTrue);
      expect(d.unitSymbol, UnitSymbol.flag);
      expect(d.todayCountsForGoal, isFalse);
      final int before = d.weekDone;
      s = check(f, s, 'a');
      d = dataOf(f, s);
      expect(s.path.completedUnitIds, contains('boss'));
      expect(d.weekDone, before);
      expect(d.unit?.kind, UnitKind.boss);
      s = finish(f, s);
      expect(dataOf(f, s).weekDone, before);
    });
  });

  group('Return to Sport startbar (B2-A7)', () {
    // Plan C aus den Szenarien: drei Phasen zu 2 Wochen, aktuell Phase 3.
    Framework planC() =>
        fw(weeks: const <int>[2, 2, 2], current: 3, weeksAgo: 5);

    test('letzte Phase vollständig und aktuell: Flagge, startbar', () {
      final AppState s = stateOf(
        done: <String>[...phaseIds('p1', 2), ...phaseIds('p3', 2)],
      );
      final TodayData d = dataOf(planC(), s);
      expect(d.rtsToday, isTrue);
      expect(d.unitName, S.unitBoss);
      expect(d.unitSymbol, UnitSymbol.flag);
      expect(d.nextName, isNull);
      expect(d.content, TodayContent.items);
    });

    test('letzte Phase noch nicht vollständig: nicht startbar', () {
      final AppState s = stateOf(
        done: <String>[
          ...phaseIds('p1', 2),
          ...week('p3', 1),
          ...week('p3', 2),
        ],
      );
      final TodayData d = dataOf(planC(), s);
      expect(d.unit?.kind, UnitKind.phaseEnd);
      expect(d.rtsToday, isFalse);
      expect(d.nextName, S.unitBoss, reason: 'nur als „danach“');
      final TodayData early = dataOf(planC(), stateOf());
      expect(early.rtsToday, isFalse);
    });
  });

  group('Nie „ausgelassen“ (B2-A6, Erratum 6.5)', () {
    test('Plan A mit ausgelassener Phase 1', () {
      final Framework f = planA();
      for (final AppState s in <AppState>[
        stateOf(),
        stateOf(done: week('p2', 1)),
        check(f, stateOf(), 'a'),
      ]) {
        final TodayData d = dataOf(f, s);
        final String all = <String>[
          TodayBoard.semantics(d),
          d.unitName ?? '',
          d.nextName ?? '',
          for (final e in d.exercises) '${e.name} ${e.reps}',
        ].join(' ').toLowerCase();
        for (final String word in <String>[
          'ausgelassen',
          'teilweise',
          'alle phasen geschafft',
          'alle 4 phasen',
        ]) {
          expect(all, isNot(contains(word)), reason: word);
        }
        expect(d.unit?.state.name, isNot('skipped'));
      }
    });
  });

  group('Return-to-Sport-Zelle und Gesamtwochen (N7)', () {
    test('Plan A: 8 Wochen, Woche 5, noch 3 Wochen', () {
      final TodayData d = dataOf(planA(), stateOf());
      expect(d.totalWeeks, 8);
      expect(d.week, 5);
      expect(d.rts, RtsCell.weeks);
      expect(d.rtsWeeks, 3);
    });

    test('letzte Woche: „diese Woche“, danach „Woche N von M“', () {
      final TodayData now = dataOf(
        fw(weeks: const <int>[2, 2, 2, 2], current: 4, weeksAgo: 7),
        stateOf(),
      );
      expect(now.rts, RtsCell.thisWeek);
      final TodayData after = dataOf(
        fw(weeks: const <int>[2, 2, 2, 2], current: 4, weeksAgo: 9),
        stateOf(),
      );
      expect(after.rts, RtsCell.after);
      expect(after.week, 8);
      expect(TodayBoard.semantics(after), contains('Woche 8 von 8.'));
      expect(TodayBoard.semantics(now), contains('Return to Sport diese'));
    });

    test('Demo bleibt „von 12“', () {
      final TodayData d = TodayData.from(stateOf(), d0);
      expect(d.totalWeeks, 12);
      expect(d.bound, isFalse);
      expect(d.content, TodayContent.items);
      expect(d.checked, isEmpty);
      expect(d.unsentCount, 0);
      expect(d.stale, isFalse);
    });
  });

  group('Streak (lokal)', () {
    test('Streak aus dem lokalen Zustand, +1 ab dem ersten Haken', () {
      final Framework f = planA();
      final StreakState streak = StreakState(
        count: 3,
        lastTrainingDay: d0.addDays(-1),
        evaluatedThrough: d0.addDays(-1),
      );
      AppState s = stateOf(streak: streak);
      final TodayData d = dataOf(f, s);
      expect(d.streak.count, StreakEngine.view(streak).count);
      expect(d.streak.count, 3);
      s = check(f, s, 'a');
      expect(dataOf(f, s).streak.count, 4);
      s = uncheck(f, s, 'a');
      expect(dataOf(f, s).streak.count, 3);
    });
  });

  group('resolveTodayData', () {
    late Rig r;

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    testWidgets('Demo (ohne Sitzung): identisch zu TodayData.from', (
      WidgetTester tester,
    ) async {
      final Harness h = (await tester.runAsync(() => Harness.onboarded()))!;
      addTearDown(h.dispose);
      TodayData? got;
      await tester.pumpWidget(
        AppScope(
          controller: h.controller,
          child: Builder(
            builder: (BuildContext context) {
              got = resolveTodayData(context);
              return const SizedBox();
            },
          ),
        ),
      );
      final TodayData want = TodayData.from(
        h.controller.state,
        h.controller.today,
      );
      final TodayData d = got!;
      expect(d.exercises, want.exercises);
      expect(d.unitName, want.unitName);
      expect(d.nextName, want.nextName);
      expect(d.week, want.week);
      expect(d.weekDone, want.weekDone);
      expect(d.rts, want.rts);
      expect(d.rtsWeeks, want.rtsWeeks);
      expect(d.totalWeeks, 12);
      expect(d.streak.count, want.streak.count);
      expect(d.dayDone, want.dayDone);
      expect(d.todayCountsForGoal, want.todayCountsForGoal);
      expect(d.content, TodayContent.items);
      expect(d.bound, isFalse);
    });

    testWidgets('Backend (mit Sitzung): Daten aus dem Plan', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() async {
        r = Rig(
          fw: fw(
            weeks: const <int>[2, 2],
            current: 1,
            items: <PlanItem>[
              item('a', phaseId: 'p1', position: 0, sets: 3, reps: 10),
              item('b', phaseId: 'p1', position: 1, durationSec: 60),
            ],
          ),
        );
        await r.bind();
      });
      addTearDown(r.dispose);
      TodayData? got;
      await tester.pumpWidget(
        AppScope(
          controller: r.controller,
          child: SessionScope(
            session: r.session,
            child: Builder(
              builder: (BuildContext context) {
                got = resolveTodayData(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      TodayData d = got!;
      expect(d.bound, isTrue);
      expect(d.content, TodayContent.items);
      expect(listedIds(d), <String>['a', 'b']);
      expect(d.exercises[1].reps, '1 Min');
      expect(d.unitName, S.unitTrainingDay(1));
      expect(d.stale, r.session.frameworkStale);
      expect(d.staleSince, r.session.frameworkLoadedAt);
      expect(d.unsentCount, r.session.deferredCount + r.session.blockedCount);
      expect(d.totalWeeks, 4);

      await tester.runAsync(() => r.session.checkItem('a'));
      await tester.pump();
      d = got!;
      expect(d.checked, <String>{'a'});
      expect(d.streak.count, 1);
      expect(d.weekDone, 0, reason: 'erst nach „Fertig für heute“');
      await tester.runAsync(() => r.session.finishToday());
      await tester.pump();
      expect(got!.weekDone, 1);
      await tester.runAsync(() => r.session.sender.drain());
    });
  });
}
