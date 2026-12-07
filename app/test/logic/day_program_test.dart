import 'dart:convert';

import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/day_program.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/streak.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/builders.dart';

List<String> ids(List<DisplayedExercise> l) =>
    l.map((DisplayedExercise e) => e.id).toList();

void main() {
  final DayProgramState fresh = DayProgramState.fresh(kToday);

  group('deriveExercises', () {
    test('Ableitung je Zeitwahl: Anzahl und Summe 10/20/30', () {
      expect(deriveExercises(fresh, 10), hasLength(2));
      expect(deriveExercises(fresh, 20), hasLength(4));
      expect(deriveExercises(fresh, 30), hasLength(6));
      expect(totalMinutes(deriveExercises(fresh, 10)), 10);
      expect(totalMinutes(deriveExercises(fresh, 20)), 20);
      expect(totalMinutes(deriveExercises(fresh, 30)), 30);
    });

    test('Entfernen: Liste kürzer, Überschrift folgt (UI-26, B-6)', () {
      final DayProgramState d = removeExercise(fresh, 'ex-bruecke');
      final List<DisplayedExercise> l = deriveExercises(d, 20);
      expect(ids(l), isNot(contains('ex-bruecke')));
      expect(l, hasLength(3));
      expect(exercisesHeading(l), 'Übungen · ca. 13 Min');
      expect(
        exercisesHeading(deriveExercises(fresh, 20)),
        'Übungen · ca. 20 Min',
      );
      expect(
        exercisesHeading(deriveExercises(fresh, 10)),
        'Übungen · ca. 10 Min',
      );
    });

    test('Entfernen aller Übungen: Überschrift nur „Übungen“', () {
      DayProgramState d = fresh;
      for (final String id in ids(deriveExercises(fresh, 20))) {
        d = removeExercise(d, id);
      }
      expect(deriveExercises(d, 20), isEmpty);
      expect(exercisesHeading(deriveExercises(d, 20)), 'Übungen');
    });

    test('Tauschen ersetzt zyklisch, ID bleibt, Dauer bleibt', () {
      DayProgramState d = swapExercise(fresh, 'ex-kniebeuge');
      DisplayedExercise e = deriveExercises(d, 20).first;
      expect(e.id, 'ex-kniebeuge');
      expect(e.name, 'Aufstehen vom Stuhl');
      expect(e.minutes, 6);
      d = swapExercise(d, 'ex-kniebeuge');
      expect(deriveExercises(d, 20).first.name, 'Mini-Kniebeuge an der Wand');
      d = swapExercise(d, 'ex-kniebeuge');
      expect(
        deriveExercises(d, 20).first.name,
        'Kniebeuge am Stuhl',
      ); // zyklisch
      expect(totalMinutes(deriveExercises(d, 20)), 20);
    });

    test('Tauschen: unbekannte und eigene IDs bleiben wirkungslos', () {
      expect(swapExercise(fresh, 'gibt-es-nicht'), fresh);
      final DayProgramState withCustom = addCustom(
        fresh,
        const CustomExercise(
          id: 'custom-1',
          name: 'X',
          reps: '3 × 10',
          minutes: 5,
        ),
      );
      expect(swapExercise(withCustom, 'custom-1'), withCustom);
      expect(deriveExercises(withCustom, 20).last.canSwap, isFalse);
    });

    test('Eigene Übung steht am Ende und zählt in die Summe', () {
      final DayProgramState d = addCustom(
        fresh,
        const CustomExercise(
          id: 'custom-1',
          name: 'Eigene',
          reps: '2 × 8',
          minutes: 4,
        ),
      );
      final List<DisplayedExercise> l = deriveExercises(d, 10);
      expect(l.last.name, 'Eigene');
      expect(l.last.isCustom, isTrue);
      expect(totalMinutes(l), 14);
    });

    test('Zeitwechsel erhält Änderungen per ID', () {
      DayProgramState d = removeExercise(fresh, 'ex-wade');
      d = swapExercise(d, 'ex-kniebeuge');
      for (final int t in <int>[10, 20, 30]) {
        final List<DisplayedExercise> l = deriveExercises(d, t);
        expect(ids(l), isNot(contains('ex-wade')), reason: '$t');
        expect(l.first.name, 'Aufstehen vom Stuhl', reason: '$t');
      }
      // Entfernte ID einer größeren Zeitwahl bleibt gemerkt.
      d = removeExercise(d, 'ex-ausfall');
      expect(ids(deriveExercises(d, 20)), isNot(contains('ex-ausfall')));
      expect(ids(deriveExercises(d, 30)), isNot(contains('ex-ausfall')));
    });

    test(
      'Entfernen ist idempotent; unbekannte ID wirkungslos; eigene Übung',
      () {
        final DayProgramState once = removeExercise(fresh, 'ex-wade');
        expect(removeExercise(once, 'ex-wade'), once);
        expect(removeExercise(fresh, 'nix'), fresh);
        final DayProgramState c = addCustom(
          fresh,
          const CustomExercise(
            id: 'custom-1',
            name: 'X',
            reps: 'r',
            minutes: 1,
          ),
        );
        expect(removeExercise(c, 'custom-1').custom, isEmpty);
        expect(removeExercise(c, 'custom-1').removed, isEmpty);
      },
    );
  });

  group('CustomExercise.fromInput (N-16)', () {
    test('Name Pflicht, Vorgaben als Rückfall', () {
      expect(CustomExercise.fromInput(id: 'a', name: '   '), isNull);
      final CustomExercise e = CustomExercise.fromInput(
        id: 'a',
        name: ' Plank ',
      )!;
      expect(e.name, 'Plank');
      expect(e.reps, '3 × 10');
      expect(e.minutes, 5);
      final CustomExercise f = CustomExercise.fromInput(
        id: 'a',
        name: 'Plank',
        reps: ' 2 × 30 Sek. ',
        minutes: '8',
      )!;
      expect((f.reps, f.minutes), ('2 × 30 Sek.', 8));
      expect(
        CustomExercise.fromInput(id: 'a', name: 'P', minutes: 'abc')!.minutes,
        5,
      );
      expect(
        CustomExercise.fromInput(id: 'a', name: 'P', minutes: '0')!.minutes,
        5,
      );
      expect(
        CustomExercise.fromInput(id: 'a', name: 'P', minutes: '-3')!.minutes,
        5,
      );
    });
  });

  group('JSON', () {
    test('Roundtrip aller Felder', () {
      final DayProgramState d = DayProgramState(
        dayKey: kToday,
        removed: const <String>['ex-wade'],
        swaps: const <String, int>{'ex-kniebeuge': 2},
        custom: const <CustomExercise>[
          CustomExercise(id: 'custom-1', name: 'X', reps: '3 × 10', minutes: 5),
        ],
        done: true,
      );
      expect(DayProgramState.fromJson(d.toJson(), kToday), d);
    });
    test('Demo-JSON bleibt byte-gleich: neue Schlüssel nur bei Inhalt', () {
      final Json j = DayProgramState.fresh(kToday).toJson();
      expect(
        jsonEncode(j),
        '{"dayKey":"2026-10-07","removed":[],"swaps":{},"custom":[],'
        '"done":false}',
      );
      expect(j.containsKey('checked'), isFalse);
      expect(j.containsKey('swapped'), isFalse);
      expect(j.containsKey('undoBase'), isFalse);
    });

    test('Roundtrip der Backend-Felder checked, swapped, undoBase', () {
      final DayProgramState d = DayProgramState(
        dayKey: kToday,
        done: true,
        checked: const <String>['pi-1', 'pi-3'],
        swapped: const <String, String>{'pi-2': 'pi-9'},
        undoBase: DayUndoBase(
          streak: const StreakState(
            count: 4,
            freezes: 1,
            lastTrainingDay: LocalDay(2026, 10, 6),
          ),
          completedUnitIds: const <String>['u-1'],
          pulsePending: 'u-1',
          celebrationDay: const LocalDay(2026, 10, 6),
          celebrationUnitId: 'u-1',
        ),
      );
      final Json j = d.toJson();
      expect(j['checked'], <String>['pi-1', 'pi-3']);
      expect(j['swapped'], <String, String>{'pi-2': 'pi-9'});
      final DayProgramState back = DayProgramState.fromJson(
        jsonDecode(jsonEncode(j)) as Json,
        kToday,
      );
      expect(back, d);
      expect(back.hashCode, d.hashCode);
    });

    test('undoBase ohne Feier und ohne Puls', () {
      final DayProgramState d = DayProgramState(
        dayKey: kToday,
        checked: const <String>['pi-1'],
        undoBase: const DayUndoBase(streak: StreakState()),
      );
      final DayProgramState back = DayProgramState.fromJson(
        jsonDecode(jsonEncode(d.toJson())) as Json,
        kToday,
      );
      expect(back, d);
      expect(back.undoBase!.celebrationDay, isNull);
      expect(back.undoBase!.pulsePending, isNull);
    });

    test('copyWith: Felder setzen, behalten, undoBase löschen', () {
      final DayProgramState a = DayProgramState.fresh(kToday).copyWith(
        checked: const <String>['x'],
        swapped: const <String, String>{'a': 'b'},
        undoBase: const DayUndoBase(streak: StreakState()),
      );
      expect(a.copyWith(done: true).checked, <String>['x']);
      expect(a.copyWith(done: true).undoBase, isNotNull);
      final DayProgramState cleared = a.copyWith(clearUndoBase: true);
      expect(cleared.undoBase, isNull);
      expect(cleared == a, isFalse);
      expect(
        a.copyWith(checked: const <String>[]).toJson().containsKey('checked'),
        isFalse,
      );
    });

    test('Altes Dokument ohne neue Felder lädt mit Standardwerten', () {
      final DayProgramState d = DayProgramState.fromJson(<String, Object?>{
        'dayKey': '2026-10-07',
        'done': true,
      }, kToday);
      expect(d.checked, isEmpty);
      expect(d.swapped, isEmpty);
      expect(d.undoBase, isNull);
    });

    test('Unlesbare Backend-Felder werfen UnreadableDataException', () {
      for (final Map<String, Object?> bad in <Map<String, Object?>>[
        <String, Object?>{'checked': 'x'},
        <String, Object?>{
          'swapped': <String, Object?>{'a': 1},
        },
        <String, Object?>{'undoBase': 'x'},
        <String, Object?>{
          'undoBase': <String, Object?>{
            'streak': <String, Object?>{'count': -1},
          },
        },
      ]) {
        expect(
          () => DayProgramState.fromJson(bad, kToday),
          throwsA(isA<UnreadableDataException>()),
          reason: '$bad',
        );
      }
    });
  });
}
