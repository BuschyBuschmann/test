// Kürzungsanzeige (F2-6c1-K; Brief E-V3-9, UI-L5-30 bis -35): reine Logik
// `shortenedAmountOf`, `shortenedItemsForDay` (konsistent mit
// `fallbackToday`), `TodayData` (shortened, unshortenedMinutes) und
// `DailyCheckupDay.reopen`.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/daily_checkup_draft.dart';
import 'package:curaone/logic/day_program.dart';
import 'package:curaone/logic/fallback_today.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/path_derivation.dart';
import 'package:curaone/logic/plan_today_view.dart';
import 'package:curaone/logic/plan_training.dart';
import 'package:curaone/ui/today/today_data.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

PlanItem it({int? sets, int? reps, int? durationSec, String id = 'i'}) =>
    PlanItem(
      id: id,
      phaseId: 'p',
      exerciseId: 'e',
      position: 1,
      sets: sets,
      reps: reps,
      durationSec: durationSec,
    );

Framework fw({List<PlanItem>? items}) {
  final Framework base = sampleFramework(
    plan0: plan(
      phases: <Phase>[phase('p1', 0, weeks: 6)],
      currentPhaseId: 'p1',
      items:
          items ??
          <PlanItem>[
            item('a', phaseId: 'p1', position: 0, sets: 3, reps: 10),
            item('b', phaseId: 'p1', position: 1, sets: 2, durationSec: 30),
          ],
    ),
  );
  final LocalDay ref = d0.addDays(-14);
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

AppState stateOf() => AppState.initial(d0);

TodayData dataOf(Framework f, {int? pain}) {
  final AppState s = stateOf();
  return TodayData.fromPlan(
    state: s,
    today: d0,
    framework: f,
    derived: derivePath(
      demo: false,
      framework: f,
      injuryDate: null,
      completedUnitIds: s.path.completedUnitIds,
      today: d0,
    ),
    pain: pain,
  );
}

void main() {
  group('shortenedAmountOf', () {
    test('Sätze und Wiederholungen: „2 × 12 statt 3 × 12“', () {
      final ShortenedInfo? i = shortenedAmountOf(
        it(sets: 2, reps: 12),
        it(sets: 3, reps: 12),
      );
      expect(i, isNotNull);
      expect(i!.amountText, S.shortAmount('2 × 12', '3 × 12'));
      expect(i.detailText, S.shortDetail('2', '3', S.shortUnitSets));
      expect(i.isLighter, isFalse);
    });

    test('Sätze und Dauer', () {
      final ShortenedInfo? i = shortenedAmountOf(
        it(sets: 1, durationSec: 30),
        it(sets: 2, durationSec: 30),
      );
      expect(i!.amountText, S.shortAmount('1 × 30', '2 × 30'));
    });

    test('nur Sätze: „2 statt 3 Sätze“', () {
      final ShortenedInfo? i = shortenedAmountOf(it(sets: 2), it(sets: 3));
      expect(i!.amountText, S.shortAmount('2', S.amountSets(3)));
    });

    test('nur Dauer, gleiche Einheit: „20 statt 30 Sek.“', () {
      final ShortenedInfo? i = shortenedAmountOf(
        it(durationSec: 20),
        it(durationSec: 30),
      );
      expect(i!.amountText, S.shortAmount('20', S.amountSeconds(30)));
      expect(i.detailText, S.shortDetail('20', '30', S.shortUnitSeconds));
    });

    test('nur Wiederholungen: „8 statt 12 Wdh.“', () {
      final ShortenedInfo? i = shortenedAmountOf(it(reps: 8), it(reps: 12));
      expect(i!.amountText, S.shortAmount('8', S.amountReps(12)));
      expect(i.detailText, S.shortDetail('8', '12', S.shortUnitReps));
    });

    test('unterschiedliche Einheit: volle Texte auf beiden Seiten', () {
      final ShortenedInfo? i = shortenedAmountOf(
        it(durationSec: 30),
        it(durationSec: 120),
      );
      expect(
        i!.amountText,
        S.shortAmount(S.amountSeconds(30), S.amountMinutes(2)),
      );
    });

    test('nichts geändert: null', () {
      expect(
        shortenedAmountOf(it(sets: 3, reps: 10), it(sets: 3, reps: 10)),
        isNull,
      );
    });
  });

  group('shortenedItemsForDay (konsistent mit fallbackToday)', () {
    final Framework f = fw();
    final AppState s = stateOf();

    Map<String, ShortenedItem> changed(int? pain) => shortenedItemsForDay(
      plan: f.plan!,
      day: s.day,
      timeChoice: s.prefs.timeChoice,
      pain: pain,
    );

    test('Schwelle: 5 und ohne Schmerzwert leer, 6 gefüllt', () {
      expect(changed(null), isEmpty);
      expect(changed(5), isEmpty);
      expect(changed(6), isNotEmpty);
    });

    test('jede gezeigte Position weicht in der Menge vom Plan ab und ist die '
        'von fallbackToday gezeigte', () {
      final FallbackToday fb = fallbackToday(
        plan: f.plan!,
        localDay: d0,
        timeChoice: s.prefs.timeChoice,
        pain: 8,
      );
      final Map<String, ShortenedItem> map = changed(8);
      final Map<String, PlanItem> shown = <String, PlanItem>{
        for (final ShortenedSlot sl in fb.slots) sl.shown.id: sl.shown,
      };
      for (final MapEntry<String, ShortenedItem> e in map.entries) {
        expect(shown, contains(e.key));
        expect(e.value.lighter, isFalse);
        expect(shortenedAmountOf(shown[e.key]!, e.value.planned), isNotNull);
      }
      // a (3 × 10) wird auf 2 Sätze gekürzt.
      expect(map['a']?.planned.sets, 3);
      expect(shown['a']?.sets, 2);
    });

    test('abgehakte Position bleibt unverändert und steht nicht darin', () {
      final DayProgramState checked = s.day.copyWith(
        checked: const <String>['a'],
      );
      final Map<String, ShortenedItem> map = shortenedItemsForDay(
        plan: f.plan!,
        day: checked,
        timeChoice: s.prefs.timeChoice,
        pain: 8,
      );
      expect(map, isNot(contains('a')));
    });

    test('leichtere Variante: lighter, Schlüssel ist die Variante', () {
      final Framework v = fw(
        items: <PlanItem>[
          item('a', phaseId: 'p1', position: 0, sets: 3, reps: 10),
          item(
            'a-easy',
            phaseId: 'p1',
            position: 1,
            sets: 2,
            reps: 8,
            easierVariantOf: 'a',
          ),
        ],
      );
      final Map<String, ShortenedItem> map = shortenedItemsForDay(
        plan: v.plan!,
        day: s.day,
        timeChoice: s.prefs.timeChoice,
        pain: 8,
      );
      expect(map['a-easy']?.lighter, isTrue);
      expect(map['a-easy']?.planned.id, 'a');
    });
  });

  group('TodayData', () {
    final Framework f = fw();

    test('ohne Schmerz oder unter der Schwelle: nicht gekürzt', () {
      for (final int? p in <int?>[null, 0, 5]) {
        final TodayData d = dataOf(f, pain: p);
        expect(d.shortened, isFalse, reason: 'pain $p');
        expect(d.unshortenedMinutes, 0);
        expect(
          d.exercises.every((DisplayedExercise e) => e.shortened == null),
          isTrue,
        );
      }
    });

    test(
      'Schmerz 8: gekürzt, ursprüngliche Minuten größer, „x statt y“ an a',
      () {
        final TodayData plain = dataOf(f);
        final TodayData d = dataOf(f, pain: 8);
        expect(d.shortened, isTrue);
        expect(d.unshortenedMinutes, greaterThan(0));
        final DisplayedExercise a = d.exercises.firstWhere(
          (DisplayedExercise e) => e.id == 'a',
        );
        expect(a.shortened, isNotNull);
        expect(a.shortened!.amountText, S.shortAmount('2 × 10', '3 × 10'));
        expect(
          a.reps,
          isNot(plain.exercises.firstWhere((e) => e.id == 'a').reps),
        );
        expect(
          d.unshortenedMinutes,
          greaterThanOrEqualTo(totalMinutes(d.exercises)),
        );
      },
    );
  });

  group('DailyCheckupDay.reopen', () {
    test('dismissed -> open (gleicher Tag), sonst unverändert', () {
      const DailyCheckupDay open = DailyCheckupDay.open(d0);
      final DailyCheckupDay dismissed = open.dismiss();
      final DailyCheckupDay again = dismissed.reopen();
      expect(again.stage, DailyCheckupStage.open);
      expect(again.day, d0);
      expect(identical(open.reopen(), open), isTrue);
    });
  });
}
