// Goldens der Szenarien: Shell, Profil, Chats, Onboarding, Deine Daten (V3-2: aus `scenario_golden_test.dart`
// aufgeteilt, Bildnamen und Kennungen unverändert). Schreiber: V3-3 und V3-4.
// Referenzbilder entfallen seit V3-1 (v2-Optik); die Tests sind bis zur
// Neuerzeugung als Kandidaten übersprungen (siehe `scenario_golden_support`).
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

void main() {
  group('Szenario-Goldens App (Referenzbilder entfallen mit V3-1)', () {
    for (final String id in <String>[
      'chats',
      'profile',
      'profile-look-sheet',
      'profile-display-sheet',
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
    // Look-Sheet im Profil bei 200 % Schrift („Ausgewählt“ nicht abgeschnitten).
    scenarioGolden(
      'profile-look-sheet_scale2',
      const PreviewConfig(scenarioId: 'profile-look-sheet', textScale: 2),
    );
    scenarioGolden(
      'ob0-look_320',
      const PreviewConfig(scenarioId: 'ob0-look'),
      size: Viewports.small,
    );

    // Jeder Screen einmal mit Hohem Kontrast.
    for (final String id in <String>[
      'chats',
      'profile',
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
