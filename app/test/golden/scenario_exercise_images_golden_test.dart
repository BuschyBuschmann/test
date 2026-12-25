// Goldens „Übungsbilder beim Patienten“ (L8, F2-9d; Kandidaten zur Sichtung
// durch den `ui-designer`; Brief E-V3-12, 7; UI-L8-33 bis UI-L8-41): Liste mit
// Bildkachel (alle Zeilen einheitlich, gemischt), Übungsdetail aus dem Plan
// (Bilder, Beschreibung, Kurzanleitung, Material, Ort, Belastungshinweis),
// Session mit Titelbild, jeweils beim Laden, bei Fehler und offline. Hell für
// jedes Szenario; dunkel, Hoher Kontrast, 320 dp und 200 % Schrift für die
// tragenden Zustände. Die Bilder sind erzeugte Farbflächen
// (`lib/dev/preview_images.dart`), die Bytes bleiben bei jedem Lauf gleich.
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';

import '../support/precache_images.dart';
import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

/// Szenarien ohne Dauer-Animation.
const List<String> _plain = <String>[
  'ex-img-row',
  'ex-img-row-mixed',
  'ex-img-row-loading',
  'ex-img-row-failed',
  'ex-img-row-offline',
  'ex-img-detail',
  'ex-img-detail-four',
  'ex-img-detail-none',
  'ex-img-detail-failed',
  'ex-img-detail-offline',
  'ex-img-session',
  'ex-img-session-none',
  'ex-img-session-loading',
  'ex-img-session-failed',
];

/// Tragende Zustände: bekommen alle Varianten.
const List<String> _core = <String>[
  'ex-img-row',
  'ex-img-detail',
  'ex-img-session',
];

void main() {
  group('Szenario-Goldens Übungsbilder beim Patienten (L8, Kandidaten)', () {
    for (final String id in _plain) {
      scenarioGolden(id, PreviewConfig(scenarioId: id));
    }
    // Das Detail lädt: nach 300 ms dreht der Ring (Dauer-Animation, kein
    // Settle); das Skript braucht einige Frames, darum viele kleine.
    testWidgets('scenario_ex-img-detail-loading', (WidgetTester tester) async {
      setViewport(tester, Viewports.phone);
      await tester.pumpWidget(
        const PreviewApp(
          config: PreviewConfig(scenarioId: 'ex-img-detail-loading'),
        ),
      );
      await tester.pump();
      for (int i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(milliseconds: 600));
      await precacheImages(tester, loops: true);
      await expectLater(
        find.byType(PreviewApp),
        matchesGoldenFile('goldens/scenario_ex-img-detail-loading.png'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final String id in _core) {
      scenarioGolden(
        '${id}_dark',
        PreviewConfig(scenarioId: id, theme: ThemeChoice.dark),
      );
      scenarioGolden(
        '${id}_hc',
        PreviewConfig(scenarioId: id, highContrast: true),
      );
      scenarioGolden(
        '${id}_320',
        PreviewConfig(scenarioId: id),
        size: Viewports.small,
      );
      scenarioGolden(
        '${id}_scale2',
        PreviewConfig(scenarioId: id, textScale: 2),
      );
    }

    // Das Ende des Details: Material, Ort, Belastungshinweis.
    scenarioGolden(
      'ex-img-detail_end',
      const PreviewConfig(scenarioId: 'ex-img-detail'),
      scroll: GoldenScroll.sheetBottom,
    );
    scenarioGolden(
      'ex-img-detail-four_end',
      const PreviewConfig(scenarioId: 'ex-img-detail-four'),
      scroll: GoldenScroll.sheetBottom,
    );
    scenarioGolden(
      'ex-img-detail_end_dark',
      PreviewConfig(scenarioId: 'ex-img-detail', theme: ThemeChoice.dark),
      scroll: GoldenScroll.sheetBottom,
    );
    scenarioGolden(
      'ex-img-detail_end_scale2',
      const PreviewConfig(scenarioId: 'ex-img-detail', textScale: 2),
      scroll: GoldenScroll.sheetBottom,
    );
  });
}
