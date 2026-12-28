// Matrix der Physio-Szenarien `ph-*` (F2-7e, Brief E-V3-10, UI-L6-65 bis 67):
//   M-Layout   × Handy 390×844 und 320×568, Rechner 1024×768 und 1280×800
//              × Skalierung 1,0/2,0: Überlauf, Tippziele ≥ 48 dp mit Abstand,
//              Erreichbarkeit, kein horizontales Scrollen der Seite, Schrift
//   M-Grenzen  × 839/840 und 1023/1024 dp (Umschalten Leiste/Seitenleiste und
//              Zeile/Tabelle) für die Kernseiten; die Seiten der Übersicht
//              (F2-8d) auch bei 1199/1200 dp (Innenabstand der Kacheln)
//   M-Schrift130 × 390×844 und 1280×800 bei 130 % (F2-8d, UI-L7-40): ab 130 %
//              steht die Übersicht einspaltig
//   M-Kacheln  Übersicht (Stressdaten) × 1280×800 und 1024×768: Unterkante der
//              Kacheln 2 bis 8 im Fenster, ohne Scrollen (UI-L7-2); die Zahl
//              steht im Bericht (`Kacheln-Unterkante`)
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
import 'package:curaone/ui/components/overview_tile.dart';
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
  'ph-ov-stress',
  'ph-ov-note-filled',
  'ph-ov-detail-wellbeing',
  'ph-hist-many',
  'ph-ni-filled',
  // L8 (F2-9d): Übungen, Baukasten, Bilder, Zuweisung, Vorschau.
  'ph-ex-list',
  'ph-ex-catalog',
  'ph-ex-new',
  'ph-ex-new-errors',
  'ph-ex-img-stored',
  'ph-ex-img-panel',
  'ph-ex-assign-two',
  'ph-ex-assign-issues',
  'ph-ex-edit',
];

/// Übersicht, Notiz, Historie und „Neue Verletzung“ (F2-8d): zusätzliche
/// Grenzfälle bei 1199/1200 dp.
const List<String> _boundaryWide = <String>[
  'ph-ov-stress',
  'ph-ov-note-filled',
  'ph-hist-many',
  'ph-ni-filled',
];

/// Seiten der Übersicht für die Prüfung bei 130 % Schrift.
const List<String> _scale13 = <String>[
  'ph-patient',
  'ph-ov-stress',
  'ph-ov-empty',
  'ph-ov-detail-questions',
  'ph-ov-note-filled',
  'ph-hist-many',
  'ph-ni-filled',
  'ph-ex-list',
  'ph-ex-new',
  'ph-ex-img-stored',
  'ph-ex-assign-two',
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
}) async {
  final List<Finding> raw = <Finding>[
    if (st.error != null) Finding('Skript', st.error!),
    ...takeLayoutExceptions(tester),
    ...await checkTapTargetSize(tester),
    ...await checkTapTargetGaps(tester),
    ...await checkScrollEndClearance(tester),
    ...checkNoCollectorNode(tester, scale: scale),
    ...checkProbeNotEmpty(tester, probe(tester)),
    ...checkTextStyles(probe(tester)),
    ...await checkReachability(tester),
    ...checkNoBackdrop(tester),
    ...checkNoPageHorizontalScroll(tester),
    ...checkTextContrast(probe(tester)),
    ...takeLayoutExceptions(tester),
  ];
  // Das Durchscrollen der Prüfungen fordert Titelbilder an; deren (null Sekunden
  // lange) Abrufe des Fakes müssen laufen, bevor der Test endet.
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
  return raw
      .map((Finding f) => triagePhysio(f, TriageCase(s.id, size, scale)))
      .toList();
}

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
      for (final Size size in <Size>[
        const Size(839, 900),
        const Size(840, 900),
        const Size(1023, 768),
        const Size(1024, 768),
        if (_boundaryWide.contains(id)) ...const <Size>[
          Size(1199, 800),
          Size(1200, 800),
        ],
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

  group('M-Schrift130', () {
    for (final String id in _scale13) {
      final PhysioScenario s = physioScenario(id);
      for (final Size size in <Size>[
        PhysioViewports.phone,
        PhysioViewports.desktop,
      ]) {
        final String name = _name(s, size, '×1.3');
        testWidgets(name, (WidgetTester tester) async {
          final SemanticsHandle semantics = tester.ensureSemantics();
          final PhysioPreviewStatus st = await pumpPhysioScenario(
            tester,
            s,
            size: size,
            scale: 1.3,
          );
          final List<Finding> f = await _layoutFindings(
            tester,
            s,
            st,
            size: size,
            scale: 1.3,
          );
          await tester.pumpWidget(const SizedBox.shrink());
          semantics.dispose();
          expectNoFindings(f, report: _report, caseName: name);
        });
      }
    }
  });

  group('M-Kacheln', () {
    // UI-L7-2: Unterkante der Kacheln 2 bis 8 ohne Scrollen im Fenster, mit
    // Stressdaten (vier Warngründe, drei Übungen plus „weitere“, zwei lange
    // Fragen, dreizeilige Notiz).
    for (final Size size in <Size>[
      PhysioViewports.desktop,
      PhysioViewports.desktopSmall,
    ]) {
      final PhysioScenario s = physioScenario('ph-ov-stress');
      final String name = _name(s, size, 'Kacheln ohne Scrollen');
      testWidgets(name, (WidgetTester tester) async {
        final PhysioPreviewStatus st = await pumpPhysioScenario(
          tester,
          s,
          size: size,
        );
        final List<Finding> f = <Finding>[
          if (st.error != null) Finding('Skript', st.error!),
          ...takeLayoutExceptions(tester),
        ];
        double bottom = 0;
        int tiles = 0;
        for (final Element e in find.byType(OverviewTile).evaluate()) {
          final RenderBox b = e.renderObject! as RenderBox;
          final double y = b.localToGlobal(Offset(0, b.size.height)).dy;
          if (y > bottom) bottom = y;
          tiles++;
        }
        _report.advisories.add(
          '$name: Kacheln-Unterkante ${bottom.toStringAsFixed(1)} dp '
          'von ${size.height.toInt()} dp ($tiles Kacheln)',
        );
        if (tiles != 7) {
          f.add(Finding('Kacheln', '$tiles statt 7 Kacheln'));
        }
        if (bottom > size.height) {
          f.add(
            Finding(
              'Kacheln ohne Scrollen',
              'Unterkante ${bottom.toStringAsFixed(1)} dp liegt unter dem '
                  'Fenster (${size.height.toInt()} dp)',
            ),
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
        expectNoFindings(f, report: _report, caseName: name);
      });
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
