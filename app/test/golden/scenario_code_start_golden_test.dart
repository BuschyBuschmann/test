// Goldens der Code-Start-Seiten (F2-4a2): Kandidaten zur Sichtung durch den
// `ui-designer`. Hell für jede Seite; dunkel, Hoher Kontrast, 200 % Schrift
// und 320 dp für die Hauptseiten (Zugang, Einwilligung, Neuanmeldung).
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/ui/components/code_field.dart';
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
      'cs-lost-unconfirmed',
      'cs-lost-ended',
      'cs-consent',
      'cs-consent-error',
      'cs-consent-offline',
      'cs-consent-sending',
      'cs-code-focus',
      'cs-code-already-used',
      'cs-code-expired',
      'cs-code-too-many',
      'cs-code-not-allowed',
      'cs-code-bad-chars',
      'cs-delete-dialog',
      'cs-delete-offline',
      'cs-delete-unclear',
      'cs-delete-local',
      'cs-delete-detached-local',
      'cs-decline-dialog',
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
      'cs-code-focus',
      'cs-consent-error',
      'cs-consent-offline',
      'cs-consent-sending',
      'cs-rebound',
      'cs-lost-other',
      'cs-lost-unconfirmed',
      'cs-lost-ended',
      'cs-delete-dialog',
      'cs-delete-offline',
      'cs-delete-unclear',
      'cs-delete-local',
      'cs-delete-detached-local',
      'cs-decline-dialog',
    ]) {
      final bool loops = id == 'cs-consent-sending';
      scenarioGolden(
        '${id}_dark',
        PreviewConfig(scenarioId: id, theme: ThemeChoice.dark),
        loops: loops,
      );
      scenarioGolden(
        '${id}_hc',
        PreviewConfig(scenarioId: id, highContrast: true),
        loops: loops,
      );
      // Diese vier stehen unten mit gescrolltem Ende.
      if (!<String>{
        'cs-consent-error',
        'cs-consent-offline',
        'cs-consent-sending',
        'cs-delete-dialog',
      }.contains(id)) {
        scenarioGolden(
          '${id}_scale2',
          PreviewConfig(scenarioId: id, textScale: 2),
          loops: loops,
        );
      }
      scenarioGolden(
        '${id}_320',
        PreviewConfig(scenarioId: id),
        size: Viewports.small,
        loops: loops,
      );
    }

    // Code-Fehler bei 320 dp und 200 % (M-8): zum Fehlerblock gescrollt.
    for (final String id in <String>[
      'cs-code-already-used',
      'cs-code-expired',
      'cs-code-too-many',
      'cs-code-not-allowed',
      'cs-code-bad-chars',
    ]) {
      scenarioGolden(
        '${id}_320_scale2',
        PreviewConfig(scenarioId: id, textScale: 2),
        size: Viewports.small,
        // Das Feld steht oben, der Fehlerblock darunter.
        reveal: () => find.byType(CodeField),
        revealAtTop: true,
      );
    }

    // 200 %: gescrollt bis zu Fehlerblock bzw. Knöpfen.
    for (final String id in <String>[
      'cs-consent-error',
      'cs-consent-offline',
      'cs-consent-sending',
    ]) {
      scenarioGolden(
        '${id}_scale2',
        PreviewConfig(scenarioId: id, textScale: 2),
        loops: id == 'cs-consent-sending',
        reveal: () => find.text(S.csConsentDecline),
      );
    }
    scenarioGolden(
      'cs-delete-dialog_scale2',
      const PreviewConfig(scenarioId: 'cs-delete-dialog', textScale: 2),
      reveal: () => find.text(S.cancel),
    );
  });
}
