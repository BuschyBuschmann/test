// Goldens der Code-Start-Seiten (F2-4a2): Kandidaten zur Sichtung durch den
// `ui-designer`. Hell für jede Seite; dunkel, Hoher Kontrast, 200 % Schrift
// und 320 dp für die Hauptseiten (Zugang, Einwilligung, Neuanmeldung).
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

void main() {
  group('Szenario-Goldens Code-Start (F2-4a2, Kandidaten)', () {
    for (final String id in <String>[
      'cs-look',
      'cs-code-empty',
      'cs-code-filled',
      'cs-code-checking',
      'cs-code-invalid',
      'cs-code-network',
      'cs-rebound',
      'cs-rebound-look',
      'cs-lost-other',
      'cs-lost-ended',
      'cs-consent',
      'cs-consent-error',
      'cs-consent-offline',
      'cs-consent-sending',
    ]) {
      scenarioGolden(
        id,
        PreviewConfig(scenarioId: id),
        loops: id == 'cs-code-checking' || id == 'cs-consent-sending',
      );
    }

    for (final String id in <String>[
      'cs-code-empty',
      'cs-code-network',
      'cs-rebound-look',
      'cs-consent',
    ]) {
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
    }
    scenarioGolden(
      'cs-code-empty_320',
      const PreviewConfig(scenarioId: 'cs-code-empty'),
      size: Viewports.small,
    );
    scenarioGolden(
      'cs-consent_320',
      const PreviewConfig(scenarioId: 'cs-consent'),
      size: Viewports.small,
    );
  });
}
