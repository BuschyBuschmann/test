// Goldens „Akte“ (F2-4b3 B3-5, Kandidaten zur Sichtung durch den `ui-designer`
// und Freigabe durch den Nutzer): die Vollbild-Akte im Backend-Modus (gefüllt,
// leer, ohne Plan, ohne Verletzung, veraltet, Laden, Fehler, Tor zu), eigene
// Termine in der Warteschlange mit Chip, das Termin-Sheet (neu, Hinweise,
// ändern), Verwerfen- und Löschdialog und die Snackbar „Termin gespeichert“.
// Hell für jedes Szenario; dunkel, Hoher Kontrast, 320 dp und 200 % Schrift für
// die tragenden Zustände.
//
// Ausschnitt: Startausschnitt Scroll 0; liegt der Prüfgegenstand unterhalb der
// Falz, wird er auf die Mitte der Sichtfläche gescrollt (0,5).
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/cura_snackbar.dart';
import 'package:curaone/ui/components/status_chip.dart';
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter/widgets.dart' show Size, SizedBox;
import 'package:flutter_test/flutter_test.dart';

import '../support/precache_images.dart';
import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

/// Eigener Termin in der Warteschlange (Chip).
Finder _chip() => find.byType(StatusChip);

/// Termin des Physios (Schloss „Von deinem Physio, nur lesen“).
Finder _physioRow() => find.byKey(const ValueKey<String>('appointment:p-up'));

/// Eigener, aktueller Termin „Zahnarzt“ (Bearbeiten-Stift).
Finder _ownRow() => find.byKey(const ValueKey<String>('appointment:o-up'));

/// „Termin hinzufügen“ (Termine-Karte).
Finder _addButton() => find.widgetWithText(SecondaryButton, S.appointmentAdd);

/// „Termin löschen“ im Sheet (unter den Feldern).
Finder _deleteButton() =>
    find.widgetWithText(SecondaryButton, S.appointmentDelete);

/// Ausschnitt je Szenario; ohne Eintrag bleibt der Ausschnitt, den das Skript
/// hinterlässt (Scroll 0 bzw. Ende).
Finder Function()? _target(String id, {required bool scale2}) {
  switch (id) {
    case 'ak-appt-sending':
    case 'ak-appt-waiting':
      return _chip;
    case 'ak-record-gate-closed':
      return _addButton;
    case 'ak-appt-sheet-edit':
      return scale2 ? _deleteButton : null;
  }
  return null;
}

void _golden(
  String name,
  String id,
  PreviewConfig config, {
  Size size = Viewports.phone,
  bool scale2 = false,
  Finder Function()? reveal,
}) {
  final Finder Function()? target = reveal ?? _target(id, scale2: scale2);
  scenarioGolden(
    name,
    config,
    size: size,
    reveal: target,
    revealAlignment: target == null ? null : 0.5,
  );
}

