// Ausgelassene Phase im Eisberg (F2-4b1-2/-3; Erratum E-V3-7, UI-V3-85 bis
// UI-V3-94): Reiter, Karte, Ziel-Karte, Abbildung auf Looks, Hinweistexte,
// Semantik, Route, Label mit ↷ und Meilensteinliste. Keine
// „geschafft“-Aussage für eine nicht vollständig erledigte Phase (UI-V3-87).
import 'dart:math' as math;

import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/manny_occasions.dart' show MannyPose;
import 'package:curaone/logic/path_from_phases.dart';
import 'package:curaone/logic/path_model.dart';
import 'package:curaone/logic/path_view_model.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/theme/iceberg_painter.dart';
import 'package:curaone/theme/iceberg_route.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/path/iceberg/goal_tab.dart';
import 'package:curaone/ui/path/iceberg/iceberg_card.dart';
import 'package:curaone/ui/path/iceberg/iceberg_path_view.dart';
import 'package:curaone/ui/path/iceberg/iceberg_scene.dart';
import 'package:curaone/ui/path/iceberg/phase_tabs.dart';
import 'package:curaone/ui/path/path_host.dart';
import 'package:curaone/ui/path/schedule/dashed_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';
import '../support/pump_app.dart';
import '../support/skipped_label_sizes.dart';

const LocalDay _ref = LocalDay(2026, 9, 1);

List<Phase> _phases(List<int> weeks) => <Phase>[
  for (int i = 0; i < weeks.length; i++) phase('p${i + 1}', i, weeks: weeks[i]),
];

List<String> _idsOf(List<Phase> ph, String phaseId) => <String>[
  for (final PathUnit u in buildPathFromPhases(
    phases: ph,
    currentPhaseId: null,
    completedUnitIds: const <String>[],
    referenceDate: _ref,
    today: _ref,
  ).units)
    if (u.id.startsWith('$phaseId-')) u.id,
];

PathViewModel _model(
  List<Phase> ph, {
  required String current,
  List<String> done = const <String>[],
}) => PathViewModel.fromPhasePath(
  buildPathFromPhases(
    phases: ph,
    currentPhaseId: current,
    completedUnitIds: done,
    referenceDate: _ref,
    today: _ref,
  ),
);

/// Phase 1 ausgelassen, Phase 2 teilweise, Phase 3 aktuell, Phase 4 gesperrt.
PathViewModel _mixed() {
  final List<Phase> ph = _phases(<int>[2, 2, 2, 2]);
  return _model(ph, current: 'p3', done: <String>['p2-w1-d1']);
}

class _Calls {
  final List<String> hints = <String>[];
  int today = 0;
}

