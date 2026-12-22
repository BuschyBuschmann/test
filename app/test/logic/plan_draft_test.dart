import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/plan_draft.dart';
import 'package:flutter_test/flutter_test.dart';

Plan samplePlan() => Plan(
  id: 'plan',
  injuryId: 'inj',
  version: 3,
  currentPhaseId: 'ph1',
  closed: false,
  phases: const <Phase>[
    Phase(id: 'ph1', position: 0, title: 'Schutz', plannedWeeks: 2),
    Phase(id: 'ph2', position: 1, title: 'Aufbau', plannedWeeks: 4),
    Phase(id: 'ph3', position: 2, title: 'Belastung', plannedWeeks: 6),
  ],
  items: const <PlanItem>[
    PlanItem(id: 'a', phaseId: 'ph1', exerciseId: 'e1', position: 0, sets: 3),
    PlanItem(
      id: 'b',
      phaseId: 'ph1',
      exerciseId: 'e2',
      position: 1,
      easierVariantOf: 'a',
    ),
    PlanItem(id: 'c', phaseId: 'ph1', exerciseId: 'e3', position: 2),
    PlanItem(
      id: 'd',
      phaseId: 'ph2',
      exerciseId: 'e1',
      position: 0,
      release: Release.prepared,
      releaseWithPhaseId: 'ph3',
    ),
  ],
);

List<String> ids(PlanDraft d, String phase) =>
    d.itemsOfPhase(phase).map((DraftItem i) => i.id).toList();