void main() {
  group('Szenario-Goldens Akte (F2-4b3 B3-5, Kandidaten)', () {
    const List<String> all = <String>[
      'ak-profile-row',
      'ak-record',
      'ak-record-end',
      'ak-record-empty',
      'ak-record-empty-end',
      'ak-record-no-plan',
      'ak-record-no-injury',
      'ak-record-stale',
      'ak-record-error',
      'ak-record-gate-closed',
      'ak-appt-sending',
      'ak-appt-waiting',
      'ak-appt-sheet-new',
      'ak-appt-sheet-invalid',
      'ak-appt-sheet-edit',
      'ak-appt-discard-dialog',
      'ak-appt-delete-dialog',
    ];
    for (final String id in all) {
      _golden(id, id, PreviewConfig(scenarioId: id));
    }

    // Termine des Physios (Schloss) mit Gruppen „Kommende“ und „Vergangene“.
    _golden(
      'ak-record_physio-row',
      'ak-record',
      const PreviewConfig(scenarioId: 'ak-record'),
      reveal: _physioRow,
    );

    // Tor zu: der Stift der eigenen Termine ist deaktiviert (leise gezeichnet).
    _golden(
      'ak-record-gate-closed_edit',
      'ak-record-gate-closed',
      const PreviewConfig(scenarioId: 'ak-record-gate-closed'),
      reveal: _ownRow,
    );

    // Laden: statische Platzhalter, danach der Fortschrittskreis (Dauerschleife
    // in fester Phase, kein Settle).
    for (final (String, ThemeChoice, Size) v in <(String, ThemeChoice, Size)>[
      ('ak-record-loading', ThemeChoice.light, Viewports.phone),
      ('ak-record-loading_dark', ThemeChoice.dark, Viewports.phone),
    ]) {
      testWidgets('scenario_${v.$1}', (WidgetTester tester) async {
        setViewport(tester, v.$3);
        await tester.pumpWidget(
          PreviewApp(
            config: PreviewConfig(scenarioId: 'ak-record-loading', theme: v.$2),
          ),
        );
        await tester.pump();
        for (int i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        // Feste Phase des Rings: nach 600 ms mehr steht ein deutlicher Bogen.
        await tester.pump(const Duration(milliseconds: 600));
        await precacheImages(tester, loops: true);
        await expectLater(
          find.byType(PreviewApp),
          matchesGoldenFile('goldens/scenario_${v.$1}.png'),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    // Snackbar „Termin gespeichert“: sie bleibt fünf Sekunden; das Bild
    // entsteht, sobald sie eingeblendet ist (kein Settle, sie verschwände).
    testWidgets('scenario_ak-appt-saved-snackbar', (WidgetTester tester) async {
      setViewport(tester, Viewports.phone);
      await tester.pumpWidget(
        const PreviewApp(
          config: PreviewConfig(scenarioId: 'ak-appt-saved-snackbar'),
        ),
      );
      await tester.pump();
      for (
        int i = 0;
        i < 200 && find.byType(CuraSnackbar).evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(CuraSnackbar), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      await precacheImages(tester, loops: true);
      await expectLater(
        find.byType(PreviewApp),
        matchesGoldenFile('goldens/scenario_ak-appt-saved-snackbar.png'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    // Varianten: die Übersicht oben (`ak-record`), das Ende der Seite mit
    // Terminen und Krankengeschichte (`ak-record-end`), die leeren Karten am
    // Ende (`ak-record-empty-end`), dazu je nach Zustand weitere.
    const List<String> dark = <String>[
      'ak-record',
      'ak-record-end',
      'ak-record-empty-end',
      'ak-appt-waiting',
      'ak-appt-sheet-new',
      'ak-appt-delete-dialog',
    ];
    for (final String id in dark) {
      _golden(
        '${id}_dark',
        id,
        PreviewConfig(scenarioId: id, theme: ThemeChoice.dark),
      );
    }

    // Hoher Kontrast (hell).
    for (final String id in dark) {
      _golden(
        '${id}_hc',
        id,
        PreviewConfig(scenarioId: id, highContrast: true),
      );
    }

    // 320 dp.
    for (final String id in <String>[
      'ak-record',
      'ak-record-end',
      'ak-record-empty-end',
      'ak-record-error',
      'ak-appt-waiting',
      'ak-appt-sheet-new',
      'ak-appt-sheet-invalid',
      'ak-appt-delete-dialog',
    ]) {
      _golden(
        '${id}_320',
        id,
        PreviewConfig(scenarioId: id),
        size: Viewports.small,
      );
    }

    // Schrift 200 %.
    for (final String id in <String>[
      'ak-record',
      'ak-record-end',
      'ak-record-empty-end',
      'ak-record-error',
      'ak-appt-waiting',
      'ak-appt-sheet-new',
      'ak-appt-sheet-invalid',
      'ak-appt-sheet-edit',
      'ak-appt-delete-dialog',
    ]) {
      _golden(
        '${id}_scale2',
        id,
        PreviewConfig(scenarioId: id, textScale: 2),
        scale2: true,
      );
    }
  });
}
