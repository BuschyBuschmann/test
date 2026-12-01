// Goldens der Szenarien: Heute (V3-2: aus `scenario_golden_test.dart`
// aufgeteilt, Bildnamen und Kennungen unverändert). Schreiber: V3-7.
// Referenzbilder entfallen seit V3-1 (v2-Optik); die Tests sind bis zur
// Neuerzeugung als Kandidaten übersprungen (siehe `scenario_golden_support`).
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/logic/world_time.dart';
import 'package:flutter_test/flutter_test.dart';

import 'scenario_golden_support.dart';

void main() {
  group('Szenario-Goldens Heute (Referenzbilder entfallen mit V3-1)', () {
    for (final String id in <String>[
      'today-standard',
      'today-empty',
      'today-done',
      'today-mode-sheet',
    ]) {
      scenarioGolden(id, PreviewConfig(scenarioId: id));
    }

    // Vier Welten × beide Themen (v2, Plan 3.6); mit V3-5 bzw. V3-7 wird daraus
    // Thema × Himmel bzw. Thema × Ansicht (Plan 5.2).
    const String id = 'today-standard';
    for (final WorldChoice world in <WorldChoice>[
      WorldChoice.morning,
      WorldChoice.midday,
      WorldChoice.evening,
      WorldChoice.night,
    ]) {
      for (final ThemeChoice theme in <ThemeChoice>[
        ThemeChoice.light,
        ThemeChoice.dark,
      ]) {
        if (world == WorldChoice.midday && theme == ThemeChoice.light) {
          continue; // = Grundwelt oben
        }
        scenarioGolden(
          '${id}_${world.name}_${theme.name}',
          PreviewConfig(scenarioId: id, world: world, theme: theme),
        );
      }
    }

    scenarioGolden(
      '${id}_hc',
      const PreviewConfig(scenarioId: id, highContrast: true),
    );
  }, skip: kGoldensRemovedV3);
}
