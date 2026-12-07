// Ausgelassene Phase im Eisberg (F2-4b1-2; Erratum E-V3-7, UI-V3-85 bis
// UI-V3-94, ohne Painter und Geometrie): Reiter, Karte, Ziel-Karte,
// Abbildung auf Looks, Hinweistexte, Semantik. Keine „geschafft“-Aussage für
// eine nicht vollständig erledigte Phase (UI-V3-87).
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
import 'package:curaone/ui/path/iceberg/goal_tab.dart';
import 'package:curaone/ui/path/iceberg/iceberg_card.dart';
import 'package:curaone/ui/path/iceberg/iceberg_path_view.dart';
import 'package:curaone/ui/path/iceberg/iceberg_scene.dart';
import 'package:curaone/ui/path/iceberg/phase_tabs.dart';
import 'package:curaone/ui/path/path_host.dart';
import 'package:curaone/ui/path/schedule/dashed_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';
import '../support/pump_app.dart';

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

Future<_Calls> _pump(WidgetTester tester, PathViewModel model) async {
  setViewport(tester, Viewports.phone);
  final _Calls calls = _Calls();
  final GlobalKey manny = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: CuraTheme.build(brightness: Brightness.light),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(390, 844)),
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
}
