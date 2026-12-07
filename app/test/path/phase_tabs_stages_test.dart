// Stufen der Reiterbreite in `PhaseTabs` (F2-4b1-K, F2-4b1-K2): normal →
// `meta` → `meta` mit engem Innenabstand („tight“) → Umbruch. Je Stufe:
// Treffer mindestens 48 × 48 dp, Text nicht abgeschnitten oder umgebrochen,
// Semantik-Labels unverändert.
import 'package:curaone/dev/scenario_core.dart' show ScenarioEnv;
import 'package:curaone/dev/scenarios_iceberg.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/path_view_model.dart';
import 'package:curaone/theme/cura_component_metrics.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/ui/path/iceberg/phase_tabs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

final LocalDay _today = LocalDay.from(ScenarioEnv.defaultNow);

/// 4 Phasen plus „Ziel“; [current] ist 1-basiert und wird gewählt.
PathViewModel _model(int current) => IcebergPhaseDemo(
  weeks: const <int>[4, 4, 4, 4],
  current: current,
).model(_today);

Future<void> _pump(
  WidgetTester tester,
  PathViewModel m, {
  required double width,
  required double scale,
  required int selected,
}) async {
  setViewport(tester, Size(width, 800));
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: CuraTheme.build(brightness: Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 800),
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: PhaseTabs(
              tabs: m.tabs,
              selected: selected,
              onSelect: (int _) {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _texts() =>
    find.descendant(of: find.byType(PhaseTabs), matching: find.byType(Text));

/// 0 normal (14), 1 `meta` (13), 2 `meta` + tight, 3 Umbruch (zwei Zeilen).
int _stage(WidgetTester tester) {
  final Set<double> rows = <double>{
    for (final Element e in _texts().evaluate())
      tester.getTopLeft(find.byWidget(e.widget)).dy,
  };
  if (rows.length > 1) return 3;
  final bool tight = find
      .descendant(
        of: find.byType(PhaseTabs),
        matching: find.byWidgetPredicate(
          (Widget w) =>
              w is Padding &&
              w.padding ==
                  const EdgeInsets.symmetric(
                    horizontal: CuraDim.tabPaddingHTight,
                  ),
        ),
      )
      .evaluate()
      .isNotEmpty;
  if (tight) return 2;
  final double size = tester.widget<Text>(_texts().first).style!.fontSize!;
  return size < 14 ? 1 : 0;
}

void _expectSound(WidgetTester tester, PathViewModel m, double scale) {
  final int n = m.tabs.length;
  for (int i = 0; i < n; i++) {
    final Finder tab = find.bySemanticsLabel(
      phaseTabSemantics(m.tabs[i], i, n),
    );
    expect(tab, findsOneWidget, reason: 'Label Reiter ${i + 1}');
    final Size hit = tester.getSize(tab);
    expect(hit.width, greaterThanOrEqualTo(48), reason: 'Breite Reiter $i');
    expect(hit.height, greaterThanOrEqualTo(48), reason: 'Höhe Reiter $i');
    // Titel einzeilig und vollständig: Höhe = eine Zeile.
    final Finder title = find.descendant(
      of: tab,
      matching: find.text(phaseTabTitle(m.tabs[i])),
    );
    expect(title, findsOneWidget);
    final Text t = tester.widget<Text>(title);
    final TextPainter tp = TextPainter(
      text: TextSpan(text: t.data, style: t.style),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.linear(scale),
    )..layout();
    expect(
      tester.getSize(title).height,
      moreOrLessEquals(tp.height, epsilon: 0.5),
      reason: 'Titel Reiter $i einzeilig',
    );
    expect(tester.getSize(title).width, greaterThanOrEqualTo(tp.width - 0.5));
    tp.dispose();
  }
}

void main() {
  group('PhaseTabs: Stufen der Reiterbreite', () {
    testWidgets('Reihenfolge normal → meta → meta+tight → Umbruch', (
      WidgetTester tester,
    ) async {
      final PathViewModel m = _model(3);
      final Set<int> seen = <int>{};
      int last = -1;
      for (double w = 700; w >= 280; w -= 2) {
        await _pump(tester, m, width: w, scale: 1, selected: 2);
        expect(tester.takeException(), isNull, reason: 'Breite $w');
        final int s = _stage(tester);
        expect(s, greaterThanOrEqualTo(last), reason: 'Stufe bei $w dp');
        seen.add(s);
        last = s;
        _expectSound(tester, m, 1);
      }
      expect(seen, <int>{0, 1, 2, 3});
    }, semanticsEnabled: true);

    testWidgets('5 Reiter bei 390 dp, Skala 1,0: einzeilig mit tight', (
      WidgetTester tester,
    ) async {
      for (final int cur in <int>[1, 2, 3]) {
        final PathViewModel m = _model(cur);
        expect(m.tabs.length, 5);
        await _pump(tester, m, width: 390, scale: 1, selected: cur - 1);
        expect(_stage(tester), 2, reason: 'Phase $cur gewählt');
        _expectSound(tester, m, 1);
        // Eine Zeile: alle Reiter auf gleicher Höhe, alle innerhalb 390 dp.
        final Set<double> tops = <double>{
          for (int i = 0; i < 5; i++)
            tester
                .getTopLeft(
                  find.bySemanticsLabel(phaseTabSemantics(m.tabs[i], i, 5)),
                )
                .dy,
        };
        expect(tops.length, 1);
        expect(
          tester.getRect(find.byType(PhaseTabs)).right,
          lessThanOrEqualTo(390),
        );
      }
    }, semanticsEnabled: true);

    testWidgets('390 dp, Skala 1,3 und 320 dp: weiter Umbruch, Treffer ≥ 48', (
      WidgetTester tester,
    ) async {
      final PathViewModel m = _model(3);
      for (final (double w, double s) in <(double, double)>[
        (390, 1.3),
        (320, 1.0),
      ]) {
        await _pump(tester, m, width: w, scale: s, selected: 2);
        expect(_stage(tester), 3, reason: '$w dp, Skala $s');
        _expectSound(tester, m, s);
      }
    }, semanticsEnabled: true);
  });
}
