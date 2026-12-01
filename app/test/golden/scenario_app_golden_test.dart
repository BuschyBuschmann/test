// Goldens der Szenarien: Shell, Profil, Chats, Onboarding, Deine Daten (V3-2: aus `scenario_golden_test.dart`
// aufgeteilt, Bildnamen und Kennungen unverändert). Schreiber: V3-3 und V3-4.
// Referenzbilder entfallen seit V3-1 (v2-Optik). **Profil und Darstellung**
// (V3-3) sind als Kandidaten neu erzeugt (Sichtung durch den `ui-designer`,
// Freigabe nach V3-K); Chats, Onboarding und Deine Daten bleiben bis V3-4
// übersprungen (siehe `scenario_golden_support`).
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

void main() {
  // V3-3: Profil und Darstellung (Brief 7.11, 5.2) als Kandidaten.
  group('Szenario-Goldens Profil und Darstellung (V3-3, Kandidaten)', () {
    for (final String id in <String>[
      'profile',
      'profile-look-sheet',
      'profile-display-sheet',
      'profile-display-bottom',
      'profile-display-schedule',
      'profile-sky-sheet',
    ]) {
      scenarioGolden(id, PreviewConfig(scenarioId: id));
    }

    // Dunkles Thema, Hoher Kontrast, 200 % Schrift und 320 dp.
    for (final String id in <String>[
      'profile',
      'profile-look-sheet',
      'profile-display-sheet',
      'profile-display-bottom',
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
      'profile_320',
      const PreviewConfig(scenarioId: 'profile'),
      size: Viewports.small,
    );
    scenarioGolden(
      'profile-display-sheet_320',
      const PreviewConfig(scenarioId: 'profile-display-sheet'),
      size: Viewports.small,
    );
  });

  group('Szenario-Goldens App (Referenzbilder entfallen mit V3-1)', () {
    for (final String id in <String>[
      'chats',
      'data-sheet',
      'data-sheet-dirty',
      'data-delete-dialog',
      'data-discard-dialog',
      'data-privacy',
      // Onboarding.
      'ob0-look',
      'ob0-look-ohne',
      'ob1-name',
      'ob1-name-ohne',
      'ob2',
      'ob3-acl',
      'ob3-muscle',
      'ob4-date',
      'ob2-privacy',
    ]) {
      scenarioGolden(id, PreviewConfig(scenarioId: id));
    }

    // Look-Schritt: Dunkel, 200 % Schrift und 320 dp (Ergänzung 1, 10).
    scenarioGolden(
      'ob0-look_dark',
      const PreviewConfig(scenarioId: 'ob0-look', theme: ThemeChoice.dark),
    );
    scenarioGolden(
      'ob0-look_scale2',
      const PreviewConfig(scenarioId: 'ob0-look', textScale: 2),
    );
    scenarioGolden(
      'ob0-look_320',
      const PreviewConfig(scenarioId: 'ob0-look'),
      size: Viewports.small,
    );

    // Jeder Screen einmal mit Hohem Kontrast.
    for (final String id in <String>[
      'chats',
      'ob0-look',
      'ob1-name',
      'data-sheet',
    ]) {
      scenarioGolden(
        '${id}_hc',
        PreviewConfig(scenarioId: id, highContrast: true),
      );
    }
  }, skip: kGoldensRemovedV3);
}
