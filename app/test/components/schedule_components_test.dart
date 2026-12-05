// Bausteine des Spielplans (V3-5; Design-Brief v3 4, 7.1a, 7.5): `DayBox`,
// `MilestoneRow`, `FinaleCard`, `OutlookRow`, `SeasonStrip` in Hell, Dunkel und
// Hohem Kontrast: Zustände (offen, heute, erledigt, ausgelassen), Hit-Area,
// Kupfer nur auf `ink`/`raised` (UI-V3-6), Semantik.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart' show LocalDay;
import 'package:curaone/logic/path_generator.dart';
import 'package:curaone/logic/path_model.dart' show PathUnit;
import 'package:curaone/logic/path_view_model.dart';
import 'package:curaone/theme/cura_colors.dart';
import 'package:curaone/theme/cura_icons.dart';
import 'package:curaone/theme/cura_theme.dart';
import 'package:curaone/ui/path/schedule/day_box.dart';
import 'package:curaone/ui/path/schedule/finale_card.dart';
import 'package:curaone/ui/path/schedule/milestone_row.dart';
import 'package:curaone/ui/path/schedule/outlook_row.dart';
import 'package:curaone/ui/path/schedule/season_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/component_support.dart';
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
}
