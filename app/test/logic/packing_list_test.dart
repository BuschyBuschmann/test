// Packliste der geführten Session (Plan F2-5, Abschnitt 3; L4-A2, L4-A3).
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/day_program.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/packing_list.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';

Exercise ex(String id, List<String> materials) =>
    Exercise(id: id, name: id, description: '', materials: materials);

void main() {
  test('zusammengeführt ohne Groß-/Kleinschreibung, getrimmt, Schreibweise '
      'des ersten Vorkommens, stabile Reihenfolge, betroffene Positionen', () {
    final Map<String, Exercise> byId = <String, Exercise>{
      'e1': ex('e1', <String>[' Theraband ', 'Matte']),
      'e2': ex('e2', <String>['matte', 'Stuhl', '  ']),
      'e3': ex('e3', <String>['THERABAND']),
    };
    final List<PackingEntry> list = packingList(
      items: <({String itemId, String exerciseId})>[
        (itemId: 'a', exerciseId: 'e1'),
        (itemId: 'b', exerciseId: 'e2'),
        (itemId: 'c', exerciseId: 'e3'),
        (itemId: 'd', exerciseId: 'unbekannt'),
      ],
      exerciseById: (String id) => byId[id],
    );
    expect(list, <PackingEntry>[
      const PackingEntry(
        key: 'theraband',
        label: 'Theraband',
        itemIds: <String>['a', 'c'],
      ),
      const PackingEntry(
        key: 'matte',
        label: 'Matte',
        itemIds: <String>['a', 'b'],
      ),
      const PackingEntry(key: 'stuhl', label: 'Stuhl', itemIds: <String>['b']),
    ]);
  });

  test('ohne Material: leer (kein Packlisten-Schritt, A3)', () {
    expect(
      packingList(
        items: <({String itemId, String exerciseId})>[
          (itemId: 'a', exerciseId: 'e1'),
        ],
        exerciseById: (String id) => ex(id, const <String>[]),
      ),
      isEmpty,
    );
  });

  test('Tausch-Ziel: nur freigegebene Position derselben Phase, nie eine '
      'Variante; ohne Kandidat null', () {
    final Plan p = plan(
      items: <PlanItem>[
        item('a', position: 0, sets: 1, reps: 10),
        item('v', position: 1, sets: 1, reps: 5, easierVariantOf: 'a'),
        item('x', phaseId: 'ph2', position: 2, sets: 1, reps: 5),
        item('b', position: 3, sets: 30, reps: 30),
      ],
    );
    final DayProgramState day = DayProgramState.fresh(
      const LocalDay(2026, 10, 7),
    );
    final PlanItem? target = packingSwapTarget(
      plan: p,
      day: day,
      timeChoice: 10,
      itemId: 'a',
    );
    expect(target?.id, 'b');
    final Plan only = plan(items: <PlanItem>[item('a', sets: 1, reps: 10)]);
    expect(
      packingSwapTarget(plan: only, day: day, timeChoice: 10, itemId: 'a'),
      isNull,
    );
  });
}
