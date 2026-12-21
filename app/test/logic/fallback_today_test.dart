// Kürzung bei Schmerz (Plan F2-6, 8.7; KI-Plan 4.2.3, E-28, E-36, O-17 b):
// `fallbackToday` samt Einbindung in `planItemsForDay`.
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/day_program.dart';
import 'package:curaone/logic/exercise_duration.dart';
import 'package:curaone/logic/fallback_today.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/plan_today.dart';
import 'package:curaone/logic/plan_training.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

FallbackToday run(
  Plan p, {
  int timeChoice = 20,
  int? pain = 7,
  Set<String> keep = const <String>{},
}) => fallbackToday(
  plan: p,
  localDay: d0,
  timeChoice: timeChoice,
  pain: pain,
  keepItemIds: keep,
);

/// PlanItem hat keine Wertgleichheit: Vergleich über id und Mengen.
List<String> sig(Iterable<PlanItem> l) => <String>[
  for (final PlanItem i in l) '${i.id}|${i.sets}|${i.reps}|${i.durationSec}',
];

PlanItem only(FallbackToday r, String id) =>
    r.items.singleWhere((PlanItem i) => i.id == id);

void main() {
  test('Schwelle ist 6 (E-28); null (kein Check-up) kürzt nie', () {
    expect(kPainShorteningThreshold, 6);
    expect(isShorteningPain(null), isFalse);
    expect(isShorteningPain(0), isFalse);
    expect(isShorteningPain(5), isFalse);
    expect(isShorteningPain(6), isTrue);
    expect(isShorteningPain(10), isTrue);
  });

  test('Zeitbudget: halbe Zeitwahl abgerundet, mindestens 5 Minuten', () {
    expect(shorteningBudgetMinutes(10), 5);
    expect(shorteningBudgetMinutes(20), 10);
    expect(shorteningBudgetMinutes(30), 15);
    expect(shorteningBudgetMinutes(9), 5);
    expect(shorteningBudgetMinutes(11), 5);
    expect(shorteningBudgetMinutes(13), 6);
    expect(shorteningBudgetMinutes(0), 5);
  });

  group('shortenItem (Schritt 2)', () {
    test('Sätze gesetzt: aufrunden, Wiederholungen und Dauer bleiben', () {
      final PlanItem r = shortenItem(
        item('a', sets: 3, reps: 10, durationSec: 30),
      );
      expect((r.sets, r.reps, r.durationSec), (2, 10, 30));
      expect(shortenItem(item('a', sets: 4)).sets, 2);
      expect(shortenItem(item('a', sets: 5)).sets, 3);
      expect(shortenItem(item('a', sets: 1)).sets, 1);
    });

    test('ohne Sätze: Dauer je Satz halbiert, abgerundet, mindestens 1', () {
      expect(shortenItem(item('a', durationSec: 45)).durationSec, 22);
      expect(shortenItem(item('a', durationSec: 60)).durationSec, 30);
      expect(shortenItem(item('a', durationSec: 2)).durationSec, 1);
      // Dauer 1 Sekunde: abrunden(0,5) = 0, aber mindestens 1.
      expect(shortenItem(item('a', durationSec: 1)).durationSec, 1);
      // Mit Dauer und Wiederholungen: nur die Dauer.
      final PlanItem r = shortenItem(item('a', durationSec: 40, reps: 8));
      expect((r.durationSec, r.reps), (20, 8));
    });

    test('nur Wiederholungen: aufrunden, mindestens 1', () {
      expect(shortenItem(item('a', reps: 12)).reps, 6);
      expect(shortenItem(item('a', reps: 7)).reps, 4);
      expect(shortenItem(item('a', reps: 1)).reps, 1);
    });

    test('keine Grenze: unverändert; id und Rest bleiben immer', () {
      final PlanItem none = item('a');
      expect(identical(shortenItem(none), none), isTrue);
      final PlanItem full = item(
        'a',
        sets: 3,
        reps: 10,
        weightKg: 5,
        pauseSec: 30,
        position: 4,
      );
      final PlanItem r = shortenItem(full);
      expect(r.id, 'a');
      expect(r.exerciseId, full.exerciseId);
      expect(r.position, 4);
      expect(r.weightKg, 5);
      expect(r.pauseSec, 30);
    });
  });

  group('fallbackToday', () {
    // Schätzungen ungekürzt: a 3×10 → 4, b 2×30 s mit 30 s Pause → 2,
    // c nur 60 s → 1, d nur 9 Wdh. → 5, e ohne Angabe → 5.
    Plan p() => plan(
      items: <PlanItem>[
        item('a', position: 0, sets: 3, reps: 10),
        item('b', position: 1, sets: 2, durationSec: 30, pauseSec: 30),
        item('c', position: 2, durationSec: 60),
        item('d', position: 3, reps: 9),
        item('e', position: 4),
      ],
    );

    test('Randwerte 5/6: unter der Schwelle genau die Füllregel', () {
      final List<PlanItem> normal = buildTodayPlan(
        plan: p(),
        localDay: d0,
        timeChoice: 20,
      ).items;
      for (final int? pain in <int?>[null, 0, 5]) {
        final FallbackToday r = run(p(), pain: pain);
        expect(r.shortened, isFalse, reason: '$pain');
        expect(sig(r.items), sig(normal));
        expect(
          <String>[for (final ShortenedSlot s in r.slots) s.baseId],
          <String>[for (final PlanItem i in normal) i.id],
        );
      }
      expect(run(p(), pain: 6).shortened, isTrue);
      expect(run(p(), pain: 10).shortened, isTrue);
    });

    test(
      'Schmerz 6: Zeitwahl 20 -> Budget 10, Mengen halbiert, der Reihe nach',
      () {
        final FallbackToday r = run(p(), timeChoice: 20, pain: 6);
        expect(r.budgetMinutes, 10);
        // a 2×10 → 3, b 1×30 s → 1, c 30 s → 1, d (nur Wdh.) 5 → Summe 10.
        // e (5) passt nicht mehr.
        expect(
          <String>[for (final PlanItem i in r.items) i.id],
          <String>['a', 'b', 'c', 'd'],
        );
        expect(only(r, 'a').sets, 2);
        expect(only(r, 'b').sets, 1);
        expect(only(r, 'c').durationSec, 30);
        expect(only(r, 'd').reps, 5);
        expect(r.shortened, isTrue);
        expect(totalMinutesOf(r.items), lessThanOrEqualTo(10));
        expect(
          totalMinutesOf(r.items),
          lessThan(
            totalMinutesOf(
              buildTodayPlan(plan: p(), localDay: d0, timeChoice: 20).items,
            ),
          ),
        );
      },
    );

    test('Zeitwahl 10 -> Budget 5; Zeitwahl 30 -> Budget 15', () {
      final FallbackToday r10 = run(p(), timeChoice: 10);
      expect(r10.budgetMinutes, 5);
      expect(totalMinutesOf(r10.items), lessThanOrEqualTo(5));
      final FallbackToday r30 = run(p(), timeChoice: 30);
      expect(r30.budgetMinutes, 15);
      expect(totalMinutesOf(r30.items), lessThanOrEqualTo(15));
      expect(r30.items.length, greaterThan(r10.items.length));
    });

    test('mindestens eine Position, auch wenn sie das Budget sprengt', () {
      final Plan big = plan(
        items: <PlanItem>[
          item('a', position: 0), // 5 Minuten
          item('b', position: 1, sets: 1),
        ],
      );
      final FallbackToday r = run(big, timeChoice: 10);
      expect(<String>[for (final PlanItem i in r.items) i.id], <String>['a']);
    });

    test('leichtere Variante hat Vorrang, ungekürzt, mit eigener id', () {
      final Plan withVariant = plan(
        items: <PlanItem>[
          item('a', position: 0, sets: 4, reps: 10),
          item('b', position: 1, sets: 4),
          item('v', position: 2, sets: 3, reps: 5, easierVariantOf: 'a'),
        ],
      );
      final FallbackToday r = run(withVariant, timeChoice: 30);
      expect(
        <String>[for (final PlanItem i in r.items) i.id],
        <String>['v', 'b'],
      );
      final ShortenedSlot first = r.slots.first;
      expect(first.baseId, 'a');
      // Variante nicht zusätzlich gekürzt, "b" gekürzt.
      expect(first.shown.sets, 3);
      expect(first.shown.reps, 5);
      expect(only(r, 'b').sets, 2);
      expect(r.shortened, isTrue);
    });

    test('nicht freigegebene leichtere Variante zählt nicht', () {
      final Plan hidden = plan(
        items: <PlanItem>[
          item('a', position: 0, sets: 4),
          item(
            'v',
            position: 1,
            sets: 1,
            release: Release.prepared,
            releaseOn: const LocalDay(2026, 12, 1),
            easierVariantOf: 'a',
          ),
        ],
      );
      final FallbackToday r = run(hidden, timeChoice: 30);
      expect(<String>[for (final PlanItem i in r.items) i.id], <String>['a']);
      expect(only(r, 'a').sets, 2);
    });

    test(
      'Position ohne Grenze bleibt, zählt mit 5 Minuten gegen das Budget',
      () {
        final Plan q = plan(
          items: <PlanItem>[
            item('a', position: 0), // 5
            item('b', position: 1), // 5
          ],
        );
        final FallbackToday r = run(q, timeChoice: 20); // Budget 10
        expect(r.items.length, 2);
        expect(r.shortened, isFalse, reason: 'nichts hat sich geändert');
        expect(run(q, timeChoice: 10).items.length, 1);
      },
    );

    test('Hinweis nur, wenn sich die Liste wirklich ändert', () {
      final Plan q = plan(items: <PlanItem>[item('a', position: 0)]);
      expect(run(q, pain: 9).shortened, isFalse);
      final Plan q2 = plan(items: <PlanItem>[item('a', position: 0, sets: 1)]);
      // Ein Satz bleibt ein Satz: unverändert.
      expect(run(q2, pain: 9).shortened, isFalse);
    });

    test('keepItemIds: abgehakte Position bleibt unverändert und gelistet', () {
      final Plan withVariant = plan(
        items: <PlanItem>[
          item('a', position: 0, sets: 4, reps: 10),
          item('b', position: 1, sets: 4),
          item('c', position: 2, sets: 4),
          item('v', position: 3, sets: 1, easierVariantOf: 'a'),
        ],
      );
      final FallbackToday r = run(
        withVariant,
        timeChoice: 10,
        keep: const <String>{'a', 'c'},
      );
      // 'a' unverändert (keine Variante), 'c' trotz Budget gelistet.
      expect(only(r, 'a').sets, 4);
      expect(r.items.map((PlanItem i) => i.id), contains('c'));
      expect(only(r, 'c').sets, 4);
      expect(r.items.map((PlanItem i) => i.id), isNot(contains('v')));
    });

    test('Dauer 1 Sekunde und nur Wiederholungen im Gesamtlauf', () {
      final Plan q = plan(
        items: <PlanItem>[
          item('a', position: 0, durationSec: 1),
          item('b', position: 1, reps: 1),
        ],
      );
      final FallbackToday r = run(q, timeChoice: 30);
      expect(only(r, 'a').durationSec, 1);
      expect(only(r, 'b').reps, 1);
    });

    test('Budget ist die Summe der Schätzungen nach der Kürzung', () {
      final FallbackToday r = run(p(), timeChoice: 30);
      int sum = 0;
      for (final PlanItem i in r.items) {
        sum += estimateItemMinutes(i);
      }
      expect(sum, lessThanOrEqualTo(r.budgetMinutes));
    });
  });

  group('Einbindung in planItemsForDay (L5-A9, L5-A10)', () {
    Plan p() => plan(
      items: <PlanItem>[
        item('a', position: 0, sets: 4, reps: 10),
        item('b', position: 1, sets: 2, reps: 5),
        item('v', position: 2, sets: 1, reps: 5, easierVariantOf: 'b'),
        item('c', position: 3, sets: 4),
      ],
    );

    List<String> ids(List<PlanItem> l) => <String>[
      for (final PlanItem i in l) i.id,
    ];

    test('ohne Schmerzwert und unter der Schwelle: wie bisher', () {
      final DayProgramState day = DayProgramState.fresh(d0);
      final List<PlanItem> base = planItemsForDay(
        plan: p(),
        day: day,
        timeChoice: 30,
      );
      expect(
        sig(planItemsForDay(plan: p(), day: day, timeChoice: 30, pain: null)),
        sig(base),
      );
      expect(
        sig(planItemsForDay(plan: p(), day: day, timeChoice: 30, pain: 5)),
        sig(base),
      );
      expect(
        isTodayShortened(plan: p(), day: day, timeChoice: 30, pain: 5),
        isFalse,
      );
    });

    test('Schmerz 7: gekürzte Fassung, Variante mit eigener id', () {
      final DayProgramState day = DayProgramState.fresh(d0);
      final List<PlanItem> list = planItemsForDay(
        plan: p(),
        day: day,
        timeChoice: 30,
        pain: 7,
      );
      expect(ids(list), <String>['a', 'v', 'c']);
      expect(list.first.sets, 2);
      expect(
        isTodayShortened(plan: p(), day: day, timeChoice: 30, pain: 7),
        isTrue,
      );
    });

    test('abgehakte Position bleibt unverändert gelistet', () {
      final DayProgramState day = DayProgramState.fresh(d0)
          .copyWith(checked: const <String>['b']);
      final List<PlanItem> list = planItemsForDay(
        plan: p(),
        day: day,
        timeChoice: 30,
        pain: 7,
      );
      expect(ids(list), contains('b'));
      expect(ids(list), isNot(contains('v')));
      expect(list.singleWhere((PlanItem i) => i.id == 'b').sets, 2);
    });

    test('Entfernen der Basis-Position gilt auch für die Variante', () {
      final DayProgramState day = DayProgramState.fresh(d0)
          .copyWith(removed: const <String>['b']);
      final List<PlanItem> list = planItemsForDay(
        plan: p(),
        day: day,
        timeChoice: 30,
        pain: 7,
      );
      expect(ids(list), <String>['a', 'c']);
    });

    test('Haken und Streak: gleicher Zustand wie ohne Kürzung (a, c)', () {
      AppState start() => AppState.initial(d0).copyWith(
        path: const PathState(completedUnitIds: <String>['u0']),
        account: AccountState(
          patientId: kPatientId,
          boundAt: DateTime.utc(2026, 10, 1),
        ),
        prefs: const PrefsState(timeChoice: 30),
      );
      final AppState s0 = start();
      final List<String> normal = ids(
        planItemsForDay(plan: p(), day: s0.day, timeChoice: 30),
      );
      final List<String> shortened = ids(
        planItemsForDay(plan: p(), day: s0.day, timeChoice: 30, pain: 8),
      );
      PlanTrainingStep check(List<String> listed) => applyCheck(
        s0,
        forDay: d0,
        itemId: 'a',
        listedItemIds: listed,
        unitToComplete: 'u1',
      );
      final PlanTrainingStep a = check(normal);
      final PlanTrainingStep b = check(shortened);
      expect(b.applied, isTrue);
      expect(b.state, a.state);
      expect(b.countedForStreak, a.countedForStreak);
      final PlanTrainingStep back = applyUncheck(
        b.state,
        forDay: d0,
        itemId: 'a',
        listedItemIds: ids(
          planItemsForDay(plan: p(), day: b.state.day, timeChoice: 30, pain: 8),
        ),
      );
      expect(back.state, s0);
    });

    test('Tauschen und Entfernen mit gekürzter Liste', () {
      final Plan q = plan(
        items: <PlanItem>[
          item('a', position: 0, sets: 2),
          item('v', position: 1, sets: 1, easierVariantOf: 'a'),
          item('z', position: 2, sets: 30),
        ],
      );
      final AppState s = AppState.initial(d0).copyWith(
        prefs: const PrefsState(timeChoice: 10),
        account: AccountState(
          patientId: kPatientId,
          boundAt: DateTime.utc(2026, 10, 1),
        ),
      );
      List<String> shown(AppState st) =>
          ids(planItemsForDay(plan: q, day: st.day, timeChoice: 10, pain: 7));
      expect(shown(s), <String>['v']);
      final PlanTrainingStep rm = applyRemove(
        s,
        plan: q,
        forDay: d0,
        itemId: 'v',
        pain: 7,
      );
      expect(rm.applied, isTrue);
      expect(shown(rm.state), <String>[]);
      final PlanTrainingStep sw = applySwap(
        s,
        plan: q,
        forDay: d0,
        itemId: 'v',
        pain: 7,
      );
      expect(sw.applied, isTrue);
      expect(sw.itemId, 'z');
      expect(shown(sw.state), <String>['z']);
    });
  });
}
