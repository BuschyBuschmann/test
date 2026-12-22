// Physio-Szenarien: Patientenliste, Patientenseite (Hauptphysio-Panel,
// Patientendaten, Neuer Code) und „Neuer Patient“ samt Zugangsanzeige
// (F2-7e, Brief E-V3-10, 6 bis 8). Nur Prüfumgebung.
import '../l10n/strings_physio_de.dart';
import '../logic/framework.dart' show PatientStatus;
import 'physio_fake_backend.dart';
import 'physio_preview.dart';
import 'scenarios_physio_support.dart';

/// Alle Patienten der eigenen Praxis gehören einem anderen Physio.
void _noOwnPatients(PhysioFakeBackend f) {
  for (final FakePatientRow p in f.patients.values) {
    if (p.practiceId == 'practice-1') p.mainPhysioId = 'ph-ben';
  }
}

/// Die Praxis hat keine Patienten.
void _noPatients(PhysioFakeBackend f) {
  f.patients.removeWhere(
    (String _, FakePatientRow p) => p.practiceId == 'practice-1',
  );
}

final List<PhysioScenario> kPhysioListScenarios = <PhysioScenario>[
  // --- Liste ---------------------------------------------------------------
  PhysioScenario('ph-list'),
  PhysioScenario(
    'ph-list-practice',
    steps: <PhysioStep>[const PhysioStep.tap(SP.tabPractice)],
  ),
  PhysioScenario(
    'ph-list-search',
    steps: <PhysioStep>[const PhysioStep.type(0, 'Jo')],
  ),
  PhysioScenario(
    'ph-list-no-match',
    steps: <PhysioStep>[const PhysioStep.type(0, 'zzz')],
  ),
  PhysioScenario(
    'ph-list-no-match-practice',
    steps: <PhysioStep>[
      const PhysioStep.tap(SP.tabPractice),
      const PhysioStep.type(0, 'zzz'),
    ],
  ),
  PhysioScenario('ph-list-empty-mine', prepare: _noOwnPatients),
  PhysioScenario(
    'ph-list-empty-practice',
    prepare: _noPatients,
    steps: <PhysioStep>[const PhysioStep.tap(SP.tabPractice)],
  ),
  PhysioScenario(
    'ph-list-loading',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('loadPatientList'),
  ),
  PhysioScenario(
    'ph-list-error-offline',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadPatientList', PhysioFakeBackend.offline),
  ),
  PhysioScenario(
    'ph-list-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadPatientList', PhysioFakeBackend.timeout),
  ),
  PhysioScenario(
    'ph-list-deleting',
    prepare: (PhysioFakeBackend f) =>
        f.patients['pat-eva']!.status = PatientStatus.deleting,
  ),

  // --- Patientenseite --------------------------------------------------------
  PhysioScenario('ph-patient', steps: openPatientSteps(kJonas)),
  PhysioScenario('ph-patient-invited', steps: openPatientSteps(kLea)),
  PhysioScenario(
    'ph-patient-code-expired',
    steps: openPatientSteps(kTom, practice: true),
  ),
  PhysioScenario('ph-patient-deleted', steps: openPatientSteps(kEva)),
  PhysioScenario('ph-patient-closed', steps: openPatientSteps(kIda)),
  PhysioScenario(
    'ph-patient-loading',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('loadPatient'),
    steps: <PhysioStep>[const PhysioStep.tap(kJonas)],
  ),
  PhysioScenario(
    'ph-patient-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('loadPatient', PhysioFakeBackend.offline),
    steps: openPatientSteps(kJonas),
  ),
  PhysioScenario(
    'ph-patient-main-physio',
    steps: <PhysioStep>[
      ...openPatientSteps(kJonas),
      const PhysioStep.tap(SP.rowMainPhysio),
      const PhysioStep.waitFor(SP.currentMark),
    ],
  ),
  PhysioScenario(
    'ph-patient-data',
    steps: <PhysioStep>[
      ...openPatientSteps(kJonas),
      const PhysioStep.tap(SP.rowPatientData),
      const PhysioStep.waitFor(SP.lastNameLabel),
    ],
  ),
  PhysioScenario(
    'ph-patient-data-invalid',
    steps: <PhysioStep>[
      ...openPatientSteps(kJonas),
      const PhysioStep.tap(SP.rowPatientData),
      const PhysioStep.waitFor(SP.lastNameLabel),
      const PhysioStep.type(1, ''),
      const PhysioStep.tap(SP.save),
    ],
  ),
  PhysioScenario(
    'ph-patient-regenerate-dialog',
    steps: <PhysioStep>[
      ...openPatientSteps(kJonas),
      const PhysioStep.tap(SP.regenerate),
      const PhysioStep.waitFor(SP.regenerateTitle),
    ],
  ),
  PhysioScenario(
    'ph-patient-regenerate-invited-dialog',
    steps: <PhysioStep>[
      ...openPatientSteps(kLea),
      const PhysioStep.tap(SP.regenerate),
      const PhysioStep.waitFor(SP.regenerateTitle),
    ],
  ),
  PhysioScenario(
    'ph-patient-new-code',
    steps: <PhysioStep>[
      ...openPatientSteps(kLea),
      const PhysioStep.tap(SP.regenerate),
      const PhysioStep.waitFor(SP.regenerateTitle),
      const PhysioStep.tap(SP.regenerate, nth: -1),
      const PhysioStep.waitFor(SP.codeShownOnce),
    ],
  ),
  PhysioScenario(
    'ph-patient-new-code-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('regenerateInvitation', PhysioFakeBackend.offline),
    steps: <PhysioStep>[
      ...openPatientSteps(kLea),
      const PhysioStep.tap(SP.regenerate),
      const PhysioStep.waitFor(SP.regenerateTitle),
      const PhysioStep.tap(SP.regenerate, nth: -1),
      const PhysioStep.waitFor(SP.regenerateFailed),
    ],
  ),

  // --- Neuer Patient ---------------------------------------------------------
  PhysioScenario(
    'ph-new-empty',
    steps: <PhysioStep>[const PhysioStep.tap(SP.newPatient)],
  ),
  PhysioScenario('ph-new-valid', steps: newPatientFilledSteps()),
  PhysioScenario(
    'ph-new-issues',
    steps: <PhysioStep>[
      const PhysioStep.tap(SP.newPatient),
      const PhysioStep.type(0, 'Paula'),
      const PhysioStep.type(1, ''),
      const PhysioStep.submit(1),
    ],
  ),
  PhysioScenario(
    'ph-new-more',
    steps: <PhysioStep>[
      const PhysioStep.tap(SP.newPatient),
      const PhysioStep.tap(SP.moreDetails),
      const PhysioStep.type(0, 'Paula'),
      const PhysioStep.type(1, 'Kreuzband'),
      const PhysioStep.type(2, 'Wolf'),
    ],
  ),
  PhysioScenario(
    'ph-new-templates',
    steps: <PhysioStep>[
      const PhysioStep.tap(SP.newPatient),
      const PhysioStep.type(0, 'Paula'),
      const PhysioStep.tap(SP.templateLabel),
      const PhysioStep.waitFor(SP.templateGroupExamples),
    ],
  ),
  PhysioScenario(
    'ph-new-template-chosen',
    steps: <PhysioStep>[
      const PhysioStep.tap(SP.newPatient),
      const PhysioStep.type(0, 'Paula'),
      const PhysioStep.tap(SP.templateLabel),
      const PhysioStep.tap('Kreuzband Basis'),
      const PhysioStep.waitFor(SP.injuryFromTemplate),
    ],
  ),
  PhysioScenario(
    'ph-new-templates-failed',
    prepare: (PhysioFakeBackend f) => f
      ..failNext('loadTemplates', PhysioFakeBackend.offline)
      ..failNext('loadTemplates', PhysioFakeBackend.offline),
    steps: <PhysioStep>[
      const PhysioStep.tap(SP.newPatient),
      const PhysioStep.type(0, 'Paula'),
      const PhysioStep.tap(SP.templateLabel),
      const PhysioStep.pause(15),
    ],
  ),
  PhysioScenario(
    'ph-new-saving',
    loops: true,
    prepare: (PhysioFakeBackend f) => f.hold('createPatient'),
    steps: <PhysioStep>[
      ...newPatientFilledSteps(),
      const PhysioStep.tap(SP.create),
    ],
  ),
  PhysioScenario(
    'ph-new-error',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('createPatient', PhysioFakeBackend.offline),
    steps: <PhysioStep>[
      ...newPatientFilledSteps(),
      const PhysioStep.tap(SP.create),
      const PhysioStep.waitFor(SP.inputsKept, contains: true),
    ],
  ),
  PhysioScenario(
    'ph-new-error-server',
    prepare: (PhysioFakeBackend f) =>
        f.failNext('createPatient', PhysioFakeBackend.timeout),
    steps: <PhysioStep>[
      ...newPatientFilledSteps(),
      const PhysioStep.tap(SP.create),
      const PhysioStep.waitFor(SP.inputsKept, contains: true),
    ],
  ),
  PhysioScenario(
    'ph-new-qr',
    steps: <PhysioStep>[
      ...newPatientFilledSteps(),
      const PhysioStep.tap(SP.create),
      const PhysioStep.waitFor(SP.codeShownOnce),
    ],
  ),
  PhysioScenario(
    'ph-new-expired',
    prepare: (PhysioFakeBackend f) =>
        f.invitationValidity = const Duration(days: -1),
    steps: <PhysioStep>[
      ...newPatientFilledSteps(),
      const PhysioStep.tap(SP.create),
      const PhysioStep.waitFor(SP.statusCodeExpired),
    ],
  ),
];
