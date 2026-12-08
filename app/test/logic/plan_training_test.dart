// Abhaken auf dem Plan-Pfad (F2-4b2, B2-A2, B2-A4, Plan 8.3/8.4, B-23, S25):
// reine Logik `plan_training.dart`.
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/day_program.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/migrations.dart';
import 'package:curaone/logic/plan_training.dart';
import 'package:curaone/logic/streak.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);
const List<String> listed = <String>['a', 'b'];

AppState start({StreakState? streak, LocalDay day = d0}) =>
    AppState.initial(day).copyWith(
      streak: streak,
      path: const PathState(completedUnitIds: <String>['u0']),
      account: AccountState(
        patientId: kPatientId,
        boundAt: DateTime.utc(2026, 10, 1),
      ),
    );

PlanTrainingStep check(AppState s, String id, {LocalDay day = d0}) =>
    applyCheck(
      s,
      forDay: day,
      itemId: id,
      listedItemIds: listed,
      unitToComplete: 'u1',
    );

PlanTrainingStep uncheck(AppState s, String id, {LocalDay day = d0}) =>
    applyUncheck(s, forDay: day, itemId: id, listedItemIds: listed);

void main() {
  group('applyCheck', () {
    test('erster Haken: Streak +1, Einheit erledigt, Puls, Feier, '
        'Rücknahmebasis mit dem Zustand davor', () {
      final AppState s0 = start();
      final PlanTrainingStep r = check(s0, 'a');
      expect(r.applied, isTrue);
      expect(r.countedForStreak, isTrue);
      final AppState s = r.state;
      expect(s.streak.count, 1);
      expect(s.streak.lastTrainingDay, d0);
      expect(s.path.completedUnitIds, <String>['u0', 'u1']);
      expect(s.path.pulsePending, 'u1');
      expect(s.celebration, const CelebrationState(day: d0, unitId: 'u1'));
      expect(s.day.checked, <String>['a']);
      expect(s.day.done, isFalse);
      expect(
        s.day.undoBase,
        DayUndoBase(streak: s0.streak, completedUnitIds: const <String>['u0']),
      );
    });

    test('weiterer Haken: nur `checked`, Streak und Einheit genau einmal', () {
      final AppState s1 = check(start(), 'a').state;
      final PlanTrainingStep r = check(s1, 'b');
      expect(r.applied, isTrue);
      expect(r.state.day.checked, <String>['a', 'b']);
      expect(r.state.streak, s1.streak);
      expect(r.state.path, s1.path);
      expect(r.state.day.undoBase, s1.day.undoBase);
    });

    test('Doppeltipp ist wirkungslos (idempotent)', () {
      final AppState s1 = check(start(), 'a').state;
      final PlanTrainingStep r = check(s1, 'a');
      expect(r.applied, isFalse);
      expect(identical(r.state, s1), isTrue);
    });

    test('nicht gelistete Position und anderer Tag: wirkungslos', () {
      final AppState s0 = start();
      expect(check(s0, 'zzz').applied, isFalse);
      expect(check(s0, 'a', day: d0.addDays(-1)).applied, isFalse);
      expect(check(s0, 'zzz').state, s0);
    });

    test('Endfall ohne offene Einheit: zählt nur für den Streak', () {
      final PlanTrainingStep r = applyCheck(
        start(),
        forDay: d0,
        itemId: 'a',
        listedItemIds: listed,
        unitToComplete: null,
      );
      expect(r.state.streak.count, 1);
      expect(r.state.path.completedUnitIds, <String>['u0']);
      expect(r.state.path.pulsePending, isNull);
      expect(r.state.celebration, const CelebrationState(day: d0));
    });

    test('S25: zurückgestellte Uhr zählt nicht für den Streak, keine Einheit, '
        'keine Feier; das Häkchen gilt', () {
      // Letztes Training morgen (die Uhr wurde zurückgestellt).
      final StreakState streak = StreakState(
        count: 3,
        lastTrainingDay: d0.addDays(1),
        evaluatedThrough: d0,
      );
      final AppState s0 = start(streak: streak);
      final PlanTrainingStep r = check(s0, 'a');
      expect(r.applied, isTrue);
      expect(r.countedForStreak, isFalse);
      expect(r.state.streak.count, 3);
      expect(r.state.streak.lastTrainingDay, d0.addDays(1));
      expect(r.state.path, s0.path);
      expect(r.state.celebration, isNull);
      expect(r.state.day.checked, <String>['a']);
      // Zurück: alles wie vorher.
      final AppState back = uncheck(r.state, 'a').state;
      expect(back.streak, s0.streak);
      expect(back.day.checked, isEmpty);
      expect(back.day.undoBase, isNull);
    });
  });

  group('applyUncheck', () {
    test(
      'Haken zurück (nicht der letzte): nur `checked`, Tag wieder offen',
      () {
        AppState s = check(check(start(), 'a').state, 'b').state;
        s = applyFinish(s, forDay: d0, listedItemIds: listed).state;
        expect(s.day.done, isTrue);
        final PlanTrainingStep r = uncheck(s, 'b');
        expect(r.applied, isTrue);
        expect(r.state.day.checked, <String>['a']);
        expect(r.state.day.done, isFalse);
        expect(r.state.streak, s.streak);
        expect(r.state.path, s.path);
        expect(r.state.day.undoBase, s.day.undoBase);
      },
    );

    test('letzter Haken zurück: Rücknahmebasis eingespielt (Einheit offen, '
        'Streak, Puls, Feier), `done = false`, Basis geleert', () {
      final AppState s0 = start().copyWith(
        path: const PathState(
          completedUnitIds: <String>['u0'],
          pulsePending: 'u0',
        ),
        celebration: const CelebrationState(day: d0, unitId: 'u0'),
      );
      AppState s = check(check(s0, 'a').state, 'b').state;
      s = applyFinish(s, forDay: d0, listedItemIds: listed).state;
      s = uncheck(s, 'a').state;
      final PlanTrainingStep r = uncheck(s, 'b');
      expect(r.applied, isTrue);
      expect(r.state.streak, s0.streak);
      expect(r.state.path, s0.path);
      expect(r.state.celebration, s0.celebration);
      expect(r.state.day.checked, isEmpty);
      expect(r.state.day.done, isFalse);
      expect(r.state.day.undoBase, isNull);
      expect(r.state, s0);
    });

    test('ohne Feier vor dem ersten Haken: die Feier des Hakens verfällt', () {
      final AppState s0 = start();
      final AppState back = uncheck(check(s0, 'a').state, 'a').state;
      expect(back.celebration, isNull);
      expect(back, s0);
    });

    test('Doppeltipp, nicht abgehakt, anderer Tag: wirkungslos', () {
      final AppState s1 = check(start(), 'a').state;
      final AppState s2 = uncheck(s1, 'a').state;
      expect(uncheck(s2, 'a').applied, isFalse);
      expect(uncheck(s1, 'b').applied, isFalse);
      expect(uncheck(s1, 'a', day: d0.addDays(1)).applied, isFalse);
    });

    test('nicht mehr gelisteter Eintrag: Zurücknehmen wirkungslos, er hält '
        'den Tag gezählt (Streak und Einheit bleiben)', () {
      // 'x' war gelistet und abgehakt, steht aber nicht mehr im Plan.
      final AppState s1 = applyCheck(
        start(),
        forDay: d0,
        itemId: 'x',
        listedItemIds: const <String>['x', 'a'],
        unitToComplete: 'u1',
      ).state;
      expect(uncheck(s1, 'x').applied, isFalse);
      final AppState s2 = check(s1, 'a').state;
      final AppState s3 = uncheck(s2, 'a').state;
      expect(s3.day.checked, <String>['x']);
      expect(s3.streak.count, 1);
      expect(s3.path.completedUnitIds, contains('u1'));
    });
  });

  group('applyFinish', () {
    test('setzt `done`; Streak und Pfad unverändert; idempotent', () {
      final AppState s1 = check(start(), 'a').state;
      final PlanTrainingStep r = applyFinish(
        s1,
        forDay: d0,
        listedItemIds: listed,
      );
      expect(r.applied, isTrue);
      expect(r.state.day.done, isTrue);
      expect(r.state.streak, s1.streak);
      expect(r.state.path, s1.path);
      expect(
        applyFinish(r.state, forDay: d0, listedItemIds: listed).applied,
        isFalse,
      );
    });

    test('ohne gelisteten Haken oder am anderen Tag: wirkungslos', () {
      expect(
        applyFinish(start(), forDay: d0, listedItemIds: listed).applied,
        isFalse,
      );
      final AppState s1 = check(start(), 'a').state;
      expect(
        applyFinish(s1, forDay: d0, listedItemIds: const <String>['b']).applied,
        isFalse,
      );
      expect(
        applyFinish(s1, forDay: d0.addDays(1), listedItemIds: listed).applied,
        isFalse,
      );
    });
  });

  test('Rücknahmebasis übersteht Speichern und Laden (Neustart)', () {
    final AppState s0 = start();
    final AppState s1 = check(check(s0, 'a').state, 'b').state;
    final AppState loaded = decodeDocument(encodeDocument(s1), d0);
    expect(loaded, s1);
    final AppState back = uncheck(uncheck(loaded, 'a').state, 'b').state;
    expect(back, s0);
  });

  group('planItemsForDay', () {
    Plan p() => plan(
      items: <PlanItem>[
        item('a', position: 0, sets: 1),
        item('b', position: 1, sets: 1),
        item('v', position: 2, sets: 1, easierVariantOf: 'a'),
        item('c', position: 3, sets: 1),
        item('z', position: 4, sets: 30),
      ],
    );

    test('Füllregel des Tages, ohne leichtere Variante', () {
      final List<PlanItem> list = planItemsForDay(
        plan: p(),
        day: DayProgramState.fresh(d0),
        timeChoice: 10,
      );
      expect(list.map((PlanItem i) => i.id), <String>['a', 'b', 'c']);
    });

    test('getauscht an gleicher Stelle, entfernt fällt weg', () {
      final List<PlanItem> list = planItemsForDay(
        plan: p(),
        day: DayProgramState.fresh(d0).copyWith(
          swapped: const <String, String>{'a': 'z', 'b': 'c', 'c': 'nix'},
          removed: const <String>['c'],
        ),
        timeChoice: 10,
      );
      // 'b' → 'c' ist schon gelistet (bleibt 'b'), 'nix' unbekannt.
      expect(list.map((PlanItem i) => i.id), <String>['z', 'b']);
    });
  });

  // B2-6, B2-A17: Tauschen und Entfernen berühren Haken und Streak nicht.
  group('Tauschen und Entfernen (B2-6)', () {
    Plan p({bool extra = true}) => plan(
      items: <PlanItem>[
        item('a', position: 0, sets: 1),
        item('b', position: 1, sets: 1),
        item('v', position: 2, sets: 1, easierVariantOf: 'a'),
        item('c', position: 3, sets: 1),
        if (extra) ...<PlanItem>[
          item('z', position: 4, sets: 30),
          item('y', position: 5, sets: 30),
        ],
        item('n', phaseId: 'ph2', position: 6, sets: 1),
      ],
    );

    AppState s10() => start().copyWith(prefs: const PrefsState(timeChoice: 10));

    List<String> ids(AppState s, Plan pl) => <String>[
      for (final PlanItem i in planItemsForDay(
        plan: pl,
        day: s.day,
        timeChoice: s.prefs.timeChoice,
      ))
        i.id,
    ];

    PlanTrainingStep swap(AppState s, String id, {LocalDay day = d0}) =>
        applySwap(s, plan: p(), forDay: day, itemId: id);

    PlanTrainingStep remove(AppState s, String id, {LocalDay day = d0}) =>
        applyRemove(s, plan: p(), forDay: day, itemId: id);

    test('Tauschen: Kandidat an gleicher Stelle, nie leichtere Variante oder '
        'andere Phase; wiederholt in Physio-Reihenfolge und zurück', () {
      final AppState s0 = s10();
      expect(ids(s0, p()), <String>['a', 'b', 'c']);

      final PlanTrainingStep r1 = swap(s0, 'a');
      expect(r1.applied, isTrue);
      expect(r1.itemId, 'z');
      expect(r1.state.day.swapped, <String, String>{'a': 'z'});
      expect(ids(r1.state, p()), <String>['z', 'b', 'c']);

      final PlanTrainingStep r2 = swap(r1.state, 'z');
      expect(r2.itemId, 'y');
      expect(ids(r2.state, p()), <String>['y', 'b', 'c']);

      // Nach dem letzten Kandidaten wieder von vorn: die ursprüngliche
      // Position; der Eintrag in `swapped` entfällt.
      final PlanTrainingStep r3 = swap(r2.state, 'y');
      expect(r3.itemId, 'a');
      expect(r3.state.day.swapped, isEmpty);
      expect(ids(r3.state, p()), <String>['a', 'b', 'c']);

      for (final PlanTrainingStep r in <PlanTrainingStep>[r1, r2, r3]) {
        expect(r.itemId, isNot('v'));
        expect(r.itemId, isNot('n'));
      }
    });

    test('zwei getauschte Plätze: die übrigen Basis-Positionen sind kein '
        'Tausch-Ziel (nur die des eigenen Platzes)', () {
      final AppState s0 = s10();
      expect(ids(s0, p()), <String>['a', 'b', 'c']);
      // a → z, b → y: die Basis-Positionen a und b sind nicht mehr gelistet.
      final AppState s = s0.copyWith(
        day: s0.day.copyWith(
          swapped: const <String, String>{'a': 'z', 'b': 'y'},
        ),
      );
      expect(ids(s, p()), <String>['z', 'y', 'c']);
      // Platz von b: Ziel ist b selbst (Zurücktauschen), nicht a (hat seinen
      // eigenen Platz; es stünde sonst als erster Kandidat da).
      expect(
        planSwapTarget(plan: p(), day: s.day, timeChoice: 10, itemId: 'y')?.id,
        'b',
      );
      // Platz von a: nur a selbst, nie b.
      expect(
        planSwapTarget(plan: p(), day: s.day, timeChoice: 10, itemId: 'z')?.id,
        'a',
      );
    });

    test('Tauschen nur über `swapCandidates`: ohne Kandidaten kein Ziel und '
        'wirkungslos', () {
      final AppState s0 = s10();
      expect(
        planSwapTarget(
          plan: p(extra: false),
          day: s0.day,
          timeChoice: 10,
          itemId: 'a',
        ),
        isNull,
      );
      final PlanTrainingStep r = applySwap(
        s0,
        plan: p(extra: false),
        forDay: d0,
        itemId: 'a',
      );
      expect(r.applied, isFalse);
      expect(identical(r.state, s0), isTrue);
    });

    test('abgehakte Position: weder tauschen noch entfernen; Haken, Streak '
        'und Einheit bleiben bei Tausch und Entfernen anderer Positionen', () {
      final AppState s1 = applyCheck(
        s10(),
        forDay: d0,
        itemId: 'a',
        listedItemIds: const <String>['a', 'b', 'c'],
        unitToComplete: 'u1',
      ).state;
      expect(swap(s1, 'a').applied, isFalse);
      expect(remove(s1, 'a').applied, isFalse);
      expect(
        planSwapTarget(plan: p(), day: s1.day, timeChoice: 10, itemId: 'a'),
        isNull,
      );

      final AppState s2 = swap(s1, 'b').state;
      final AppState s3 = remove(s2, 'c').state;
      expect(ids(s3, p()), <String>['a', 'z']);
      for (final AppState s in <AppState>[s2, s3]) {
        expect(s.day.checked, s1.day.checked);
        expect(s.day.undoBase, s1.day.undoBase);
        expect(s.day.done, s1.day.done);
        expect(s.streak, s1.streak);
        expect(s.path, s1.path);
        expect(s.celebration, s1.celebration);
      }
      // Ein abgehakter Eintrag ist kein Tausch-Ziel.
      final AppState s4 = applyCheck(
        s10(),
        forDay: d0,
        itemId: 'a',
        listedItemIds: const <String>['a', 'b', 'c'],
        unitToComplete: 'u1',
      ).state.copyWith(prefs: const PrefsState(timeChoice: 10));
      final AppState hidden = s4.copyWith(
        day: s4.day.copyWith(checked: const <String>['a', 'z']),
      );
      expect(swap(hidden, 'b').itemId, 'y');
    });

    test('anderer Tag, nicht gelistet, Doppeltipp: wirkungslos', () {
      final AppState s0 = s10();
      expect(swap(s0, 'a', day: d0.addDays(-1)).applied, isFalse);
      expect(remove(s0, 'a', day: d0.addDays(1)).applied, isFalse);
      expect(swap(s0, 'z').applied, isFalse);
      expect(remove(s0, 'z').applied, isFalse);
      expect(remove(s0, 'v').applied, isFalse);
      final AppState s1 = remove(s0, 'b').state;
      final PlanTrainingStep again = remove(s1, 'b');
      expect(again.applied, isFalse);
      expect(identical(again.state, s1), isTrue);
    });

    test('Entfernen und Rückgängig: Platz fällt weg und kehrt zurück; '
        'idempotent, anderer Tag wirkungslos', () {
      final AppState s0 = s10();
      final PlanTrainingStep r = remove(s0, 'b');
      expect(r.applied, isTrue);
      expect(r.itemId, 'b');
      expect(r.state.day.removed, <String>['b']);
      expect(ids(r.state, p()), <String>['a', 'c']);

      expect(
        applyUndoRemove(r.state, forDay: d0.addDays(1), itemId: 'b').applied,
        isFalse,
      );
      final PlanTrainingStep u = applyUndoRemove(
        r.state,
        forDay: d0,
        itemId: 'b',
      );
      expect(u.applied, isTrue);
      expect(u.state.day.removed, isEmpty);
      expect(ids(u.state, p()), <String>['a', 'b', 'c']);
      expect(
        applyUndoRemove(u.state, forDay: d0, itemId: 'b').applied,
        isFalse,
      );
    });

    test('entfernte und andere Basis-Positionen sind keine Tausch-Ziele', () {
      // b entfernt: a tauscht nicht gegen b (Basis), sondern gegen z.
      final AppState s1 = remove(s10(), 'b').state;
      expect(swap(s1, 'a').itemId, 'z');
      // Eingetauschtes z entfernt: c tauscht nicht gegen z, sondern gegen y.
      final AppState s2 = remove(swap(s10(), 'a').state, 'z').state;
      expect(ids(s2, p()), <String>['b', 'c']);
      expect(swap(s2, 'c').itemId, 'y');
      // Rückgängig bringt z an seinen Platz zurück.
      expect(
        ids(applyUndoRemove(s2, forDay: d0, itemId: 'z').state, p()),
        <String>['z', 'b', 'c'],
      );
    });

    test('Tausch und Entfernen stehen im Tagesprogramm und überleben JSON', () {
      final AppState s = remove(swap(s10(), 'a').state, 'b').state;
      final DayProgramState back = DayProgramState.fromJson(s.day.toJson(), d0);
      expect(back, s.day);
      expect(back.swapped, <String, String>{'a': 'z'});
      expect(back.removed, <String>['b']);
    });
  });
}
