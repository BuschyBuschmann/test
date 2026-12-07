// Bausteine des Spielplans (V3-5; Design-Brief v3 4, 7.1a, 7.5): `DayBox`,
// `MilestoneRow`, `FinaleCard`, `OutlookRow`, `SeasonStrip` in Hell, Dunkel und
// Hohem Kontrast: Zustände (offen, heute, erledigt, ausgelassen), Hit-Area,
// Kupfer nur auf `ink`/`raised` (UI-V3-6), Semantik.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart' show LocalDay;
import 'package:curaone/logic/framework.dart' show Phase;
import 'package:curaone/logic/manny_occasions.dart' show MannyPose;
import 'package:curaone/logic/path_from_phases.dart';
import 'package:curaone/logic/path_generator.dart';
import 'package:curaone/logic/path_model.dart' show PathUnit;
import 'package:curaone/logic/path_view_model.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/ui/path/path_host.dart';
import 'package:curaone/ui/path/schedule/dashed_border.dart';
import 'package:curaone/ui/path/schedule/day_box.dart';
import 'package:curaone/ui/path/schedule/finale_card.dart';
import 'package:curaone/ui/path/schedule/milestone_row.dart';
import 'package:curaone/ui/path/schedule/outlook_row.dart';
import 'package:curaone/ui/path/schedule/schedule_view.dart';
import 'package:curaone/ui/path/schedule/season_strip.dart';
import 'package:curaone/ui/path/schedule/week_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/component_support.dart';
import '../support/framework_builders.dart';
import '../support/pump_app.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  bool hc = false,
}) async {
  setViewport(tester, Viewports.phone);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: CuraTheme.build(brightness: brightness, highContrast: hc),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

const LocalDay _today = LocalDay(2026, 10, 7);

/// Woche 5 (Verletzung vor 30 Tagen), [done] erledigt.
PathViewModel _model({List<String> done = const <String>[], int days = 30}) =>
    PathViewModel.fromProgress(
      computePathProgress(
        injuryDate: _today.addDays(-days),
        today: _today,
        completedUnitIds: done,
      ),
    );

void main() {
  for (final (String, Brightness, bool) v in <(String, Brightness, bool)>[
    ('hell', Brightness.light, false),
    ('dunkel', Brightness.dark, false),
    ('Hoher Kontrast', Brightness.light, true),
  ]) {
    group('DayBox, ${v.$1}', () {
      testWidgets('Zustände: Füllung, Symbol, Rand; Kupfer nur auf ink bzw. '
          'raised', (WidgetTester tester) async {
        await _pump(
          tester,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final UnitState s in UnitState.values) ...<Widget>[
                DayBox(state: s, semanticLabel: 'tag-${s.name}'),
                DayBox(
                  state: s,
                  kind: DayBoxKind.goal,
                  semanticLabel: 'ziel-${s.name}',
                ),
              ],
            ],
          ),
          brightness: v.$2,
          hc: v.$3,
        );
        final CuraColors c = colorsAt(tester, find.byType(DayBox).first);
        Iterable<BoxDecoration> under(String l) => decorationsUnder(
          tester,
          find.byWidgetPredicate(
            (Widget w) => w is DayBox && w.semanticLabel == l,
          ),
        );
        // erledigt: Tag auf `ink`, Ziel auf `ink` (hell) bzw. `raised` (dunkel).
        expect(
          under('tag-done').any((BoxDecoration d) => d.color == c.ink),
          isTrue,
        );
        expect(
          under(
            'ziel-done',
          ).any((BoxDecoration d) => d.color == (c.isDark ? c.raised : c.ink)),
          isTrue,
        );
        // heute: `lead`, Ring `text1`.
        expect(
          under('tag-today').any((BoxDecoration d) => d.color == c.lead),
          isTrue,
        );
        expect(
          under('tag-today').any(
            (BoxDecoration d) =>
                d.border is Border &&
                (d.border! as Border).top.color == c.text1,
          ),
          isTrue,
        );
        // offen: Rand `control` 1,5 dp ohne Füllung.
        expect(
          under('tag-open').any(
            (BoxDecoration d) =>
                d.color == null &&
                d.border is Border &&
                (d.border! as Border).top.color == c.control,
          ),
          isTrue,
        );
        // Kupfer (`reward`) steht nur im erledigten Ziel.
        for (final String l in <String>[
          'tag-open',
          'tag-today',
          'tag-done',
          'tag-skipped',
          'ziel-open',
          'ziel-today',
          'ziel-skipped',
          'ziel-done',
        ]) {
          final Finder box = find.byWidgetPredicate(
            (Widget w) => w is DayBox && w.semanticLabel == l,
          );
          final bool copper = tester
              .widgetList<CuraIcon>(
                find.descendant(of: box, matching: find.byType(CuraIcon)),
              )
              .any((CuraIcon i) => i.color == c.reward);
          expect(copper, l == 'ziel-done', reason: l);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('Hit-Area ≥ 48 × 48 dp, Schaltfläche mit Label', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle sem = tester.ensureSemantics();
        int taps = 0;
        await _pump(
          tester,
          DayBox(
            state: UnitState.open,
            semanticLabel: 'Woche 5, Tag 2, gesperrt',
            onPressed: () => taps++,
          ),
          brightness: v.$2,
          hc: v.$3,
        );
        final Size s = tester.getSize(find.byType(DayBox));
        expect(s.width, greaterThanOrEqualTo(48));
        expect(s.height, greaterThanOrEqualTo(48));
        final SemanticsNode n = tester.getSemantics(
          find.bySemanticsLabel('Woche 5, Tag 2, gesperrt'),
        );
        expect(n.getSemanticsData().flagsCollection.isButton, isTrue);
        await tester.tap(find.byType(DayBox));
        expect(taps, 1);
        sem.dispose();
      });
    });
  }

  testWidgets('FinaleCard: offen (Fahne), heute (Start-Dreieck, Wort), '
      'erledigt (Pokal, „Return to Sport geschafft“)', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle sem = tester.ensureSemantics();
    for (final UnitState s in <UnitState>[
      UnitState.open,
      UnitState.today,
      UnitState.done,
    ]) {
      await _pump(tester, FinaleCard(state: s, week: 12, onPressed: () {}));
      expect(find.text(S.unitBoss), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text(S.tableWeek), findsOneWidget);
      expect(
        find.text(S.todayWord),
        s == UnitState.today ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(S.doneTitle),
        s == UnitState.done ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(S.hintBossGoal),
        s == UnitState.open ? findsOneWidget : findsNothing,
      );
      expect(find.bySemanticsLabel(FinaleCard.labelFor(s, 12)), findsOneWidget);
      final CuraColors c = colorsAt(tester, find.byType(FinaleCard));
      expect(
        decorationsUnder(
          tester,
          find.byType(FinaleCard),
        ).any((BoxDecoration d) => d.color == c.lead),
        isTrue,
      );
    }
    sem.dispose();
  });

  testWidgets('OutlookRow: Schloss, Titel, ≥ 48 dp, Label', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle sem = tester.ensureSemantics();
    await _pump(tester, OutlookRow(onPressed: () {}));
    expect(find.text(S.outlookTitle), findsOneWidget);
    expect(
      tester.getSize(find.byType(OutlookRow)).height,
      greaterThanOrEqualTo(48),
    );
    expect(find.bySemanticsLabel(S.outlookLabel), findsOneWidget);
    sem.dispose();
  });

  testWidgets('MilestoneRow: Zustände und Semantik', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle sem = tester.ensureSemantics();
    final PathViewModel m = _model(
      days: 21,
      done: <String>[
        for (final PathUnit u in kSamplePath.takeWhile(
          (PathUnit u) => u.id != 'p1-end',
        ))
          u.id,
      ],
    );
    await _pump(tester, MilestoneRow(phase: m.phases.first, onPressed: () {}));
    expect(find.text(S.unitPhaseEnd), findsOneWidget);
    expect(find.text(S.todayWord), findsOneWidget);
    expect(
      find.bySemanticsLabel(S.labelWithValue(S.unitPhaseEnd, S.todayWord)),
      findsOneWidget,
    );
    expect(find.byType(CuraIcon), findsOneWidget);
    sem.dispose();
  });

  testWidgets('SeasonStrip: aktuelles Feld mit Teilfüllung (1 von 4)', (
    WidgetTester tester,
  ) async {
    final PathViewModel m = _model(done: <String>['w5-d1']);
    await _pump(tester, SeasonStrip(phases: m.phases, finale: UnitState.open));
    final Iterable<FractionallySizedBox> part = tester
        .widgetList<FractionallySizedBox>(find.byType(FractionallySizedBox));
    expect(part.single.heightFactor, 0.25);
  });

  testWidgets('SeasonStrip: 12 Wochenfelder, 3 Phasen, Finalfeld', (
    WidgetTester tester,
  ) async {
    final PathViewModel m = _model();
    await _pump(tester, SeasonStrip(phases: m.phases, finale: UnitState.open));
    expect(find.text(S.icebergPhaseTab(1)), findsOneWidget);
    expect(find.text(S.icebergPhaseTab(2)), findsOneWidget);
    expect(find.text(S.icebergPhaseTab(3)), findsOneWidget);
    expect(m.weeks.length, 12);
  });

  group('ausgelassene Phase im Spielplan (E-V3-7, UI-V3-95 bis -97)', () {
    const LocalDay ref = LocalDay(2026, 9, 1);
    final List<Phase> ph = <Phase>[
      for (int i = 0; i < 3; i++)
        phase('p${i + 1}', i, weeks: <int>[2, 1, 1][i]),
    ];

    /// Phase 1: nichts erledigt; Phase 2: Tag 1 erledigt,
    /// Abschluss ausgelassen; Phase 3 aktiv.
    PathViewModel skippedModel({List<String> extra = const <String>[]}) =>
        PathViewModel.fromPhasePath(
          buildPathFromPhases(
            phases: ph,
            currentPhaseId: 'p3',
            completedUnitIds: <String>['p2-w1-d1', ...extra],
            referenceDate: ref,
            today: ref,
          ),
        );

    Widget table(PathViewModel m) => SingleChildScrollView(
      child: WeekTable(
        phases: m.phases,
        activeWeek: m.today?.week,
        onUnitTap: (UnitView u, Rect r) {},
      ),
    );

    for (final (String, Brightness, bool) v in <(String, Brightness, bool)>[
      ('hell', Brightness.light, false),
      ('dunkel', Brightness.dark, false),
      ('Hoher Kontrast', Brightness.light, true),
    ]) {
      testWidgets('Wochenzeilen und Phasenzeilen, ${v.$1}', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle sem = tester.ensureSemantics();
        final PathViewModel m = skippedModel();
        await _pump(tester, table(m), brightness: v.$2, hc: v.$3);
        final CuraColors c = colorsAt(tester, find.byType(WeekTable));
        // Woche 1 und 2 ausgelassen, Woche 3 teilweise (hat Tag 1).
        expect(find.text(S.statusSkipped), findsNWidgets(2));
        expect(find.text(S.statusPartial), findsOneWidget);
        // Wochenlabel bleibt text1 (nicht gedämpft), nur „erledigt“ ist text2.
        for (final int w in <int>[1, 2, 3]) {
          expect(
            tester.widget<Text>(find.text(S.weekTitle(w))).style!.color,
            c.text1,
          );
        }
        // Phasenzeilen nach Tabelle 3.6: 1 ausgelassen (Abschluss ausgelassen),
        // 2 teilweise (Abschluss ausgelassen), 3 offen.
        expect(find.text(S.phaseSkipped(1)), findsOneWidget);
        expect(find.text(S.phasePartial(2)), findsOneWidget);
        expect(find.text(S.phaseEndSkipped), findsNWidgets(2));
        expect(find.text(S.phaseDone(1)), findsNothing);
        expect(find.text(S.phaseDone(2)), findsNothing);
        expect(find.text(S.statusDone), findsNothing);
        for (final String t in <String>[S.phaseSkipped(1), S.phasePartial(2)]) {
          expect(tester.widget<Text>(find.text(t)).style!.color, c.text2);
        }
        // Gestricheltes Feld mit ↷ in den zwei Abschlusszeilen, mindestens 48 dp.
        final Finder rows = find.byType(MilestoneRow);
        for (int i = 0; i < 2; i++) {
          expect(
            find.descendant(
              of: rows.at(i),
              matching: find.byType(DashedBorder),
            ),
            findsOneWidget,
          );
          expect(tester.getSize(rows.at(i)).height, greaterThanOrEqualTo(48));
        }
        expect(
          find.bySemanticsLabel(
            S.labelWithValue(S.unitPhaseEnd, S.phaseSkipped(1)),
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            S.labelWithValue(
              S.unitPhaseEnd,
              S.labelWithValue(S.phasePartial(2), S.phaseEndSkipped),
            ),
          ),
          findsOneWidget,
        );
        sem.dispose();
      });
    }

    testWidgets('gesperrte, vollständig erledigte Phase heißt nicht '
        '„geschafft“ (RTS erledigt, Physio schaltet zurück)', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final PathViewModel base = PathViewModel.fromPhasePath(
        buildPathFromPhases(
          phases: ph,
          currentPhaseId: 'p1',
          completedUnitIds: const <String>[],
          referenceDate: ref,
          today: ref,
        ),
      );
      final List<String> p3 = <String>[
        for (final UnitView u in base.phases[2].units) u.id,
      ];
      final PathViewModel m = PathViewModel.fromPhasePath(
        buildPathFromPhases(
          phases: ph,
          currentPhaseId: 'p1',
          completedUnitIds: p3,
          referenceDate: ref,
          today: ref,
        ),
      );
      expect(m.phases[2].isComplete, isTrue);
      expect(m.phases[2].tabState, PathTabState.locked);
      await _pump(tester, table(m));
      expect(find.text(S.phaseDone(3)), findsNothing);
      expect(find.text(S.phaseDone(1)), findsNothing);
      final Finder row = find.byType(MilestoneRow).at(2);
      expect(
        find.descendant(of: row, matching: find.text(S.unitPhaseEnd)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.text(S.hintComesInWeek(m.phases[2].endAfterWeek)),
        ),
        findsOneWidget,
      );
      // Das erledigte Kästchen (gefüllter Pokal) bleibt sichtbar.
      expect(
        find.descendant(
          of: row,
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is CuraIcon && w.data == CuraIcons.trophy && w.filled,
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          S.labelWithValue(
            S.unitPhaseEnd,
            S.hintComesInWeek(m.phases[2].endAfterWeek),
          ),
        ),
        findsWidgets,
      );
      sem.dispose();
    });

    testWidgets('teilweise erledigte Phase mit erledigtem Abschluss', (
      WidgetTester tester,
    ) async {
      final PathViewModel m = PathViewModel.fromPhasePath(
        buildPathFromPhases(
          phases: ph,
          currentPhaseId: 'p2',
          completedUnitIds: <String>['p1-end'],
          referenceDate: ref,
          today: ref,
        ),
      );
      await _pump(tester, table(m));
      expect(find.text(S.phasePartial(1)), findsOneWidget);
      expect(find.text(S.phaseEndDone), findsOneWidget);
      expect(find.text(S.phaseDone(1)), findsNothing);
      expect(find.text(S.statusDone), findsNothing);
    });

    testWidgets('Vorrang: erledigt, heute und gesperrt ohne Markierung', (
      WidgetTester tester,
    ) async {
      // Phase 1: Woche 1 vollständig erledigt, Phase 2 aktiv (heute), Phase 3 gesperrt.
      final PathViewModel m = PathViewModel.fromPhasePath(
        buildPathFromPhases(
          phases: ph,
          currentPhaseId: 'p2',
          completedUnitIds: <String>[
            'p1-w1-d1',
            'p1-w1-d2',
            'p1-w1-d3',
            'p1-w1-goal',
            'p1-w2-d1',
          ],
          referenceDate: ref,
          today: ref,
        ),
      );
      await _pump(tester, table(m));
      expect(find.text(S.statusDone), findsOneWidget);
      expect(find.text(S.statusLocked), findsOneWidget);
      expect(find.text(S.statusSkipped), findsNothing);
      expect(find.text(S.statusPartial), findsOneWidget);
      // Woche 2 (teilweise) steht vor heute; erledigte Woche 1 ist text2.
      final CuraColors c = colorsAt(tester, find.byType(WeekTable));
      expect(
        tester.widget<Text>(find.text(S.weekTitle(1))).style!.color,
        c.text2,
      );
    });

    testWidgets('keine Zahl verpasster Einheiten, kein Ausrufezeichen', (
      WidgetTester tester,
    ) async {
      await _pump(tester, table(skippedModel()));
      final Iterable<String> texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((Text t) => t.data ?? '');
      for (final String t in texts) {
        expect(t.contains('!'), isFalse, reason: t);
        expect(RegExp(r'\d+ (von|Einheiten|verpasst)').hasMatch(t), isFalse);
      }
    });

    testWidgets('SeasonStrip füllt nur erledigtes Ziel-Training', (
      WidgetTester tester,
    ) async {
      // Woche 1: drei Tage erledigt, Ziel-Training ausgelassen; Woche 2:
      // Ziel-Training erledigt; Phase 3 aktiv.
      final PathViewModel m = skippedModel(
        extra: <String>['p1-w1-d1', 'p1-w1-d2', 'p1-w1-d3', 'p1-w2-goal'],
      );
      await _pump(
        tester,
        SeasonStrip(phases: m.phases, finale: UnitState.open),
      );
      final CuraColors c = colorsAt(tester, find.byType(SeasonStrip));
      final int filled = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((DecoratedBox b) {
            final Decoration d = b.decoration;
            return d is BoxDecoration &&
                d.color == c.boardNum &&
                d.border == null;
          })
          .length;
      expect(filled, 1, reason: 'nur Woche 2 mit erledigtem Ziel-Training');
    });

    testWidgets('Tipp auf ausgelassene Kästchen und Abschluss öffnet nur den '
        'Hinweis (hintSkippedDay)', (WidgetTester tester) async {
      final PathViewModel m = skippedModel();
      final List<(String, bool)> hints = <(String, bool)>[];
      int opened = 0;
      final PathHost host = PathHost(
        onOpenToday: () => opened++,
        onMannyTap: () {},
        onHint: (String id, Rect r) => hints.add((id, r != Rect.zero)),
        onUserScroll: () {},
        mannyPose: MannyPose.neutral,
        mannyKey: GlobalKey(),
      );
      await _pump(
        tester,
        SizedBox(
          width: 390,
          height: 800,
          child: ScheduleView(
            model: m,
            header: const PathHeaderData(
              title: 'Woche 4',
              phaseLine: 'Phase 3',
              streakCount: 0,
              streakFrozen: false,
              freezes: 0,
              sample: false,
            ),
            host: host,
          ),
        ),
      );
      // Fenster ab Woche 3: Tag 2 der Woche 3 ist ausgelassen.
      final UnitView skipped = m.unitById('p2-w1-d2')!;
      expect(skipped.state, UnitState.skipped);
      expect(m.skippedHintFor(skipped), S.hintSkippedDay);
      await tester.tap(
        find.bySemanticsLabel(
          WeekTable.boxLabel(
            m.weeks.firstWhere((WeekView w) => w.week == 3),
            skipped,
          ),
        ),
      );
      await tester.pump();
      expect(hints.map(((String, bool) h) => h.$1), <String>['p2-w1-d2']);
      expect(opened, 0);
      await tester.tap(find.byType(MilestoneRow).first);
      await tester.pump();
      expect(hints.last.$1, 'p2-end');
      expect(m.skippedHintFor(m.unitById('p2-end')!), S.hintPartialPhase);
      expect(opened, 0);
    });
  });
}
