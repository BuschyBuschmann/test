// Registry der Physio-Szenarien `ph-*` (F2-7e). Eigene Liste neben `kScenarios`:
// siehe `physio_preview.dart`. Dieselbe Registry dient der Matrix
// (`test/matrix/matrix_physio_test.dart`), den Goldens
// (`test/golden/scenario_physio_golden_test.dart`) und
// `main_physio_preview.dart` im Browser (`?scenario=<id>`).
import 'physio_preview.dart';
import 'scenarios_physio_exercises.dart';
import 'scenarios_physio_list.dart';
import 'scenarios_physio_login.dart';
import 'scenarios_physio_overview.dart';
import 'scenarios_physio_plan.dart';

export 'physio_preview.dart' show PhysioScenario, PhysioSizes, PhysioStart;

/// Alle Physio-Szenarien, in der Reihenfolge der Kontaktbögen.
final List<PhysioScenario> kPhysioScenarios = <PhysioScenario>[
  ...kPhysioLoginScenarios,
  ...kPhysioListScenarios,
  ...kPhysioPlanScenarios,
  ...kPhysioRecordScenarios,
  ...kPhysioOverviewScenarios,
  ...kPhysioExerciseScenarios,
];

PhysioScenario? physioScenarioById(String id) {
  for (final PhysioScenario s in kPhysioScenarios) {
    if (s.id == id) return s;
  }
  return null;
}
