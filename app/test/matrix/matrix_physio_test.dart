// Matrix der Physio-Szenarien `ph-*` (F2-7e, Brief E-V3-10, UI-L6-65 bis 67):
//   M-Layout   × Handy 390×844 und 320×568, Rechner 1024×768 und 1280×800
//              × Skalierung 1,0/2,0: Überlauf, Tippziele ≥ 48 dp mit Abstand,
//              Erreichbarkeit, kein horizontales Scrollen der Seite, Schrift
//   M-Grenzen  × 839/840 und 1023/1024 dp (Umschalten Leiste/Seitenleiste und
//              Zeile/Tabelle) für die Kernseiten
//   M-Modus    × 390×844: Hoher Kontrast (Kartenrand 1,5 dp), Bewegung reduzieren
//   M-Kontrast × 390×844 und 1280×800 × {hell, dunkel} × {normal, Hoher Kontrast}:
//              Text 4,5:1, Symbole und Ränder 3:1, beschriftete Ziele
// Lauf: `flutter test --tags matrix test/matrix/matrix_physio_test.dart`.
// Bericht: build/matrix/matrix_physio.txt. Die Szenario-spezifischen Prüfungen
// der Patienten-App (Primärbutton, Nav-Marker, Heute-Zeile, Chat-Fuß) gibt es
// hier nicht; freigegebene Ausnahmen ordnet `physio_triage.dart` ein. Die übrigen Prüfungen sind dieselben Funktionen wie in
// `matrix_test.dart`.
@Tags(<String>['matrix'])
library;

import 'package:curaone/dev/physio_preview.dart';
import 'package:curaone/dev/scenarios_physio.dart';
import 'package:curaone/theme/cura_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/physio_scenario_pump.dart';
import 'matrix_checks.dart';
import 'matrix_harness.dart';
import 'physio_triage.dart';

final MatrixReport _report = MatrixReport();

String _name(PhysioScenario s, Size size, String rest) =>
    '${s.id} ${size.width.toInt()}x${size.height.toInt()} $rest';

/// Kernseiten für die Grenzfälle der Breite.
const List<String> _boundary = <String>[
  'ph-list',
  'ph-list-practice',
  'ph-patient',
  'ph-new-valid',
  'ph-plan',
  'ph-plan-item',
  'ph-record',
];

/// „Bewegung reduzieren“: keine laufende Animation (außer dem Ladering) und
/// `CuraMotion.reduced`. Wie `checkReducedMotion`, aber ohne `Scaffold` (der
/// Physio-Bereich hat keins).
List<Finding> _checkReducedMotion(WidgetTester tester, {required bool loops}) {
  final List<Finding> out = <Finding>[];
  final int progress =
      find.byType(CircularProgressIndicator).evaluate().length +
      find.byType(LinearProgressIndicator).evaluate().length;
  final int running = tester.binding.transientCallbackCount;
  // Der Ladering ist eine eigene Zeichnung; bei `loops` ist er erlaubt.
  if (!loops && running > progress) {
    out.add(
      Finding(
        'RM ohne laufende Animation',
        '$running laufende Animation(en), erlaubt $progress',
      ),
    );
  }
  final Element any = find.byType(Material).evaluate().first;
  if (!CuraMotion.of(any).reduced) {
    out.add(const Finding('RM erkannt', 'CuraMotion.reduced ist false'));
  }
  return out;
}

Future<List<Finding>> _layoutFindings(
  WidgetTester tester,
  PhysioScenario s,
  PhysioPreviewStatus st, {
  required Size size,
  required double scale,
}) async => <Finding>[
  if (st.error != null) Finding('Skript', st.error!),
  ...takeLayoutExceptions(tester),
  ...await checkTapTargetSize(tester),
  ...await checkTapTargetGaps(tester),
  ...checkNoCollectorNode(tester, scale: scale),
  ...checkProbeNotEmpty(tester, probe(tester)),
  ...checkTextStyles(probe(tester)),
  ...await checkReachability(tester),
  ...checkNoBackdrop(tester),
  ...checkNoPageHorizontalScroll(tester),
  ...checkTextContrast(probe(tester)),
  ...takeLayoutExceptions(tester),
].map((Finding f) => triagePhysio(f, TriageCase(s.id, size, scale))).toList();

