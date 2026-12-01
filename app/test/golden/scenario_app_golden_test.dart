// Goldens der Szenarien: Shell, Profil, Chats, Onboarding, Deine Daten (V3-2: aus
// `scenario_golden_test.dart` aufgeteilt, Bildnamen und Kennungen unverändert).
// Schreiber: V3-3 und V3-4. Referenzbilder entfallen seit V3-1 (v2-Optik).
// **Profil und Darstellung** (V3-3) sowie **Chats, Onboarding, Deine Daten,
// Dialoge und Start** (V3-4) sind als Kandidaten neu erzeugt (Sichtung durch
// den `ui-designer`, Freigabe nach V3-K).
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

  // V3-4: Chats, Onboarding (Demo-Modus), Deine Daten, Dialoge und Start
  // (Brief 7.10, 7.1, 7.12, 8) als Kandidaten.
  group(
    'Szenario-Goldens Chats, Onboarding, Daten, Dialoge (V3-4, Kandidaten)',
    () {
      for (final String id in <String>[
        // Chats, Manny-Chat und Beispielchat.
        'chats',
        'chat-manny',
        'example-chat-physio',
        // Onboarding, je Schritt hell.
        'ob0-look',
        'ob1-name',
        'ob2',
        'ob3-acl',
        'ob4-date',
        'ob2-privacy',
        // Deine Daten und Dialoge.
        'data-sheet',
        'data-delete-dialog',
        'data-discard-dialog',
        // Fehler beim Start.
        'start-error',
      ]) {
        scenarioGolden(id, PreviewConfig(scenarioId: id));
      }

      // Chats dunkel und mit Hohem Kontrast.
      scenarioGolden(
        'chats_dark',
        const PreviewConfig(scenarioId: 'chats', theme: ThemeChoice.dark),
      );
      scenarioGolden(
        'chats_hc',
        const PreviewConfig(scenarioId: 'chats', highContrast: true),
      );

      // Look-Schritt: dunkel, Hoher Kontrast, 200 % Schrift und 320 dp.
      scenarioGolden(
        'ob0-look_dark',
        const PreviewConfig(scenarioId: 'ob0-look', theme: ThemeChoice.dark),
      );
      scenarioGolden(
        'ob0-look_hc',
        const PreviewConfig(scenarioId: 'ob0-look', highContrast: true),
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
    },
  );
}
