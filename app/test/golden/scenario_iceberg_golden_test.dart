// Goldens der Szenarien: Eisberg (V3-2: aus `scenario_golden_test.dart`
// aufgeteilt, Bildnamen und Kennungen unverändert). Schreiber: V3-6.
// Referenzbilder entfallen seit V3-1 (v2-Optik); die Tests sind bis zur
// Neuerzeugung als Kandidaten übersprungen (siehe `scenario_golden_support`).
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/scenarios_iceberg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // V3-6 ergänzt hier die Goldens nach Plan 5.2 (je Szenario in
  // `kIcebergScenarios` ein Bild über `scenarioGolden`).
  test('Bereichsliste Eisberg ist angelegt', () {
    expect(kIcebergScenarios, isNotNull);
  });
}
