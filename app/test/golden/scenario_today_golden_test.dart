// Goldens der Szenarien: Heute (V3-7, Kandidaten; Sichtung durch den
// `ui-designer`, Freigabe nach V3-K). Nach Plan 5.2: Heute A (Anzeigetafel)
// hell, dunkel, Hoher Kontrast, 200 % und 320 dp, dazu die Zustände eingefroren,
// alles erledigt, leer mit Plan, Woche 12 („diese Woche“) und nach Woche 12;
// Heute D (Kartenstapel) hell, dunkel, Hoher Kontrast, 200 % und 320 dp, alles
// erledigt und Liste mit „als Nächstes“; die Einheit-Varianten (Ziel-Training,
// Phasen-Abschluss, Return to Sport, Wochenziel geschafft) je A und D; Laden und
// Fehler. Nicht gebaut (RF-B3 a, kommen mit F2-4b): „kein Plan“ (Hinweis „Dein
// Physio stellt deinen Plan noch zusammen“), Kästchen, Check-up-Einstieg.
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

void main() {
  group('Szenario-Goldens Heute (V3-7, Kandidaten)', () {
    for (final String id in <String>[
      // Heute A: Standard und Zustände.
      'today-standard',
      'today-frozen',
      'today-done',
      'today-empty',
      'today-week12',
      'today-after12',
      // Einheit-Varianten (Brief 7.1a).
      'today-goal',
      'today-goal-reached',
      'today-phase-end',
      'today-rts',
      // Heute D.
      'today-cards',
      'today-cards-next',
      'today-cards-done',
      'today-cards-goal',
      'today-cards-phase-end',
      'today-cards-rts',
      // Sheets, Dialog, Fehler.
      'today-mode-sheet',
      'today-detail',
      'today-custom-dialog',
      'today-error',
    ]) {
      scenarioGolden(id, PreviewConfig(scenarioId: id));
    }

    // Laden (Brief 8): statische Platzhalter vor dem Ring (der Ring ist eine
    // Dauerschleife, `pumpAndSettle` käme nie zur Ruhe).
    testWidgets('scenario_today-loading', (WidgetTester tester) async {
      setViewport(tester, Viewports.phone);
      await tester.pumpWidget(
        const PreviewApp(config: PreviewConfig(scenarioId: 'today-loading')),
      );
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await expectLater(
        find.byType(PreviewApp),
        matchesGoldenFile('goldens/scenario_today-loading.png'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final String id in <String>['today-standard', 'today-cards']) {
      scenarioGolden(
        '${id}_dark',
        PreviewConfig(scenarioId: id, theme: ThemeChoice.dark),
      );
      scenarioGolden(
        '${id}_hc',
        PreviewConfig(scenarioId: id, highContrast: true),
      );
      scenarioGolden(
        '${id}_scale2',
        PreviewConfig(scenarioId: id, textScale: 2),
      );
      scenarioGolden(
        '${id}_320',
        PreviewConfig(scenarioId: id),
        size: Viewports.small,
      );
    }
    for (final String id in <String>[
      'today-goal-reached',
      'today-cards-done',
      'today-rts',
    ]) {
      scenarioGolden(
        '${id}_dark',
        PreviewConfig(scenarioId: id, theme: ThemeChoice.dark),
      );
    }
  });
}
