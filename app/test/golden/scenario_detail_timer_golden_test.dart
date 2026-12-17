// Goldens Timer und Zähler im Übungsdetail (F2-5d; Ergänzung 4, Abschnitt 10;
// Kandidaten zur Sichtung durch den `ui-designer` und Freigabe durch den
// Nutzer). Hell für jedes Szenario; dunkel, Hoher Kontrast, 320 dp und 200 %
// Schrift für die tragenden Zustände.
@Tags(<String>['golden'])
library;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/logic/display_settings.dart';
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';
import 'scenario_golden_support.dart';

void _golden(
  String name,
  String id,
  PreviewConfig config, {
  Size size = Viewports.phone,
}) => scenarioGolden(name, config, size: size, scroll: GoldenScroll.sheetTop);

void main() {
  group('Szenario-Goldens Timer und Zähler im Detail (F2-5d, Kandidaten)', () {
    const List<String> all = <String>[
      'sh-detail-timer',
      'sh-detail-timer-running',
      'sh-detail-timer-ten',
      'sh-detail-timer-paused',
      'sh-detail-timer-ended',
      'sh-detail-timer-count',
      'sh-detail-timer-count-goal',
      'sh-detail-timer-checked',
    ];
    for (final String id in all) {
      _golden(id, id, PreviewConfig(scenarioId: id));
    }

    const List<String> carrying = <String>[
      'sh-detail-timer',
      'sh-detail-timer-paused',
      'sh-detail-timer-count-goal',
    ];
    for (final String id in carrying) {
      _golden(
        '${id}_dark',
        id,
        PreviewConfig(scenarioId: id, theme: ThemeChoice.dark),
      );
      _golden(
        '${id}_hc',
        id,
        PreviewConfig(scenarioId: id, highContrast: true),
      );
      _golden(
        '${id}_320',
        id,
        PreviewConfig(scenarioId: id),
        size: Viewports.small,
      );
      scenarioGolden(
        '${id}_scale2',
        PreviewConfig(scenarioId: id, textScale: 2),
        size: Viewports.phone,
        scroll: GoldenScroll.sheetTop,
      );
    }
  });
}