Future<_Calls> _pump(
  WidgetTester tester,
  PathViewModel model, {
  Size size = Viewports.phone,
  double scale = 1,
}) async {
  setViewport(tester, size);
  final _Calls calls = _Calls();
  final GlobalKey manny = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: CuraTheme.build(brightness: Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: IcebergPathView(
            model: model,
            header: PathHeaderData(
              title: S.weekTitle(5),
              phaseLine: S.phaseLine(3, S.injuryShortAcl),
              streakCount: 12,
              streakFrozen: false,
              freezes: 2,
            ),
            host: PathHost(
              onOpenToday: () => calls.today++,
              onMannyTap: () {},
              onHint: (String id, Rect _) => calls.hints.add(id),
              onUserScroll: () {},
              mannyPose: MannyPose.neutral,
              mannyKey: manny,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

Finder _tabFinder(PathViewModel m, int i) =>
    find.bySemanticsLabel(phaseTabSemantics(m.tabs[i], i, m.tabs.length));

int _selected(WidgetTester tester) =>
    tester.widget<PhaseTabs>(find.byType(PhaseTabs)).selected;

void main() {
  group('Abbildung auf Looks (nur Logik)', () {
    test('Reiter skipped: erledigte Wochen done, sonst skipped, nie open', () {
      final PathViewModel m = _mixed();
      final PhaseView p2 = m.phases[1];
      expect(p2.tabState, PathTabState.skipped);
      expect(nodeLookOf(p2.tabState, p2.weeks[0]), NodeLook.skipped);
      expect(nodeLookOf(p2.tabState, p2.weeks[1]), NodeLook.skipped);
      expect(flagLookOf(p2.tabState, p2), FlagLook.skipped);
    });

    test('Reiter skipped mit erledigter Woche: Knoten erledigt', () {
      final List<Phase> ph = _phases(<int>[2, 2]);
      final PathViewModel m = _model(
        ph,
        current: 'p2',
        done: <String>['p1-w1-d1', 'p1-w1-d2', 'p1-w1-d3', 'p1-w1-goal'],
      );
      final PhaseView p1 = m.phases[0];
      expect(nodeLookOf(p1.tabState, p1.weeks[0]), NodeLook.done);
      expect(nodeLookOf(p1.tabState, p1.weeks[1]), NodeLook.skipped);
    });

    test('Reiter locked: alles offen; Reiter done: alles erledigt', () {
      final List<Phase> ph = _phases(<int>[1, 1]);
      final PathViewModel m = _model(ph, current: 'p1', done: _idsOf(ph, 'p2'));
      final PhaseView p2 = m.phases[1];
      expect(p2.tabState, PathTabState.locked);
      expect(nodeLookOf(p2.tabState, p2.weeks[0]), NodeLook.open);
      expect(flagLookOf(p2.tabState, p2), FlagLook.open);
      expect(nodeLookOf(PathTabState.done, p2.weeks[0]), NodeLook.done);
      expect(flagLookOf(PathTabState.done, p2), FlagLook.done);
    });

    test('aktueller Reiter: Woche vor heute ausgelassen, heute aktuell', () {
      final PathViewModel m = _model(_phases(<int>[2]), current: 'p1');
      final WeekView w = m.phases[0].weeks[0];
      UnitView with0(UnitView u, UnitState s) =>
          UnitView(unit: u.unit, state: s, index: u.index);
      final WeekView skipped = WeekView(
        week: w.week,
        phase: w.phase,
        days: <UnitView>[
          for (final UnitView u in w.days) with0(u, UnitState.skipped),
        ],
        goal: with0(w.goal, UnitState.skipped),
      );
      expect(nodeLookOf(PathTabState.current, skipped), NodeLook.skipped);
      expect(nodeLookOf(PathTabState.current, w), NodeLook.current);
      expect(
        nodeLookOf(PathTabState.current, m.phases[0].weeks[1]),
        NodeLook.open,
      );
    });

    test('Semantik und Label nach Ergebnis der Phase', () {
      final PathViewModel m = _mixed();
      final PhaseView p1 = m.phases[0];
      final PhaseView p2 = m.phases[1];
      expect(
        nodeSemantics(NodeLook.skipped, p1.weeks[0]),
        'Woche 1, ausgelassen',
      );
      expect(flagSemantics(FlagLook.skipped, p1), S.phaseSkipped(1));
      expect(summitLabelText(FlagLook.skipped, p1), (S.phaseSkipped(1), null));
      expect(summitLabelText(FlagLook.skipped, p2), (S.phasePartial(2), null));
      expect(nodeSemantics(NodeLook.open, p1.weeks[0]), 'Woche 1, gesperrt');
    });

    test('Abschluss erledigt in teilweiser Phase: Label „teilweise“', () {
      final List<Phase> ph = _phases(<int>[2, 2]);
      final PathViewModel m = _model(
        ph,
        current: 'p2',
        done: <String>['p1-end', 'p1-w1-d1'],
      );
      final PhaseView p1 = m.phases[0];
      expect(p1.end.state, UnitState.done);
      expect(p1.outcome, PhaseOutcome.partial);
      final FlagLook look = flagLookOf(p1.tabState, p1);
      expect(look, FlagLook.done);
      expect(summitLabelText(look, p1).$1, S.phasePartial(1));
      expect(summitLabelText(look, p1).$1, isNot(S.phaseDone(1)));
    });
  });

  group('Hinweistexte', () {
    test('Tag, Woche, Phase ausgelassen/teilweise', () {
      final PathViewModel m = _mixed();
      final PhaseView p1 = m.phases[0];
      final PhaseView p2 = m.phases[1];
      expect(m.skippedHintFor(p1.weeks[0].days[0]), S.hintSkippedDay);
      expect(m.skippedHintFor(p1.weeks[0].goal), S.hintSkippedWeek);
      expect(m.skippedHintFor(p1.end), S.hintSkippedPhase);
      expect(m.skippedHintFor(p2.end), S.hintPartialPhase);
      // Erledigte oder offene Einheit: kein Hinweis dieser Art.
      expect(m.skippedHintFor(p2.weeks[0].days[0]), isNull);
      expect(m.skippedHintFor(m.phases[3].end), isNull);
    });
  });

  group('Karte unten (IcebergCardContent)', () {
    test(
      'Reiter skipped: Ergebnis, Zeile, „Zur aktuellen Phase“, kein Start',
      () {
        final PathViewModel m = _mixed();
        final IcebergCardContent a = IcebergCardContent.of(m, 0);
        expect(a.title, S.phaseSkipped(1));
        expect(a.line, S.skippedCardLine);
        expect(a.toCurrent, isTrue);
        expect(a.start, isFalse);
        final IcebergCardContent b = IcebergCardContent.of(m, 1);
        expect(b.title, S.phasePartial(2));
        expect(b.line, S.skippedCardLine);
        expect(b.start, isFalse);
        for (final IcebergCardContent c in <IcebergCardContent>[a, b]) {
          expect(c.title, isNot(contains('geschafft')));
          expect(c.title, isNot(contains('wochen')));
        }
      },
    );

    test('Ziel-Karte: „N von M“ statt „Alle N“ bei ausgelassener Phase', () {
      final List<Phase> ph = _phases(<int>[1, 1]);
      PathViewModel m = _model(ph, current: 'p2', done: _idsOf(ph, 'p2'));
      expect(m.goalState, GoalTabState.today);
      IcebergCardContent c = IcebergCardContent.of(m, 2);
      expect(c.line, S.phasesDoneOf(1, 2));
      expect(c.start, isTrue);

      m = _model(
        ph,
        current: 'p2',
        done: <String>[..._idsOf(ph, 'p2'), 'boss'],
      );
      c = IcebergCardContent.of(m, 2);
      expect(c.title, S.bossDone);
      expect(c.line, S.phasesDoneOf(1, 2));
    });

    test('Ziel-Karte: keine Zeile ohne geschaffte Phase', () {
      final List<Phase> ph = _phases(<int>[1, 1]);
      // Beide Phasen unvollständig, RTS heute (Physio hat vorgeschaltet): die
      // Karte nennt keine Zahl geschaffter Phasen.
      final PathViewModel m = _model(
        ph,
        current: 'p2',
        done: <String>['p2-w1-d1', 'p2-w1-d2', 'p2-w1-d3', 'p2-w1-goal'],
      );
      expect(m.phasesDoneCount, 0);
      for (int i = 0; i < 3; i++) {
        final String? line = IcebergCardContent.of(m, i).line;
        if (line != null) {
          expect(line, isNot(contains('Phasen geschafft')));
        }
      }
    });

    test('Ziel-Karte: „Alle N Phasen geschafft“ nur bei vollständiger '
        'Erledigung', () {
      final List<Phase> ph = _phases(<int>[1, 1]);
      final PathViewModel m = _model(
        ph,
        current: 'p2',
        done: <String>[..._idsOf(ph, 'p1'), ..._idsOf(ph, 'p2')],
      );
      expect(m.allPhasesDone, isTrue);
      expect(IcebergCardContent.of(m, 2).line, S.allPhasesDone(2));
    });

    test('Ziel-Karte: gesperrte, vollständig erledigte Phase zählt nicht '
        '(RTS erledigt, Physio schaltet zurück)', () {
      final List<Phase> ph = _phases(<int>[1, 1]);
      final PathViewModel m = _model(
        ph,
        current: 'p1',
        done: <String>[..._idsOf(ph, 'p2'), 'boss'],
      );
      expect(m.phases[1].isComplete, isTrue);
      expect(m.phases[1].tabState, PathTabState.locked);
      expect(m.goalState, GoalTabState.done);
      expect(m.phasesDoneCount, 0);
      expect(m.allPhasesDone, isFalse);
      final IcebergCardContent c = IcebergCardContent.of(m, 2);
      expect(c.title, S.bossDone);
      expect(c.line, isNull);
      expect(c.start, isFalse);
      // Die gesperrte Phase selbst nennt kein Ergebnis.
      final IcebergCardContent locked = IcebergCardContent.of(m, 1);
      expect(locked.title, S.phaseComesInWeek(2, m.phases[1].firstWeek));
      expect(locked.line, isNull);
    });

    test('Ziel-Karte: nur die nicht gesperrten Phasen werden gezählt', () {
      final List<Phase> ph = _phases(<int>[1, 1, 1]);
      // Phase 1 vollständig, Phase 2 aktiv (offen), Phase 3 gesperrt, aber
      // vollständig erledigt; RTS erledigt.
      final PathViewModel m = _model(
        ph,
        current: 'p2',
        done: <String>[..._idsOf(ph, 'p1'), ..._idsOf(ph, 'p3'), 'boss'],
      );
      expect(m.phases[0].tabState, PathTabState.done);
      expect(m.phases[2].tabState, PathTabState.locked);
      expect(m.phasesDoneCount, 1);
      expect(IcebergCardContent.of(m, 3).line, S.phasesDoneOf(1, 3));
    });

    test('aktueller Reiter ohne heutige Einheit nennt das Ergebnis', () {
      final List<Phase> ph = _phases(<int>[1, 1]);
      // RTS erledigt, Physio schaltet auf Phase 1 zurück: heute ist p1-w1-d1.
      // Ohne heutige Einheit: alles erledigt.
      final PathViewModel all = _model(
        ph,
        current: 'p2',
        done: <String>[..._idsOf(ph, 'p1'), ..._idsOf(ph, 'p2'), 'boss'],
      );
      expect(all.today, isNull);
      // Der Startreiter ist hier „Ziel“; Phase 2 ist ein Reiter `done`.
      expect(IcebergCardContent.of(all, 1).title, S.phaseDoneWeeks(2, 1));
    });
  });

  group('Reiter und Karte im Widget', () {
    testWidgets('Reiter skipped: Symbol, gestrichelter Rand, Semantik', (
      WidgetTester tester,
    ) async {
      final PathViewModel m = _mixed();
      await _pump(tester, m);
      expect(_selected(tester), 2);
      // Zwei ausgelassene Reiter (nicht gewählt): je ein gestrichelter Rand.
      expect(
        find.descendant(
          of: find.byType(PhaseTabs),
          matching: find.byType(DashedBorder),
        ),
        findsNWidgets(2),
      );
      final Finder skipIcons = find.descendant(
        of: find.byType(PhaseTabs),
        matching: find.byWidgetPredicate(
          (Widget w) => w is CuraIcon && w.data == CuraIcons.skip,
        ),
      );
      expect(skipIcons, findsNWidgets(2));
      expect(_tabFinder(m, 0), findsOneWidget);
      expect(
        phaseTabSemantics(m.tabs[0], 0, 5),
        'Phase 1, ausgelassen, Reiter 1 von 5',
      );
      expect(
        phaseTabSemantics(m.tabs[1], 1, 5),
        'Phase 2, teilweise erledigt, Reiter 2 von 5',
      );
      // Nirgends ein Haken für eine nicht vollständig erledigte Phase.
      expect(
        find.descendant(
          of: find.byType(PhaseTabs),
          matching: find.byWidgetPredicate(
            (Widget w) => w is CuraIcon && w.data == CuraIcons.check,
          ),
        ),
        findsNothing,
      );
    });

    testWidgets('gewählter Reiter skipped: ohne gestrichelten Rand, Karte '
        'ohne Startknopf', (WidgetTester tester) async {
      final PathViewModel m = _mixed();
      await _pump(tester, m);
      await tester.tap(_tabFinder(m, 0));
      await tester.pumpAndSettle();
      expect(_selected(tester), 0);
      expect(
        find.descendant(
          of: find.byType(PhaseTabs),
          matching: find.byType(DashedBorder),
        ),
        findsNWidgets(1),
      );
      expect(find.text(S.phaseSkipped(1)), findsWidgets);
      expect(find.text(S.skippedCardLine), findsOneWidget);
      expect(find.text(S.toCurrentPhase), findsOneWidget);
      expect(find.text(S.start), findsNothing);
      // Nirgends „geschafft“ für Phase 1 (UI-V3-87).
      expect(find.text(S.phaseDone(1)), findsNothing);
      expect(find.text(S.phaseDoneWeeks(1, 2)), findsNothing);
      expect(find.textContaining('geschafft'), findsNothing);
    });

    testWidgets('Ziel-Reiter: „N von M Phasen geschafft“', (
      WidgetTester tester,
    ) async {
      final List<Phase> ph = _phases(<int>[1, 1]);
      final PathViewModel m = _model(ph, current: 'p2', done: _idsOf(ph, 'p2'));
      await _pump(tester, m);
      expect(_selected(tester), 2);
      expect(find.text(S.phasesDoneOf(1, 2)), findsOneWidget);
      expect(find.text(S.allPhasesDone(2)), findsNothing);
      expect(find.byType(GoalTab), findsOneWidget);
    });
  });

  group('Route und Painter (F2-4b1-3, UI-V3-88, UI-V3-89)', () {
    test('Abschnitt nur durchgezogen bei zwei begangenen Enden: 1 erledigt, '
        '2 und 3 ausgelassen, 4 aktuell', () {
      const List<NodeLook> looks = <NodeLook>[
        NodeLook.done,
        NodeLook.skipped,
        NodeLook.skipped,
        NodeLook.current,
      ];
      // 1→2, 2→3, 3→4 gestrichelt; 4→Gipfel gestrichelt (Fahne offen).
      expect(
        <bool>[
          for (int i = 0; i < 4; i++)
            routeSegmentSolid(looks, FlagLook.open, i),
        ],
        <bool>[false, false, false, false],
      );
      // Erledigt → aktuell durchgezogen.
      expect(
        routeSegmentSolid(
          const <NodeLook>[NodeLook.done, NodeLook.current],
          FlagLook.open,
          0,
        ),
        isTrue,
      );
      // Ausgelassen vor erledigt: gestrichelt (früher durchgezogen).
      expect(
        routeSegmentSolid(
          const <NodeLook>[NodeLook.skipped, NodeLook.done],
          FlagLook.done,
          0,
        ),
        isFalse,
      );
      // Letzter Knoten ausgelassen, Abschluss erledigt: zum Gipfel gestrichelt.
      expect(
        routeSegmentSolid(
          const <NodeLook>[NodeLook.done, NodeLook.skipped],
          FlagLook.done,
          1,
        ),
        isFalse,
      );
      // Alles erledigt: alles durchgezogen (unverändert).
      for (int i = 0; i < 3; i++) {
        expect(
          routeSegmentSolid(
            const <NodeLook>[NodeLook.done, NodeLook.done, NodeLook.done],
            FlagLook.done,
            i,
          ),
          isTrue,
        );
      }
    });

    testWidgets('Reiter skipped: Painter bekommt ausgelassene Knoten und '
        'Fahne, Tipp öffnet Hinweise und startet nichts (UI-V3-93)', (
      WidgetTester tester,
    ) async {
      final PathViewModel m = _mixed();
      final _Calls calls = await _pump(tester, m);
      await tester.tap(_tabFinder(m, 0));
      await tester.pumpAndSettle();
      final RoutePainter painter = _routePainter(tester);
      expect(painter.looks, everyElement(NodeLook.skipped));
      expect(painter.flag, FlagLook.skipped);
      final PhaseView p1 = m.phases[0];
      final Offset origin = tester.getTopLeft(
        find.byKey(const ValueKey<String>('iceberg-route')),
      );
      await tester.tapAt(
        origin +
            painter.summit +
            const Offset(
              IcebergMetrics.clothWidth / 2,
              IcebergMetrics.clothHeight / 2 - IcebergMetrics.mastHeight,
            ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(S.nodeLabel(1, S.statusSkipped)));
      await tester.pumpAndSettle();
      expect(calls.hints, <String>[p1.end.id, p1.weeks[0].goal.id]);
      expect(calls.today, 0);
      expect(m.skippedHintFor(p1.end), S.hintSkippedPhase);
      expect(m.skippedHintFor(p1.weeks[0].goal), S.hintSkippedWeek);
    });
  });

  group('Rahmen und Hinweis (F2-4b1-7)', () {
    Color frameOf(WidgetTester tester) {
      final DecoratedBox box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(PhaseTabs),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      return (box.decoration as BoxDecoration).color!;
    }

    testWidgets('mit ausgelassenem Reiter steht der Rahmen deckend', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _mixed());
      expect(frameOf(tester).a, 1.0);
    });

    testWidgets('ohne ausgelassenen Reiter bleibt der Rahmen bei 90 %', (
      WidgetTester tester,
    ) async {
      final List<Phase> ph = _phases(<int>[1, 1]);
      await _pump(tester, _model(ph, current: 'p1'));
      expect(frameOf(tester).a, closeTo(0.9, 0.01));
    });

    testWidgets('Hinweis zur Fahne einer ausgelassenen Phase überdeckt die '
        'Reiter nicht (Szenario sk-iceberg-hint-skipped-flag)', (
      WidgetTester tester,
    ) async {
      setViewport(tester, Viewports.phone);
      await tester.pumpWidget(
        const PreviewApp(
          config: PreviewConfig(scenarioId: 'sk-iceberg-hint-skipped-flag'),
        ),
      );
      await tester.pumpAndSettle();
      final Finder hint = find.byKey(ProbeKeys.hint);
      expect(hint, findsOneWidget);
      final double tabsBottom = tester.getRect(find.byType(PhaseTabs)).bottom;
      expect(tester.getRect(hint).top, greaterThanOrEqualTo(tabsBottom));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Label mit ↷: Konstanten der Layout-Tests (F2-4b1-K)', () {
    testWidgets('Messung ≤ Konstante (echte Fonts, Skala 1,0 und 1,3)', (
      WidgetTester tester,
    ) async {
      for (final (double, List<(double, double, double)>) e
          in kSkippedLabelSizes) {
        await pumpApp(tester, const SizedBox.shrink(), textScale: e.$1);
        final BuildContext context = tester.element(find.byType(Scaffold));
        for (int n = 1; n <= 6; n++) {
          for (final (int, String) v in <(int, String)>[
            (0, S.phaseSkipped(n)),
            (1, S.phasePartial(n)),
          ]) {
            final ({Size size, double oneLine}) m = MapLabel.measureSkipped(
              context,
              v.$2,
              null,
              TextScaler.linear(e.$1),
            );
            final (double, double, double) k = e.$2[v.$1];
            final String why = 's=${e.$1} "${v.$2}" gemessen $m';
            expect(m.size.width, lessThanOrEqualTo(k.$1), reason: why);
            expect(m.size.height, lessThanOrEqualTo(k.$2), reason: why);
            expect(m.oneLine, lessThanOrEqualTo(k.$3), reason: why);
          }
        }
      }
    });
  });

  group('Label mit ↷ im Widget (UI-V3-91)', () {
    // Sieben Phasen, Phase 7 aktuell: Phasen 1 bis 6 ausgelassen bzw.
    // teilweise (gerade Phasen gespiegelt).
    PathViewModel seven() {
      final List<Phase> ph = _phases(<int>[4, 3, 2, 4, 1, 3, 2]);
      return _model(
        ph,
        current: 'p7',
        done: <String>[
          'p2-w1-d1',
          'p4-w1-d1',
          'p4-w1-d2',
          'p4-w1-d3',
          'p4-w1-goal',
          'p6-end',
        ],
      );
    }

    for (final Size size in Viewports.matrix) {
      for (final double scale in <double>[1, 1.3]) {
        testWidgets('B=${size.width}, Skala $scale: ↷, höchstens zwei Zeilen, '
            'überdeckt weder Knoten noch Fahne noch Reiter, Leitlinie '
            '≤ 24 dp', (WidgetTester tester) async {
          final PathViewModel m = seven();
          await _pump(tester, m, size: size, scale: scale);
          for (int i = 0; i < 6; i++) {
            final PhaseView p = m.phases[i];
            expect(p.tabState, PathTabState.skipped);
            await tester.ensureVisible(_tabFinder(m, i));
            await tester.pumpAndSettle();
            await tester.tap(_tabFinder(m, i));
            await tester.pumpAndSettle();
            expect(_selected(tester), i);
            // `ensureVisible` scrollt bei 320 × 568 auch den gemeinsamen
            // Bereich; wie beim Öffnen steht die Seite oben.
            for (final ScrollableState st in tester.stateList<ScrollableState>(
              find.byType(Scrollable),
            )) {
              if (st.axisDirection == AxisDirection.down) {
                st.position.jumpTo(0);
              }
            }
            await tester.pumpAndSettle();
            final String why = 'B=${size.width} s=$scale Phase ${i + 1}';
            final Finder label = find.byKey(
              const ValueKey<String>('iceberg-label'),
            );
            expect(label, findsOneWidget, reason: why);
            final MapLabel ml = tester.widget<MapLabel>(label);
            expect(ml.skipped, isTrue, reason: why);
            expect(
              ml.title,
              p.outcome == PhaseOutcome.partial
                  ? S.phasePartial(p.number)
                  : S.phaseSkipped(p.number),
              reason: why,
            );
            expect(
              find.descendant(
                of: label,
                matching: find.byWidgetPredicate(
                  (Widget w) => w is CuraIcon && w.data == CuraIcons.skip,
                ),
              ),
              findsOneWidget,
            );
            final RenderParagraph title = tester.renderObject<RenderParagraph>(
              find.descendant(of: label, matching: find.text(ml.title)),
            );
            // Zeilen: Höhe des Titels durch die Zeilenhöhe 20 dp × Skala.
            expect(
              (title.size.height / (20 * scale)).round(),
              lessThanOrEqualTo(2),
              reason: why,
            );
            expect(title.didExceedMaxLines, isFalse);
            final Rect lr = tester.getRect(label);
            // Reiter.
            expect(
              lr.overlaps(tester.getRect(find.byType(PhaseTabs))),
              isFalse,
              reason: why,
            );
            // Knoten und Fahne (aus dem Painter, Szenenkoordinaten).
            final Finder route = find.byKey(
              const ValueKey<String>('iceberg-route'),
            );
            final Offset origin = tester.getTopLeft(route);
            final RoutePainter rp = _routePainter(tester);
            for (final Offset n in rp.nodes) {
              final Offset c = origin + n;
              final Offset near = Offset(
                c.dx.clamp(lr.left, lr.right),
                c.dy.clamp(lr.top, lr.bottom),
              );
              expect(
                (c - near).distance,
                greaterThanOrEqualTo(
                  IcebergMetrics.nodeCurrentVisibleRadius - 1e-6,
                ),
                reason: '$why Knoten $n',
              );
            }
            final Offset foot = origin + rp.summit;
            final Rect flag = Rect.fromLTRB(
              foot.dx - IcebergMetrics.mast / 2,
              foot.dy - IcebergMetrics.mastHeight,
              foot.dx + IcebergMetrics.clothWidth,
              foot.dy,
            );
            expect(lr.overlaps(flag.deflate(1e-3)), isFalse, reason: why);
            final double clothY =
                foot.dy -
                IcebergMetrics.mastHeight +
                IcebergMetrics.clothHeight / 2;
            double leader(Offset a) {
              final Offset near = Offset(
                a.dx.clamp(lr.left, lr.right),
                a.dy.clamp(lr.top, lr.bottom),
              );
              return (a - near).distance;
            }

            expect(
              math.min(
                leader(Offset(flag.right, clothY)),
                leader(Offset(foot.dx, clothY)),
              ),
              lessThanOrEqualTo(IcebergMetrics.leaderMax + 0.5),
              reason: why,
            );
          }
        });
      }
    }

    testWidgets('ab 130 %: Meilensteinliste mit ↷ und Wort statt Label', (
      WidgetTester tester,
    ) async {
      final PathViewModel m = _mixed();
      await _pump(tester, m, scale: 1.5);
      await tester.tap(_tabFinder(m, 1));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('iceberg-label')), findsNothing);
      final Finder list = find.byKey(
        const ValueKey<String>('iceberg-milestones'),
      );
      expect(list, findsOneWidget);
      expect(
        find.descendant(of: list, matching: find.text(S.phasePartial(2))),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: list,
          matching: find.byWidgetPredicate(
            (Widget w) => w is CuraIcon && w.data == CuraIcons.skip,
          ),
        ),
        findsOneWidget,
      );
      for (final CuraIconData d in <CuraIconData>[
        CuraIcons.check,
        CuraIcons.trophy,
        CuraIcons.flag,
      ]) {
        expect(
          find.descendant(
            of: list,
            matching: find.byWidgetPredicate(
              (Widget w) => w is CuraIcon && w.data == d,
            ),
          ),
          findsNothing,
        );
      }
    });

    testWidgets('Abschluss erledigt in teilweiser Phase: Label mit ↷', (
      WidgetTester tester,
    ) async {
      final List<Phase> ph = _phases(<int>[2, 2]);
      final PathViewModel m = _model(
        ph,
        current: 'p2',
        done: <String>['p1-end', 'p1-w1-d1'],
      );
      await _pump(tester, m);
      await tester.tap(_tabFinder(m, 0));
      await tester.pumpAndSettle();
      expect(_routePainter(tester).flag, FlagLook.done);
      final MapLabel ml = tester.widget<MapLabel>(
        find.byKey(const ValueKey<String>('iceberg-label')),
      );
      expect(ml.title, S.phasePartial(1));
      expect(ml.skipped, isTrue);
    });

    testWidgets('bestehende Labels ohne ↷ (Phase geschafft, aktuelle Phase)', (
      WidgetTester tester,
    ) async {
      final List<Phase> ph = _phases(<int>[1, 1]);
      final PathViewModel m = _model(ph, current: 'p2', done: _idsOf(ph, 'p1'));
      await _pump(tester, m);
      expect(
        tester
            .widget<MapLabel>(
              find.byKey(const ValueKey<String>('iceberg-label')),
            )
            .skipped,
        isFalse,
      );
      await tester.tap(_tabFinder(m, 0));
      await tester.pumpAndSettle();
      final MapLabel ml = tester.widget<MapLabel>(
        find.byKey(const ValueKey<String>('iceberg-label')),
      );
      expect(ml.title, S.phaseDone(1));
      expect(ml.skipped, isFalse);
    });
  });
}

RoutePainter _routePainter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.byKey(const ValueKey<String>('iceberg-route')),
            )
            .painter!
        as RoutePainter;