void main() {
  tearDownAll(() => _report.write('matrix_physio'));

  group('M-Layout', () {
    for (final PhysioScenario s in kPhysioScenarios) {
      for (final Size size in <Size>[
        ...PhysioViewports.phones,
        ...PhysioViewports.desktops,
      ]) {
        if (!PhysioViewports.applies(s, size)) continue;
        for (final double scale in <double>[1, 2]) {
          final String name = _name(s, size, '×${scale.toStringAsFixed(1)}');
          testWidgets(name, (WidgetTester tester) async {
            final SemanticsHandle semantics = tester.ensureSemantics();
            final PhysioPreviewStatus st = await pumpPhysioScenario(
              tester,
              s,
              size: size,
              scale: scale,
            );
            final List<Finding> f = await _layoutFindings(
              tester,
              s,
              st,
              size: size,
              scale: scale,
            );
            await tester.pumpWidget(const SizedBox.shrink());
            semantics.dispose();
            expectNoFindings(f, report: _report, caseName: name);
          });
        }
      }
    }
  });

  group('M-Grenzen', () {
    for (final String id in _boundary) {
      final PhysioScenario s = physioScenario(id);
      for (final Size size in const <Size>[
        Size(839, 900),
        Size(840, 900),
        Size(1023, 768),
        Size(1024, 768),
      ]) {
        final String name = _name(s, size, '×1.0');
        testWidgets(name, (WidgetTester tester) async {
          final SemanticsHandle semantics = tester.ensureSemantics();
          final PhysioPreviewStatus st = await pumpPhysioScenario(
            tester,
            s,
            size: size,
          );
          final List<Finding> f = await _layoutFindings(
            tester,
            s,
            st,
            size: size,
            scale: 1,
          );
          await tester.pumpWidget(const SizedBox.shrink());
          semantics.dispose();
          expectNoFindings(f, report: _report, caseName: name);
        });
      }
    }
  });

  group('M-Modus', () {
    for (final PhysioScenario s in kPhysioScenarios) {
      final Size size = PhysioViewports.applies(s, PhysioViewports.phone)
          ? PhysioViewports.phone
          : PhysioViewports.desktop;
      final String hcName = _name(s, size, 'HC');
      testWidgets(hcName, (WidgetTester tester) async {
        final PhysioPreviewStatus st = await pumpPhysioScenario(
          tester,
          s,
          size: size,
          hc: true,
        );
        final List<Finding> f = <Finding>[
          if (st.error != null) Finding('Skript', st.error!),
          ...takeLayoutExceptions(tester),
          ...checkProbeNotEmpty(tester, probe(tester)),
          ...checkHighContrast(tester),
          ...checkTextContrast(probe(tester)),
        ];
        await tester.pumpWidget(const SizedBox.shrink());
        expectNoFindings(f, report: _report, caseName: hcName);
      });

      final String rmName = _name(s, size, 'RM');
      testWidgets(rmName, (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        final PhysioPreviewStatus st = await pumpPhysioScenario(
          tester,
          s,
          size: size,
          rm: true,
        );
        final List<Finding> f = <Finding>[
          if (st.error != null) Finding('Skript', st.error!),
          ...takeLayoutExceptions(tester),
        ];
        await pastReducedLimit(tester);
        f.addAll(_checkReducedMotion(tester, loops: s.loops));
        f.addAll(takeLayoutExceptions(tester));
        await tester.pumpWidget(const SizedBox.shrink());
        semantics.dispose();
        expectNoFindings(f, report: _report, caseName: rmName);
      });
    }
  });

  group('M-Kontrast', () {
    for (final PhysioScenario s in kPhysioScenarios) {
      for (final Size size in <Size>[
        PhysioViewports.phone,
        PhysioViewports.desktop,
      ]) {
        if (!PhysioViewports.applies(s, size)) continue;
        for (final (bool hc, bool dark) in <(bool, bool)>[
          (false, false),
          (true, false),
          (false, true),
          (true, true),
        ]) {
          final String name = _name(
            s,
            size,
            '${dark ? 'dunkel ' : ''}${hc ? 'HC' : 'normal'}',
          );
          testWidgets(name, (WidgetTester tester) async {
            final SemanticsHandle semantics = tester.ensureSemantics();
            final PhysioPreviewStatus st = await pumpPhysioScenario(
              tester,
              s,
              size: size,
              hc: hc,
              dark: dark,
            );
            final List<Finding> f = <Finding>[
              if (st.error != null) Finding('Skript', st.error!),
              ...takeLayoutExceptions(tester),
              ...checkTextContrast(probe(tester)),
              ...await checkLabeledTargets(tester),
            ];
            await tester.pumpWidget(const SizedBox.shrink());
            semantics.dispose();
            expectNoFindings(f, report: _report, caseName: name);
          });
        }
      }
    }
  });
}
