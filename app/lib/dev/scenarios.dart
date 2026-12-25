// Szenario-Registry der Prüfumgebung (Plan 3, 12.4, 12.5). Ein Szenario ist
// ein benannter Bildschirminhalt (hier: Baustein-Tafeln aus U2a; die
// Zustandsliste 12.4 füllen die Pakete U2b bis U4 nach). Dieselbe Registry
// dient der Matrix (`test/matrix/`), den Goldens und `main_preview` im
// Browser (`?scenario=<id>`).
//
// Marker-Schlüssel (`PreviewKeys`) bezeichnen Elemente, die die Prüfungen
// brauchen: Overlays (Nav, Button-Gruppe, Snackbar, Primärbutton-Reihe),
// Kopf, den Hauptscrollbereich, den Primärbutton und Messpunkte für die
// Pipette. Fehlt ein Marker, entfällt die jeweilige Prüfung.
//
// **V3-2:** Die Szenarien liegen jetzt in Bereichsdateien (`scenarios_*.dart`,
// Typen in `scenario_core.dart`, gemeinsame Zustände in
// `scenario_support.dart`); diese Datei registriert sie in der bisherigen
// Reihenfolge und exportiert die Typen, damit die Importe unverändert bleiben.
export 'scenario_core.dart';

import 'scenario_core.dart';
import 'scenarios_akte_plan.dart';
import 'scenarios_checkup.dart';
import 'scenarios_app.dart';
import 'scenarios_code_start.dart';
import 'scenarios_components.dart';
import 'scenarios_exercise_images.dart';
import 'scenarios_iceberg.dart';
import 'scenarios_path.dart';
import 'scenarios_path_plan.dart';
import 'scenarios_session.dart';
import 'scenarios_today.dart';
import 'scenarios_today_plan.dart';

/// Alle Szenarien, in der Reihenfolge der Kontaktbögen.
final List<Scenario> kScenarios = <Scenario>[
  ...kComponentScenarios,
  ...kOnboardingScenarios,
  ...kCodeStartScenarios,
  ...kPathScenarios,
  ...kTodayScenarios,
  ...kShellScenarios,
  ...kIcebergScenarios,
  ...kPathPlanScenarios,
  ...kTodayPlanScenarios,
  ...kRecordScenarios,
  ...kSessionScenarios,
  ...kAbschlussScenarios,
  ...kCheckupScenarios,
  ...kExerciseImageScenarios,
];

Scenario? scenarioById(String id) {
  for (final Scenario s in kScenarios) {
    if (s.id == id) return s;
  }
  return null;
}
