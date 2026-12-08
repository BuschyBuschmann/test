// Goldens „Heute aus dem Plan“ (F2-4b2 B2-7, Kandidaten zur Sichtung durch den
// `ui-designer` und Freigabe durch den Nutzer): Heute A und D im Backend-Modus
// mit Haken, Fertig-Knöpfen, Zusammenfassung, Feier, den Karten „Nicht
// aktuell“ und „Eintrag nicht gesendet“, Leerzuständen, Übungsdetail,
// ausgelassener Phase und Return to Sport. Hell für jedes Szenario; dunkel,
// Hoher Kontrast, 320 dp und 200 % Schrift für die tragenden Zustände.
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:curaone/ui/components/stale_notice.dart';
import 'package:curaone/ui/components/sync_notice.dart';
import 'package:curaone/ui/today/components/exercise_card.dart';
import 'package:curaone/ui/today/primary_action_row.dart';
import 'package:flutter/widgets.dart' show Size, SizedBox;
import 'package:flutter_test/flutter_test.dart';

import '../support/precache_images.dart';
import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

/// Karte „Eintrag nicht gesendet“.
Finder _syncCard() => find.byType(SyncNotice);

/// Karte „Nicht aktuell“.
Finder _staleCard() => find.byType(StaleNotice);

/// Übungskarte (Heute D).
Finder _exerciseCard() => find.byType(ExerciseCard);

/// Primärknopf (bei 200 % Schrift in der Liste, nicht in der Leiste).
Finder _primaryButton() => find.byType(PrimaryActionRow);

/// Ausschnitt je Szenario (Startausschnitt: Scroll 0; liegt der Prüfgegenstand
/// unterhalb der Falz oder hat der Tipp auf das Kästchen weggescrollt, wird auf
/// den Gegenstand gescrollt). Lage 0: oben, 0,5: Mitte der Sichtfläche. Ohne
/// Eintrag bleibt der Ausschnitt, den das Skript hinterlässt.
const Map<String, double> _at = <String, double>{
  'sh-sync-notice': 0.5,
  'sh-d-partial': 0,
  'sh-cards': 0.5,
  'sh-notices': 0.04,
};

Finder Function()? _target(String id, {required bool scale2}) {
  switch (id) {
    case 'sh-sync-notice':
    case 'sh-cards':
      return _syncCard;
    case 'sh-notices':
      return _staleCard;
    case 'sh-d-partial':
      return _exerciseCard;
    case 'sh-finish-bar':
      return scale2 ? _primaryButton : null;
  }
  return null;
}

/// Ein Golden dieses Bereichs mit dem Ausschnitt aus [_target].
void _golden(
  String name,
  String id,
  PreviewConfig config, {
  Size size = Viewports.phone,
  bool scale2 = false,
}) {
  final Finder Function()? target = _target(id, scale2: scale2);
  scenarioGolden(
    name,
    config,
    size: size,
    reveal: target,
    revealAlignment: target == null ? null : (_at[id] ?? 0.5),
  );
}

void main() {
  group('Szenario-Goldens Heute aus dem Plan (F2-4b2 B2-7, Kandidaten)', () {
    const List<String> all = <String>[
      'sh-board',
      'sh-finish-secondary',
      'sh-finish-bar',
      'sh-done',
      'sh-summary',
      'sh-summary-early',
      'sh-d-board',
      'sh-d-partial',
      'sh-d-finish',
      'sh-stale',
      'sh-sync-notice',
      'sh-notices',
      'sh-cards',
      'sh-plan-pending',
      'sh-empty-today',
      'sh-all-removed',
      'sh-detail',
      'sh-detail-no-swap',
      'sh-detail-checked',
      'sh-skipped-plan',
      'sh-rts',
    ];
    for (final String id in all) {
      _golden(id, id, PreviewConfig(scenarioId: id));
    }

    // „Nochmal senden“ läuft: der Ring ist eine Dauerschleife (kein Settle).
    // Das Skript braucht je Schritt einige Frames (Haken, Ende, „Nochmal
    // senden“), darum viele kleine Frames wie in der Matrix.
    testWidgets('scenario_sh-sync-busy', (WidgetTester tester) async {
      setViewport(tester, Viewports.phone);
      await tester.pumpWidget(
        const PreviewApp(config: PreviewConfig(scenarioId: 'sh-sync-busy')),
      );
      await tester.pump();
      for (int i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      // Feste Phase des Rings: nach 600 ms mehr steht ein deutlicher Bogen
      // (ohne sie ist er nur ein Punkt, der wie ein Komma aussieht).
      await tester.pump(const Duration(milliseconds: 600));
      await precacheImages(tester, loops: true);
      await expectLater(
        find.byType(PreviewApp),
        matchesGoldenFile('goldens/scenario_sh-sync-busy.png'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    // Dunkel.
    for (final String id in <String>[
      'sh-finish-secondary',
      'sh-finish-bar',
      'sh-done',
      'sh-summary',
      'sh-cards',
      'sh-plan-pending',
      'sh-detail',
    ]) {
      _golden(
        '${id}_dark',
        id,
        PreviewConfig(scenarioId: id, theme: ThemeChoice.dark),
      );
    }

    // Hoher Kontrast (hell).
    for (final String id in <String>[
      'sh-finish-secondary',
      'sh-sync-notice',
      'sh-detail',
    ]) {
      _golden(
        '${id}_hc',
        id,
        PreviewConfig(scenarioId: id, highContrast: true),
      );
    }

    // 320 dp.
    for (final String id in <String>[
      'sh-finish-secondary',
      'sh-finish-bar',
      'sh-summary',
      'sh-cards',
      'sh-sync-notice',
      'sh-detail',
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
      'sh-finish-secondary',
      'sh-finish-bar',
      'sh-summary',
      'sh-sync-notice',
      'sh-detail',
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
