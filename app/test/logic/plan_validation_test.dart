// Spiegel der Serverprüfung (save_plan, DB-T20/T22/T65): jede Verletzung nennt
// die Fehlermeldung, mit der der Server sie ablehnen würde.
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/plan_draft.dart';
import 'package:curaone/logic/plan_validation.dart';
import 'package:flutter_test/flutter_test.dart';

PlanDraft draftOf({
  List<Phase>? phases,
  List<PlanItem>? items,
  String? current = 'ph1',
}) => PlanDraft.fromPlan(
  Plan(
    id: 'plan',
    injuryId: 'i',
    version: 1,
    currentPhaseId: current,
    closed: false,
    phases:
        phases ??
        const <Phase>[
          Phase(id: 'ph1', position: 0, title: 'P1', plannedWeeks: 2),
          Phase(id: 'ph2', position: 1, title: 'P2', plannedWeeks: 2),
        ],
    items:
        items ??
        const <PlanItem>[
          PlanItem(id: 'a', phaseId: 'ph1', exerciseId: 'e1', position: 0),
          PlanItem(id: 'b', phaseId: 'ph1', exerciseId: 'e2', position: 1),
          PlanItem(id: 'c', phaseId: 'ph2', exerciseId: 'e3', position: 2),
        ],
  ),
);

PlanDraft withItem(PlanDraft d, String id, DraftItem Function(DraftItem) f) =>
    d.updateItem(id, f).draft;

void expectOne(PlanDraft d, PlanIssueCode code, {String? id, String? field}) {
  final PlanValidation v = validatePlanDraft(d);
  expect(v.issues.length, 1, reason: v.issues.toString());
  expect(v.issues.single.code, code);
  if (id != null) expect(v.issues.single.id, id);
  if (field != null) expect(v.issues.single.field, field);
}

