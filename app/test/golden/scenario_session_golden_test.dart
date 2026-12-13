// Goldens „Geführte Session“ (F2-5b3, Kandidaten zur Sichtung durch den
// `ui-designer` und Freigabe durch den Nutzer): Heute mit „Training starten“
// und „Training fortsetzen“ (A und D), Packliste (mit Haken, Tausch, leer, Sheet
// „Welche Übung tauschen?“), Zählen (0, laufend, Ziel erreicht), Satzpause,
// Zeit (bereit, läuft, letzte 10 s), Übung ohne Zahl, „Übung geschafft“,
// Pausiert, „Training beenden?“, „Schmerz melden“ und die leichtere Variante.
// Hell für jedes Szenario; dunkel, Hoher Kontrast, 320 dp und 200 % Schrift für
// die tragenden Zustände (Querschnitt-Tabelle des Briefs E-V3-8, 1.2).
//
// Ausschnitt: Startausschnitt Scroll 0. Bei 200 % Schrift scrollen Zähler- und
// Satzpausen-Bild zusätzlich ans Ende (`_scale2-bottom`): dort stehen die
// unteren Knöpfe untereinander.
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

/// Unterster Knopf der Übungsansicht.
Finder _painButton() => find.ancestor(
  of: find.text(S.reportPain),
  matching: find.byType(SecondaryButton),
);

void main() {
  group('Szenario-Goldens Session (F2-5b3, Kandidaten)', () {
    const List<String> all = <String>[
      'se-today-start',
      'se-today-start-d',
      'se-today-resume',
      'se-today-resume-d',
      'se-pack',
      'se-pack-checked',
      'se-pack-swapped',
      'se-pack-empty',
      'se-swap-sheet',
      'se-count-0',
      'se-count-run',
      'se-count-goal',
      'se-rest',
      'se-time-ready',
      'se-time-run',
      'se-time-ten',
      'se-sets-only',
      'se-done',
      'se-paused',
      'se-paused-time',
      'se-end-none',
      'se-end-done',
      'se-pain-variant',
      'se-pain-none',
      'se-variant',
    ];
    for (final String id in all) {
      scenarioGolden(id, PreviewConfig(scenarioId: id));
    }

    const List<String> dark = <String>[
      'se-today-resume',
      'se-today-resume-d',
      'se-pack',
      'se-count-goal',
      'se-rest',
      'se-time-ten',
      'se-sets-only',
      'se-done',
      'se-paused',
      'se-end-done',
      'se-pain-variant',
    ];
    for (final String id in dark) {
      scenarioGolden(
        '${id}_dark',
        PreviewConfig(scenarioId: id, theme: ThemeChoice.dark),
      );
    }

    // Hoher Kontrast (hell).
    for (final String id in <String>[
      'se-today-resume',
      'se-pack',
      'se-count-goal',
      'se-time-ten',
      'se-paused',
      'se-done',
      'se-end-done',
      'se-pain-variant',
    ]) {
      scenarioGolden(
        '${id}_hc',
        PreviewConfig(scenarioId: id, highContrast: true),
      );
    }

    // 320 dp.
    for (final String id in <String>[
      'se-today-resume',
      'se-today-resume-d',
      'se-pack',
      'se-swap-sheet',
      'se-count-goal',
      'se-rest',
      'se-time-ten',
      'se-paused',
      'se-done',
      'se-end-done',
      'se-pain-variant',
    ]) {
      scenarioGolden(
        '${id}_320',
        PreviewConfig(scenarioId: id),
        size: Viewports.small,
      );
    }

    // Schrift 200 %.
    for (final String id in <String>[
      'se-today-resume',
      'se-pack',
      'se-swap-sheet',
      'se-count-0',
      'se-count-goal',
      'se-rest',
      'se-time-ten',
      'se-paused',
      'se-end-done',
      'se-pain-variant',
    ]) {
      scenarioGolden(
        '${id}_scale2',
        PreviewConfig(scenarioId: id, textScale: 2),
      );
    }

    // Schrift 200 %, unteres Ende: die drei Knöpfe der unteren Reihe stehen
    // untereinander.
    for (final String id in <String>['se-count-goal', 'se-rest']) {
      scenarioGolden(
        '${id}_scale2-bottom',
        PreviewConfig(scenarioId: id, textScale: 2),
        reveal: _painButton,
        revealAlignment: 1,
      );
    }
    // 320 dp: Zeit bereit; Zählübung bei 200 % (Scroll 0).
    scenarioGolden(
      'se-time-ready_320',
      const PreviewConfig(scenarioId: 'se-time-ready'),
      size: Viewports.small,
    );
    scenarioGolden(
      'se-count-goal_320_scale2',
      const PreviewConfig(scenarioId: 'se-count-goal', textScale: 2),
      size: Viewports.small,
      scrollToTop: true,
    );
    scenarioGolden(
      'se-count-goal_320-top',
      const PreviewConfig(scenarioId: 'se-count-goal'),
      size: Viewports.small,
      scrollToTop: true,
    );
    // 320 dp: ebenfalls gestapelt, auch das „−1“ steht unter der Zahl.
    scenarioGolden(
      'se-count-goal_320-bottom',
      const PreviewConfig(scenarioId: 'se-count-goal'),
      size: Viewports.small,
      reveal: _painButton,
      revealAlignment: 1,
    );
  });
}
