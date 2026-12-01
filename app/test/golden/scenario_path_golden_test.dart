// Goldens der Szenarien: Pfad (V3-5, Kandidaten; Sichtung durch den
// `ui-designer`, Freigabe nach V3-K). Pfad A (Spielplan) nach Plan 5.2: hell,
// dunkel, Hoher Kontrast, 200 % und 320 dp, Hinweis offen, Woche 1 und 12, die
// Einheit-Varianten (Ziel-Training, Phasen-Abschluss, Return to Sport) und
// Laden/Fehler. Bis V3-6 zeigt auch der Eisberg den Spielplan.
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

void main() {
  group('Szenario-Goldens Pfad A (V3-5, Kandidaten)', () {
    for (final String id in <String>[
      'path-active',
      'path-hint-locked',
      'path-goal-hint',
      'path-week1',
      'path-week12',
      'path-goal-today',
      'path-phase-end-today',
      'rts-current',
      'path-end',
      'path-outlook-hint',
      'path-frozen',
      'path-bubble-greeting',
      'path-error',
    ]) {
      scenarioGolden(id, PreviewConfig(scenarioId: id));
    }

    // Laden (Brief 8): statische Platzhalter vor dem Ring (der Ring ist eine
    // Dauerschleife, `pumpAndSettle` käme nie zur Ruhe).
    testWidgets('scenario_path-loading', (WidgetTester tester) async {
      setViewport(tester, Viewports.phone);
      await tester.pumpWidget(
        const PreviewApp(config: PreviewConfig(scenarioId: 'path-loading')),
      );
      // Das Skript öffnet den Pfad; der Ring läuft danach (Dauerschleife).
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await expectLater(
        find.byType(PreviewApp),
        matchesGoldenFile('goldens/scenario_path-loading.png'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    const String id = 'path-active';
    scenarioGolden(
      '${id}_dark',
      const PreviewConfig(scenarioId: id, theme: ThemeChoice.dark),
    );
    scenarioGolden(
      '${id}_hc',
      const PreviewConfig(scenarioId: id, highContrast: true),
    );
    scenarioGolden(
      '${id}_scale2',
      const PreviewConfig(scenarioId: id, textScale: 2),
    );
    scenarioGolden(
      '${id}_320',
      const PreviewConfig(scenarioId: id),
      size: Viewports.small,
    );
    scenarioGolden(
      'path-goal-today_dark',
      const PreviewConfig(
        scenarioId: 'path-goal-today',
        theme: ThemeChoice.dark,
      ),
    );
    scenarioGolden(
      'rts-current_dark',
      const PreviewConfig(scenarioId: 'rts-current', theme: ThemeChoice.dark),
    );
  });
}