void main() {
  group('fromPlan und isDirty', () {
    test('geladener Stand ist nicht geändert', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan());
      expect(d.isDirty, isFalse);
      expect(d.currentPhaseId, 'ph1');
      expect(ids(d, 'ph1'), <String>['a', 'b', 'c']);
    });

    test('Änderung und Rückänderung', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan());
      final PlanDraft changed = d
          .updatePhase('ph1', title: 'Schutzphase')
          .draft;
      expect(changed.isDirty, isTrue);
      expect(
        changed.updatePhase('ph1', title: 'Schutz').draft.isDirty,
        isFalse,
      );
    });

    test('Umordnen ist eine Änderung', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan());
      expect(d.moveItem('c', 0).draft.isDirty, isTrue);
      expect(d.movePhase('ph3', 0).draft.isDirty, isTrue);
    });
  });

  group('toSavePayload', () {
    test('Format von save_plan, lückenlos nummeriert, Positionen je Phase', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan())
          .removeItem('b')
          .draft
          .addItem(
            'ph2',
            const ExerciseDefaults(
              exerciseId: 'e9',
              sets: 2,
              weightKg: 5.5,
              pauseSec: 30,
            ),
            id: 'n',
          )
          .draft;
      final Json p = d.toSavePayload();
      expect(p['plan_id'], 'plan');
      expect(p['current_phase_id'], 'ph1');
      final List<Json> phases = (p['phases']! as List<Json>);
      expect(phases.map((Json x) => x['position']), <int>[0, 1, 2]);
      expect(phases.first.keys.toSet(), <String>{
        'id',
        'position',
        'title',
        'planned_weeks',
      });
      final List<Json> items = (p['items']! as List<Json>);
      expect(
        items.map((Json x) => '${x['phase_id']}:${x['id']}:${x['position']}'),
        <String>['ph1:a:0', 'ph1:c:1', 'ph2:d:0', 'ph2:n:1'],
      );
      final Json n = items.last;
      expect(n['exercise_id'], 'e9');
      expect(n['sets'], 2);
      expect(n['weight_kg'], 5.5);
      expect(n['pause_sec'], 30);
      expect(n['release'], 'active');
      expect(n.keys.toSet(), <String>{
        'id',
        'phase_id',
        'exercise_id',
        'position',
        'sets',
        'reps',
        'duration_sec',
        'weight_kg',
        'pause_sec',
        'load_note',
        'release',
        'release_on',
        'release_with_phase_id',
        'easier_variant_of',
      });
      expect(items[2]['release'], 'prepared');
      expect(items[2]['release_with_phase_id'], 'ph3');
    });

    test('Titel getrimmt, leere Notiz entfällt, Datum als YYYY-MM-DD', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan())
          .updatePhase('ph1', title: '\u00A0Schutz\v')
          .draft
          .updateItem(
            'a',
            (DraftItem i) => i.copyWith(
              loadNote: '\u00A0',
              release: Release.prepared,
              releaseOn: const LocalDay(2027, 1, 5),
            ),
          )
          .draft;
      final Json p = d.toSavePayload();
      expect((p['phases']! as List<Json>).first['title'], 'Schutz');
      final Json a = (p['items']! as List<Json>).first;
      expect(a['load_note'], isNull);
      expect(a['release_on'], '2027-01-05');
    });

    test('ohne Phasen: current_phase_id null', () {
      PlanDraft d = PlanDraft.fromPlan(samplePlan());
      for (final String id in <String>['ph1', 'ph2', 'ph3']) {
        d = d.deletePhase(id).draft;
      }
      final Json p = d.toSavePayload();
      expect(p['current_phase_id'], isNull);
      expect(p['phases'], isEmpty);
      expect(p['items'], isEmpty);
    });
  });

  group('Phasen', () {
    test('erste Phase wird aktuell, weitere nicht', () {
      PlanDraft d = PlanDraft.fromPlan(
        Plan(
          id: 'p',
          injuryId: 'i',
          version: 1,
          currentPhaseId: null,
          closed: false,
          phases: const <Phase>[],
          items: const <PlanItem>[],
        ),
      );
      d = d.addPhase(title: 'Eins', plannedWeeks: 2, id: 'x').draft;
      expect(d.currentPhaseId, 'x');
      d = d.addPhase(title: 'Zwei', plannedWeeks: 2, id: 'y', index: 0).draft;
      expect(d.currentPhaseId, 'x');
      expect(d.phases.map((DraftPhase p) => p.id), <String>['y', 'x']);
    });

    test('ändern, ordnen', () {
      PlanDraft d = PlanDraft.fromPlan(samplePlan());
      d = d.updatePhase('ph2', plannedWeeks: 8).draft;
      expect(d.phaseById('ph2')!.plannedWeeks, 8);
      expect(d.phaseById('ph2')!.title, 'Aufbau');
      d = d.movePhase('ph1', 2).draft;
      expect(d.phases.map((DraftPhase p) => p.id), <String>[
        'ph2',
        'ph3',
        'ph1',
      ]);
      expect(d.movePhase('nix', 0).draft, same(d));
    });

    test(
      'Löschen: Positionen weg, Freischaltung geräumt, aktuelle Phase neu',
      () {
        final PlanDraft d = PlanDraft.fromPlan(samplePlan());
        final DraftEdit e = d.deletePhase('ph3');
        expect(e.notices, <DraftNotice>{DraftNotice.releasesCleared});
        final DraftItem dd = e.draft.itemById('d')!;
        expect(dd.releaseWithPhaseId, isNull);
        expect(dd.release, Release.prepared);

        final DraftEdit cur = d.deletePhase('ph1');
        expect(cur.notices, <DraftNotice>{
          DraftNotice.itemsRemoved,
          DraftNotice.currentPhaseReset,
        });
        expect(cur.draft.currentPhaseId, 'ph2');
        expect(cur.draft.itemById('a'), isNull);
      },
    );

    test('Löschen aller Phasen: keine aktuelle Phase, kein Hinweis darauf', () {
      PlanDraft d = PlanDraft.fromPlan(samplePlan());
      d = d.deletePhase('ph2').draft.deletePhase('ph3').draft;
      final DraftEdit last = d.deletePhase('ph1');
      expect(last.draft.currentPhaseId, isNull);
      expect(last.has(DraftNotice.currentPhaseReset), isFalse);
    });

    test('aktuelle Phase setzen nur auf vorhandene', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan());
      expect(d.setCurrentPhase('ph3').draft.currentPhaseId, 'ph3');
      expect(d.setCurrentPhase('nix').draft.currentPhaseId, 'ph1');
    });
  });

  group('Positionen', () {
    test('hinzufügen mit Vorgaben an einer Stelle der Phase', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan());
      final PlanDraft n = d
          .addItem(
            'ph1',
            const ExerciseDefaults(exerciseId: 'e5'),
            id: 'n',
            index: 1,
          )
          .draft;
      expect(ids(n, 'ph1'), <String>['a', 'n', 'b', 'c']);
      expect(ids(n, 'ph2'), <String>['d']);
      expect(
        d.addItem('nix', const ExerciseDefaults(exerciseId: 'e')).draft,
        same(d),
      );
      final PlanDraft last = d
          .addItem('ph3', const ExerciseDefaults(exerciseId: 'e5'), id: 'z')
          .draft;
      expect(ids(last, 'ph3'), <String>['z']);
    });

    test('ändern lässt ID, Phase und Variante unberührt', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan())
          .updateItem(
            'b',
            (DraftItem i) =>
                i.copyWith(reps: 12, phaseId: 'ph3', easierVariantOf: null),
          )
          .draft;
      final DraftItem b = d.itemById('b')!;
      expect(b.reps, 12);
      expect(b.phaseId, 'ph1');
      expect(b.easierVariantOf, 'a');
    });

    test('copyWith kann Felder auf null zurücksetzen', () {
      const DraftItem i = DraftItem(
        id: 'x',
        phaseId: 'p',
        exerciseId: 'e',
        sets: 3,
      );
      expect(i.copyWith(sets: null).sets, isNull);
      expect(i.copyWith(reps: 2).sets, 3);
    });

    test('ordnen innerhalb der Phase', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan());
      expect(ids(d.moveItem('c', 0).draft, 'ph1'), <String>['c', 'a', 'b']);
      expect(ids(d.moveItem('a', 99).draft, 'ph1'), <String>['b', 'c', 'a']);
      expect(ids(d.moveItem('a', 99).draft, 'ph2'), <String>['d']);
    });

    test('entfernen löst Varianten', () {
      final DraftEdit e = PlanDraft.fromPlan(samplePlan()).removeItem('a');
      expect(e.notices, <DraftNotice>{DraftNotice.variantsDetached});
      expect(e.draft.itemById('b')!.easierVariantOf, isNull);
      expect(e.draft.itemById('a'), isNull);
      final DraftEdit v = PlanDraft.fromPlan(samplePlan()).removeItem('b');
      expect(v.notices, isEmpty);
    });

    test('in andere Phase verschieben löst Varianten in beide Richtungen', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan());
      final DraftEdit base = d.moveItemToPhase('a', 'ph2');
      expect(base.notices, <DraftNotice>{DraftNotice.variantsDetached});
      expect(base.draft.itemById('b')!.easierVariantOf, isNull);
      expect(base.draft.itemById('a')!.phaseId, 'ph2');
      expect(ids(base.draft, 'ph2'), <String>['d', 'a']);
      expect(ids(base.draft, 'ph1'), <String>['b', 'c']);

      final DraftEdit variant = d.moveItemToPhase('b', 'ph3');
      expect(variant.draft.itemById('b')!.easierVariantOf, isNull);
      expect(variant.draft.itemById('b')!.phaseId, 'ph3');

      final DraftEdit same = d.moveItemToPhase('a', 'ph1');
      expect(same.draft, same.draft);
      expect(ids(same.draft, 'ph1'), <String>['a', 'b', 'c']);
    });
  });

  group('leichtere Variante', () {
    test('setzen und lösen', () {
      PlanDraft d = PlanDraft.fromPlan(samplePlan());
      final DraftEdit e = d.setEasierVariant('c', 'a');
      expect(e.notices, isEmpty);
      expect(e.draft.itemById('c')!.easierVariantOf, 'a');
      d = e.draft.clearEasierVariant('c').draft;
      expect(d.itemById('c')!.easierVariantOf, isNull);
    });

    test('abgelehnt: selbst, andere Phase, Ziel ist Variante, Position hat Varianten', () {
      final PlanDraft d = PlanDraft.fromPlan(samplePlan());
      for (final List<String> pair in <List<String>>[
        <String>['c', 'c'],
        <String>['c', 'd'],
        <String>['c', 'b'],
        <String>['a', 'c'],
        <String>['c', 'nix'],
      ]) {
        final DraftEdit e = d.setEasierVariant(pair[0], pair[1]);
        expect(e.notices, <DraftNotice>{
          DraftNotice.variantRejected,
        }, reason: '$pair');
        expect(e.draft, same(d));
      }
    });
  });

  group('phaseSkipWarning', () {
    final List<DraftPhase> phases = PlanDraft.fromPlan(samplePlan()).phases;
    test('Vorrücken nennt die verlassenen Phasen', () {
      expect(phaseSkipWarning(phases, 'ph1', 'ph2')!.passedPhaseIds, <String>[
        'ph1',
      ]);
      expect(phaseSkipWarning(phases, 'ph1', 'ph3')!.passedPhaseIds, <String>[
        'ph1',
        'ph2',
      ]);
    });
    test('Rückschritt, gleiche oder unbekannte Phase: kein Hinweis', () {
      expect(phaseSkipWarning(phases, 'ph3', 'ph1'), isNull);
      expect(phaseSkipWarning(phases, 'ph2', 'ph2'), isNull);
      expect(phaseSkipWarning(phases, 'nix', 'ph2'), isNull);
      expect(phaseSkipWarning(phases, null, 'ph2'), isNull);
    });
  });

  group('fromTemplatePayload', () {
    final Json template = <String, Object?>{
      'phases': <Json>[
        <String, Object?>{
          'title': 'Schutz',
          'planned_weeks': 2,
          'items': <Json>[
            <String, Object?>{'exercise_id': 'e1', 'sets': 3, 'reps': 10},
            <String, Object?>{
              'exercise_id': 'e2',
              'easier_variant_of': 0,
              'weight_kg': 2.5,
            },
          ],
        },
        <String, Object?>{
          'title': 'Aufbau',
          'planned_weeks': 4,
          'items': <Json>[
            <String, Object?>{
              'exercise_id': 'e3',
              'release': 'prepared',
              'release_with_phase': 0,
            },
            <String, Object?>{
              'exercise_id': 'e4',
              'release': 'prepared',
              'release_on': '2027-02-01',
            },
          ],
        },
      ],
    };

    test('neue IDs, Indizes aufgelöst, erste Phase aktuell, geändert', () {
      int n = 0;
      final PlanDraft d = PlanDraft.fromTemplatePayload(
        template,
        planId: 'plan',
        newId: () => 'id${n++}',
      );
      expect(d.phases.map((DraftPhase p) => p.id), <String>['id0', 'id1']);
      expect(d.currentPhaseId, 'id0');
      expect(d.items.length, 4);
      final DraftItem second = d.items[1];
      expect(second.easierVariantOf, d.items[0].id);
      expect(second.weightKg, 2.5);
      expect(d.items[2].releaseWithPhaseId, 'id0');
      expect(d.items[3].releaseOn, const LocalDay(2027, 2, 1));
      expect(d.items.map((DraftItem i) => i.id).toSet().length, 4);
      expect(d.isDirty, isTrue);
    });

    test('Indizes außerhalb sind unlesbar', () {
      final Json bad = <String, Object?>{
        'phases': <Json>[
          <String, Object?>{
            'title': 'x',
            'planned_weeks': 1,
            'items': <Json>[
              <String, Object?>{'exercise_id': 'e', 'easier_variant_of': 3},
            ],
          },
        ],
      };
      expect(
        () => PlanDraft.fromTemplatePayload(bad, planId: 'p'),
        throwsA(isA<UnreadableDataException>()),
      );
    });

    test('leere Vorlage ist nicht geändert', () {
      final PlanDraft d = PlanDraft.fromTemplatePayload(<String, Object?>{
        'phases': <Json>[],
      }, planId: 'p');
      expect(d.isDirty, isFalse);
      expect(d.currentPhaseId, isNull);
    });
  });
}
