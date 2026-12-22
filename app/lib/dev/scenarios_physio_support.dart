// Gemeinsame Bausteine der Physio-Szenarien (F2-7e): Namen der erfundenen
// Patienten und Übungen aus `PhysioFakeBackend.standard` und Schrittfolgen, die
// den Weg des Nutzers abbilden (Liste, Patientenseite, Plan, Akte). Nur
// Prüfumgebung.
import '../l10n/strings_physio_de.dart';
import 'physio_preview.dart';

const String kJonas = 'Jonas Keller';
const String kLea = 'Lea';
const String kTom = 'Tom Özdemir';
const String kEva = 'Eva Schröder';
const String kIda = 'Ida Lang';
const String kKniebeuge = 'Kniebeuge am Stuhl';

/// Eine Patientin bzw. ein Patient der Liste öffnen. [practice]: erst auf den
/// Reiter „Praxis“ (Patienten anderer Hauptphysios).
List<PhysioStep> openPatientSteps(String name, {bool practice = false}) =>
    <PhysioStep>[
      if (practice) const PhysioStep.tap(SP.tabPractice),
      PhysioStep.tap(name),
    ];

/// Plan-Editor einer Patientin bzw. eines Patienten.
List<PhysioStep> openPlanSteps(String name, {bool practice = false}) =>
    <PhysioStep>[
      ...openPatientSteps(name, practice: practice),
      const PhysioStep.tap(SP.rowPlan),
    ];

/// Akte einer Patientin bzw. eines Patienten.
List<PhysioStep> openRecordSteps(String name, {bool practice = false}) =>
    <PhysioStep>[
      ...openPatientSteps(name, practice: practice),
      const PhysioStep.tap(SP.rowRecord),
    ];

/// Eine Änderung im Plan: erste Position eine Stelle nach unten (Handy im
/// Panel, am Rechner in der Zeile; „Fertig“ gibt es nur im Panel).
List<PhysioStep> dirtyPlanSteps() => <PhysioStep>[
  const PhysioStep.tap(kKniebeuge),
  // Letzter Treffer: der Knopf der Position, nicht der Pfeil einer Zeile
  // darunter.
  const PhysioStep.tap(SP.moveDown, nth: -1),
  const PhysioStep.tap(SP.done, optional: true),
];

/// „Neuer Patient“ mit gültigen Pflichtangaben (Vorname und Verletzung).
List<PhysioStep> newPatientFilledSteps() => <PhysioStep>[
  const PhysioStep.tap(SP.newPatient),
  const PhysioStep.type(0, 'Paula'),
  const PhysioStep.type(1, 'Kreuzband'),
];