void main() {
  test('gültiger Plan, leerer Plan', () {
    expect(validatePlanDraft(draftOf()).isValid, isTrue);
    expect(
      validatePlanDraft(
        draftOf(phases: <Phase>[], items: <PlanItem>[], current: null),
      ).isValid,
      isTrue,
    );
  });

  group('Phase', () {
    test('Titel nicht leer, auch nicht nur Unicode-Leerraum', () {
      for (final String t in <String>['', '  ', '\u00A0', '\v', '\u00A0\v ']) {
        expectOne(
          draftOf().updatePhase('ph1', title: t).draft,
          PlanIssueCode.phaseTitleRequired,
          id: 'ph1',
          field: 'title',
        );
      }
    });

    test('Wochen 1 bis 52', () {
      for (final int w in <int>[0, -1, 53, 1000]) {
        expectOne(
          draftOf().updatePhase('ph2', plannedWeeks: w).draft,
          PlanIssueCode.phaseWeeksOutOfRange,
          id: 'ph2',
          field: 'plannedWeeks',
        );
      }
      for (final int w in <int>[1, 52]) {
        expect(
          validatePlanDraft(draftOf().updatePhase('ph2', plannedWeeks: w).draft)
              .isValid,
          isTrue,
        );
      }
    });
  });

  group('Position: Zahlen', () {
    test('sets, reps, duration_sec, pause_sec: null oder > 0', () {
      for (final String field in <String>[
        'sets',
        'reps',
        'durationSec',
        'pauseSec',
      ]) {
        for (final int bad in <int>[0, -1, 2147483648]) {
          final PlanDraft d = withItem(
            draftOf(),
            'a',
            (DraftItem i) => switch (field) {
              'sets' => i.copyWith(sets: bad),
              'reps' => i.copyWith(reps: bad),
              'durationSec' => i.copyWith(durationSec: bad),
              _ => i.copyWith(pauseSec: bad),
            },
          );
          expectOne(d, PlanIssueCode.numberNotPositive, id: 'a', field: field);
        }
      }
      final PlanDraft ok = withItem(
        draftOf(),
        'a',
        (DraftItem i) =>
            i.copyWith(sets: 1, reps: 1, durationSec: 1, pauseSec: 2147483647),
      );
      expect(validatePlanDraft(ok).isValid, isTrue);
    });

    test('weight_kg: null oder > 0 und höchstens 9999,99', () {
      for (final double bad in <double>[
        0,
        -0.5,
        10000,
        9999.99001,
        double.nan,
        double.infinity,
      ]) {
        expectOne(
          withItem(draftOf(), 'a', (DraftItem i) => i.copyWith(weightKg: bad)),
          PlanIssueCode.weightOutOfRange,
          id: 'a',
          field: 'weightKg',
        );
      }
      for (final double ok in <double>[0.01, 2.5, 9999.99]) {
        expect(
          validatePlanDraft(
            withItem(draftOf(), 'a', (DraftItem i) => i.copyWith(weightKg: ok)),
          ).isValid,
          isTrue,
        );
      }
    });

    test('Übung Pflicht', () {
      expectOne(
        withItem(
          draftOf(),
          'a',
          (DraftItem i) => i.copyWith(exerciseId: '\u00A0'),
        ),
        PlanIssueCode.exerciseRequired,
        id: 'a',
      );
    });
  });

  group('Freischaltung (DB-T65)', () {
    test('active ohne Felder ist gültig; mit Datum oder Phase ungültig', () {
      expectOne(
        withItem(
          draftOf(),
          'a',
          (DraftItem i) => i.copyWith(releaseOn: const LocalDay(2027, 1, 1)),
        ),
        PlanIssueCode.releaseActiveWithFields,
        id: 'a',
      );
      expectOne(
        withItem(
          draftOf(),
          'a',
          (DraftItem i) => i.copyWith(releaseWithPhaseId: 'ph2'),
        ),
        PlanIssueCode.releaseActiveWithFields,
      );
    });

    test('prepared mit genau einem aus Datum und Phase', () {
      expectOne(
        withItem(
          draftOf(),
          'a',
          (DraftItem i) => i.copyWith(release: Release.prepared),
        ),
        PlanIssueCode.releasePreparedNeedsExactlyOne,
      );
      expectOne(
        withItem(
          draftOf(),
          'a',
          (DraftItem i) => i.copyWith(
            release: Release.prepared,
            releaseOn: const LocalDay(2027, 1, 1),
            releaseWithPhaseId: 'ph2',
          ),
        ),
        PlanIssueCode.releasePreparedNeedsExactlyOne,
      );
      for (final DraftItem Function(DraftItem) ok
          in <DraftItem Function(DraftItem)>[
            (DraftItem i) => i.copyWith(
              release: Release.prepared,
              releaseOn: const LocalDay(2027, 1, 1),
            ),
            (DraftItem i) => i.copyWith(
              release: Release.prepared,
              releaseWithPhaseId: 'ph2',
            ),
          ]) {
        expect(validatePlanDraft(withItem(draftOf(), 'a', ok)).isValid, isTrue);
      }
    });

    test('Phase muss zum selben Plan gehören (foreign_id)', () {
      final PlanValidation v = validatePlanDraft(
        withItem(
          draftOf(),
          'a',
          (DraftItem i) => i.copyWith(
            release: Release.prepared,
            releaseWithPhaseId: 'fremd',
          ),
        ),
      );
      expect(v.issues.single.code, PlanIssueCode.releasePhaseUnknown);
      expect(v.issues.single.code.serverCode, 'foreign_id');
    });
  });

  group('leichtere Variante (DB-T65)', () {
    PlanDraft variant(String id, String? base) => PlanDraft.fromPlan(
      Plan(
        id: 'plan',
        injuryId: 'i',
        version: 1,
        currentPhaseId: 'ph1',
        closed: false,
        phases: const <Phase>[
          Phase(id: 'ph1', position: 0, title: 'P1', plannedWeeks: 2),
          Phase(id: 'ph2', position: 1, title: 'P2', plannedWeeks: 2),
        ],
        items: <PlanItem>[
          PlanItem(
            id: 'a',
            phaseId: 'ph1',
            exerciseId: 'e',
            position: 0,
            easierVariantOf: id == 'a' ? base : null,
          ),
          PlanItem(
            id: 'b',
            phaseId: 'ph1',
            exerciseId: 'e',
            position: 1,
            easierVariantOf: id == 'b' ? base : null,
          ),
          const PlanItem(id: 'c', phaseId: 'ph2', exerciseId: 'e', position: 2),
        ],
      ),
    );

    test('gültig: andere Position derselben Phase', () {
      expect(validatePlanDraft(variant('b', 'a')).isValid, isTrue);
    });
    test('auf sich selbst, andere Phase, außerhalb des Plans', () {
      for (final String base in <String>['b', 'c', 'nix']) {
        expectOne(
          variant('b', base),
          PlanIssueCode.easierVariantInvalid,
          id: 'b',
        );
      }
    });
    test('Ziel ist selbst eine Variante: Kette und Zyklus', () {
      final PlanDraft chain = PlanDraft.fromPlan(
        Plan(
          id: 'plan',
          injuryId: 'i',
          version: 1,
          currentPhaseId: 'ph1',
          closed: false,
          phases: const <Phase>[
            Phase(id: 'ph1', position: 0, title: 'P', plannedWeeks: 1),
          ],
          items: const <PlanItem>[
            PlanItem(
              id: 'a',
              phaseId: 'ph1',
              exerciseId: 'e',
              position: 0,
              easierVariantOf: 'b',
            ),
            PlanItem(
              id: 'b',
              phaseId: 'ph1',
              exerciseId: 'e',
              position: 1,
              easierVariantOf: 'c',
            ),
            PlanItem(id: 'c', phaseId: 'ph1', exerciseId: 'e', position: 2),
          ],
        ),
      );
      final PlanValidation v = validatePlanDraft(chain);
      expect(v.issues.single.code, PlanIssueCode.easierVariantTargetIsVariant);
      expect(v.issues.single.id, 'a');
      final PlanDraft cycle = PlanDraft.fromPlan(
        Plan(
          id: 'plan',
          injuryId: 'i',
          version: 1,
          currentPhaseId: 'ph1',
          closed: false,
          phases: const <Phase>[
            Phase(id: 'ph1', position: 0, title: 'P', plannedWeeks: 1),
          ],
          items: const <PlanItem>[
            PlanItem(
              id: 'a',
              phaseId: 'ph1',
              exerciseId: 'e',
              position: 0,
              easierVariantOf: 'b',
            ),
            PlanItem(
              id: 'b',
              phaseId: 'ph1',
              exerciseId: 'e',
              position: 1,
              easierVariantOf: 'a',
            ),
          ],
        ),
      );
      expect(validatePlanDraft(cycle).issues.length, 2);
    });
  });

  group('aktuelle Phase (DB-T22)', () {
    const List<DraftPhase> phases = <DraftPhase>[
      DraftPhase(id: 'ph1', title: 'P1', plannedWeeks: 1),
    ];
    test('Pflicht, sobald Phasen existieren: fehlend oder fremd', () {
      for (final String? cur in <String?>[null, 'fremd']) {
        expectOne(
          PlanDraft.raw(
            planId: 'p',
            currentPhaseId: cur,
            phases: phases,
            items: const <DraftItem>[],
          ),
          PlanIssueCode.currentPhaseRequired,
          field: 'currentPhaseId',
        );
      }
    });
    test('ohne Phasen keine aktuelle Phase nötig', () {
      expect(
        validatePlanDraft(
          PlanDraft.raw(
            planId: 'p',
            currentPhaseId: null,
            phases: const <DraftPhase>[],
            items: const <DraftItem>[],
          ),
        ).isValid,
        isTrue,
      );
    });
  });

  test('Position in unbekannter Phase (foreign_id)', () {
    final PlanDraft d = PlanDraft.raw(
      planId: 'p',
      currentPhaseId: 'ph1',
      phases: const <DraftPhase>[
        DraftPhase(id: 'ph1', title: 'P', plannedWeeks: 1),
      ],
      items: const <DraftItem>[
        DraftItem(id: 'a', phaseId: 'nix', exerciseId: 'e'),
      ],
    );
    final PlanValidation v = validatePlanDraft(d);
    expect(v.issues.single.code, PlanIssueCode.itemPhaseUnknown);
    expect(v.issues.single.code.serverCode, 'foreign_id');
  });

  test('doppelte IDs', () {
    final PlanDraft d = draftOf()
        .addItem('ph1', const ExerciseDefaults(exerciseId: 'e9'), id: 'a')
        .draft;
    expect(validatePlanDraft(d).has(PlanIssueCode.duplicateId), isTrue);
  });

  test('Servercodes der Verletzungen', () {
    expect(
      PlanIssueCode.currentPhaseRequired.serverCode,
      'current_phase_required',
    );
    expect(
      PlanIssueCode.releasePreparedNeedsExactlyOne.serverCode,
      'invalid_release',
    );
    expect(
      PlanIssueCode.easierVariantInvalid.serverCode,
      'invalid_easier_variant',
    );
  });

  test('forId / forField', () {
    final PlanDraft d = withItem(
      draftOf(),
      'a',
      (DraftItem i) => i.copyWith(sets: 0, reps: 0),
    );
    final PlanValidation v = validatePlanDraft(d);
    expect(v.forId('a').length, 2);
    expect(v.forField('a', 'sets').length, 1);
    expect(v.forId('b'), isEmpty);
  });
}
