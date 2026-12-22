// Physio-Szenarien: Plan-Editor (Handy, Rechner, alle Zustände) und Akte
// (F2-7e, Brief E-V3-10, 9 und 10). Nur Prüfumgebung.
import '../l10n/strings_physio_de.dart';
import 'physio_fake_backend.dart';
import 'physio_preview.dart';
import 'scenarios_physio_support.dart';

const String _plan = 'plan-pat-jonas';

final List<PhysioScenario> kPhysioPlanScenarios = <PhysioScenario>[
  PhysioScenario('ph-plan', steps: openPlanSteps(kJonas)),
  PhysioScenario(
    'ph-plan-end',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      // Erst der Plan, dann scrollen: Die Patientenseite darunter ist jetzt
      // auch scrollbar und stünde sonst in der Reihenfolge vorn.
      const PhysioStep.waitFor(SP.addPhase),
      const PhysioStep.scroll(),
    ],
  ),
  PhysioScenario(
    'ph-plan-item',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      const PhysioStep.tap(kKniebeuge),
      const PhysioStep.waitFor(SP.itemPanelTitle, contains: true),
    ],
  ),
  PhysioScenario(
    'ph-plan-item-invalid',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      const PhysioStep.tap(kKniebeuge),
      const PhysioStep.waitFor(SP.setsLabel, contains: true),
      const PhysioStep.type(0, '0'),
      const PhysioStep.pause(6),
    ],
  ),
  PhysioScenario(
    'ph-plan-catalog',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      const PhysioStep.tap(SP.addExercise, optional: true),
      const PhysioStep.waitFor(SP.searchExercise),
    ],
  ),
  PhysioScenario(
    'ph-plan-added',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      const PhysioStep.tap(SP.addExercise, optional: true),
      const PhysioStep.waitFor(SP.searchExercise),
      // Handy: Tipp auf die Zeile; Rechner: „Hinzufügen“ in der Zeile.
      const PhysioStep.tap('Seitschritt mit Band', contains: true),
      const PhysioStep.tap(SP.addAction, optional: true),
      const PhysioStep.waitFor(SP.planUnsaved),
    ],
  ),
  PhysioScenario(
    'ph-plan-unsaved',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      ...dirtyPlanSteps(),
      const PhysioStep.waitFor(SP.planUnsaved),
    ],
  ),
  PhysioScenario(
    'ph-plan-saved',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      ...dirtyPlanSteps(),
      const PhysioStep.tap(SP.save),
      const PhysioStep.waitFor(SP.planSaved),
    ],
  ),
  PhysioScenario(
    'ph-plan-saving',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('savePlan'),
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      ...dirtyPlanSteps(),
      const PhysioStep.tap(SP.save),
    ],
  ),
  PhysioScenario(
    'ph-plan-validation',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      const PhysioStep.tap(SP.addPhase),
      const PhysioStep.tap(SP.done, optional: true),
      const PhysioStep.tap(SP.save),
      const PhysioStep.waitFor(SP.validationTitle, contains: true),
    ],
  ),
  PhysioScenario(
    'ph-plan-conflict',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      ...dirtyPlanSteps(),
      PhysioStep.run((PhysioWorld w) async {
        w.fake.plans[_plan]!.version = 5;
      }),
      const PhysioStep.tap(SP.save),
      const PhysioStep.waitFor(SP.conflictTitle),
    ],
  ),
  PhysioScenario(
    'ph-plan-conflict-reload',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      ...dirtyPlanSteps(),
      PhysioStep.run((PhysioWorld w) async {
        w.fake.plans[_plan]!.version = 5;
      }),
      const PhysioStep.tap(SP.save),
      const PhysioStep.waitFor(SP.conflictTitle),
      const PhysioStep.tap(SP.reload),
      const PhysioStep.waitFor(SP.reloadTitle),
    ],
  ),
  PhysioScenario(
    'ph-plan-closed',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      ...dirtyPlanSteps(),
      PhysioStep.run((PhysioWorld w) async {
        w.fake.plans[_plan]!.closed = true;
      }),
      const PhysioStep.tap(SP.save),
      const PhysioStep.waitFor(SP.closedTitle),
    ],
  ),
  PhysioScenario(
    'ph-plan-save-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('savePlan', PhysioFakeBackend.offline),
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      ...dirtyPlanSteps(),
      const PhysioStep.tap(SP.save),
      const PhysioStep.waitFor(SP.offlineTitle),
    ],
  ),
  PhysioScenario(
    'ph-plan-leave-dialog',
    sizes: PhysioSizes.phoneOnly,
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      ...dirtyPlanSteps(),
      const PhysioStep.tap(kJonas),
      const PhysioStep.waitFor(SP.discardTitle),
    ],
  ),
  PhysioScenario(
    'ph-plan-nav-dialog',
    sizes: PhysioSizes.desktopOnly,
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      ...dirtyPlanSteps(),
      const PhysioStep.tap(SP.navAccount),
      const PhysioStep.waitFor(SP.discardTitle),
    ],
  ),
  PhysioScenario(
    'ph-plan-skip-warning',
    steps: <PhysioStep>[
      ...openPlanSteps(kJonas),
      const PhysioStep.tap(SP.addPhase),
      const PhysioStep.tap(SP.currentPhaseLabel),
      const PhysioStep.pause(8),
    ],
  ),
  PhysioScenario('ph-plan-empty', steps: openPlanSteps(kLea)),
  PhysioScenario(
    'ph-plan-templates',
    steps: <PhysioStep>[
      ...openPlanSteps(kLea),
      const PhysioStep.tap(SP.applyTemplate),
      const PhysioStep.waitFor('Kreuzband Basis', contains: true),
    ],
  ),
  // E-V3-11: ohne aktive Verletzung gibt es kein „Plan bearbeiten“. Der leere
  // Editor ist erreichbar, wenn die Verletzung aktiv ist, der Plan aber fehlt
  // (Altdaten): Ida mit wieder geöffneter Verletzung und ohne Plan.
  PhysioScenario(
    'ph-plan-none',
    prepare: (PhysioFakeBackend f) {
      f.injuries['inj-pat-ida']!.closedOn = null;
      f.plans.remove('plan-pat-ida');
    },
    steps: openPlanSteps(kIda),
  ),
  PhysioScenario(
    'ph-plan-loading',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('loadPlanForEdit'),
    steps: <PhysioStep>[
      ...openPatientSteps(kJonas),
      const PhysioStep.tap(SP.editPlan),
    ],
  ),
  PhysioScenario(
    'ph-plan-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadPlanForEdit', PhysioFakeBackend.offline),
    steps: openPlanSteps(kJonas),
  ),
  PhysioScenario(
    'ph-plan-error-server',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadPlanForEdit', PhysioFakeBackend.timeout),
    steps: openPlanSteps(kJonas),
  ),
];

/// Behandler „Dr. Sommer“, Termine und Eintrag von Jonas Keller.
const String _sommer = 'Dr. Sommer';

final List<PhysioScenario> kPhysioRecordScenarios = <PhysioScenario>[
  PhysioScenario('ph-record', steps: openRecordSteps(kJonas)),
  PhysioScenario(
    'ph-record-end',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.waitFor(SP.addAppointment),
      const PhysioStep.scroll(),
    ],
  ),
  PhysioScenario('ph-record-empty', steps: openRecordSteps(kLea)),
  PhysioScenario(
    'ph-record-loading',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('loadRecord'),
    steps: <PhysioStep>[
      ...openPatientSteps(kJonas),
      const PhysioStep.tap(SP.rowRecord),
    ],
  ),
  PhysioScenario(
    'ph-record-error-offline',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadRecord', PhysioFakeBackend.offline),
    steps: openRecordSteps(kJonas),
  ),
  PhysioScenario(
    'ph-record-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadRecord', PhysioFakeBackend.timeout),
    steps: openRecordSteps(kJonas),
  ),
  PhysioScenario(
    'ph-record-treater-new',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.tap(SP.addTreater),
      const PhysioStep.waitFor(SP.recRole),
    ],
  ),
  PhysioScenario(
    'ph-record-treater-invalid',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.tap(SP.addTreater),
      const PhysioStep.waitFor(SP.recRole),
      const PhysioStep.tap(SP.save),
      const PhysioStep.waitFor(SP.treaterRoleRequired),
    ],
  ),
  PhysioScenario(
    'ph-record-treater-filled',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.tap(SP.addTreater),
      const PhysioStep.waitFor(SP.recRole),
      const PhysioStep.tap(SP.roleSuggestionOrtho),
      const PhysioStep.type(1, 'Dr. Weber'),
      const PhysioStep.type(2, '0711 123456'),
    ],
  ),
  PhysioScenario(
    'ph-record-treater-edit',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      PhysioStep.tap(SP.editOf(_sommer)),
      const PhysioStep.waitFor(SP.deleteTreater),
    ],
  ),
  PhysioScenario(
    'ph-record-treater-delete-dialog',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      PhysioStep.tap(SP.editOf(_sommer)),
      const PhysioStep.tap(SP.deleteTreater),
      const PhysioStep.waitFor(SP.deleteTreaterTitle),
    ],
  ),
  PhysioScenario(
    'ph-record-treater-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('saveTreater', PhysioFakeBackend.offline),
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.tap(SP.addTreater),
      const PhysioStep.waitFor(SP.recRole),
      const PhysioStep.type(0, 'Arzt'),
      const PhysioStep.type(1, 'Dr. Weber'),
      const PhysioStep.tap(SP.save),
      const PhysioStep.waitFor(SP.offlineTitle),
    ],
  ),
  PhysioScenario(
    'ph-record-treater-saving',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('saveTreater'),
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.tap(SP.addTreater),
      const PhysioStep.waitFor(SP.recRole),
      const PhysioStep.type(0, 'Arzt'),
      const PhysioStep.type(1, 'Dr. Weber'),
      const PhysioStep.tap(SP.save),
    ],
  ),
  PhysioScenario(
    'ph-record-treater-discard',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.tap(SP.addTreater),
      const PhysioStep.waitFor(SP.recRole),
      const PhysioStep.type(0, 'Arzt'),
      const PhysioStep.tap(SP.close, nth: -1),
      const PhysioStep.waitFor(SP.discardTitle),
    ],
  ),
  PhysioScenario(
    'ph-record-appt-new',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.tap(SP.addAppointment),
      const PhysioStep.waitFor(SP.recTitleField),
    ],
  ),
  PhysioScenario(
    'ph-record-appt-invalid',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.tap(SP.addAppointment),
      const PhysioStep.waitFor(SP.recTitleField),
      const PhysioStep.tap(SP.save),
      const PhysioStep.waitFor(SP.recTitleRequired),
    ],
  ),
  PhysioScenario(
    'ph-record-appt-edit',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      PhysioStep.tap(SP.editOf('Kontrolle')),
      const PhysioStep.waitFor(SP.deleteAppointment),
    ],
  ),
  PhysioScenario(
    'ph-record-history-new',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.tap(SP.addHistory),
      const PhysioStep.waitFor(SP.recKind),
    ],
  ),
  PhysioScenario(
    'ph-record-history-invalid',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      const PhysioStep.tap(SP.addHistory),
      const PhysioStep.waitFor(SP.recKind),
      const PhysioStep.tap(SP.save),
      const PhysioStep.waitFor(SP.recordKindRequired),
    ],
  ),
  PhysioScenario(
    'ph-record-history-edit',
    steps: <PhysioStep>[
      ...openRecordSteps(kJonas),
      PhysioStep.tap(SP.editOf('Kreuzbandplastik'), contains: true),
      const PhysioStep.waitFor(SP.deleteHistory),
    ],
  ),
];
