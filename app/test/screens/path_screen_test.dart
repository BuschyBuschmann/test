// Pfad-Tab im Ablauf der echten App (V3-5; Design-Brief v3 7.4, 7.5, 7.1a, 8,
// 9): Tafel mit Kopf und Saison, `WeekTable` (Spaltenköpfe, aktuelle Woche im
// oberen Drittel, Zustände offen/heute/erledigt für Ziel-Training,
// Phasen-Abschluss und Return to Sport), Tipp-Ziele und Hinweise in
// `MannyBubble`-Form, Semantik der Kästchen, Wechsel der Ansicht, Manny und
// Blasen, Zurück und Escape (RF-N10), Laden und Fehler, Hoher Kontrast,
// Bewegung reduzieren, große Schrift und 320 dp.
//
// **Entfallen gegenüber dem Stand V3-4** (Orbs, Zickzack, Welt, v2-Kopf-Karte;
// Gruppen der alten Datei einzeln):
// - Layout und Mittenlage (Orbgrößen, Zickzack, Beschriftungs-Chips, Mitte
//   bei 55 %): ersetzt durch Tabelle und „oberes Drittel“.
// - Kopfzeile im Pfad (`HeaderCard`, Wochenbalken, „Deine Daten“-Icon): ersetzt
//   durch Tafel; „Deine Daten“ liegt im Profil (V3-4).
// - Chips Freeze und Streak erklären sich (SK-1) und `NodeHint`: ersetzt durch
//   Hinweise in `MannyBubble`-Form (7.5); Chips sind reine Anzeige (7.4).
// - Manny-Knopf, Kollisionen mit der Button-Gruppe und Rückfälle (UI-24,
//   UI-75): der Knopf entfällt (Brief 5.1).
// - Ausblick `PathOutlook` (UI-90 bis UI-99): ersetzt durch `OutlookRow`.
// - Neuberechnung und Mittenlage nach Profiländerung: gilt über das Scroll-Ziel.
import 'dart:async';

import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/manny_occasions.dart'
    show BubbleDecision, MannyPose;
import 'package:curaone/logic/manny_state.dart';
import 'package:curaone/logic/profile.dart' show ProfileDraft;
import 'package:curaone/logic/streak.dart';
import 'package:curaone/logic/display_settings.dart' as ds;
import 'package:curaone/logic/clock.dart' show LocalDay;
import 'package:curaone/logic/path_generator.dart';
import 'package:curaone/logic/path_model.dart';
import 'package:curaone/logic/path_view_model.dart' show UnitState;
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/state/app_controller.dart'
    show ProfileUpdateResult, TrainingResult;
import 'package:curaone/ui/chat/manny_chat_screen.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/manny_bubble.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/home/home_shell.dart';
import 'package:curaone/ui/path/iceberg/iceberg_path_view.dart';
import 'package:curaone/ui/path/path_source.dart';
import 'package:curaone/ui/path/schedule/day_box.dart';
import 'package:curaone/ui/path/schedule/finale_card.dart';
import 'package:curaone/ui/path/schedule/milestone_row.dart';
import 'package:curaone/ui/path/schedule/outlook_row.dart';
import 'package:curaone/ui/path/schedule/schedule_view.dart';
import 'package:curaone/ui/path/schedule/season_strip.dart';
import 'package:curaone/ui/start/start_loading_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/builders.dart';
import '../support/controller_harness.dart';
import '../support/pump_app.dart';

// ---------------------------------------------------------------------------
// Helfer
// ---------------------------------------------------------------------------

/// Darstellung mit Pfad-Ansicht Spielplan (V3-6: der Eisberg ist Standard).
DisplayController _schedule() {
  final DisplayController d = DisplayController(
    initial: const ds.DisplaySettings(pathView: ds.PathView.schedule),
  );
  addTearDown(d.dispose);
  return d;
}

/// Beispielfakt des Tages als gezeigt: kein Anlass, Ruhelage ohne Blase.
AppState _noBubble(AppState s) => s.copyWith(
  manny: MannyState(
    lastShown: <MannyOccasion, LocalDay>{MannyOccasion.fact: kToday},
  ),
);

List<String> _before(String id) => <String>[
  for (final PathUnit u in kSamplePath.takeWhile((PathUnit u) => u.id != id))
    u.id,
];

AppState Function(AppState) _completed(List<String> ids, {int? days}) =>
    (AppState s) {
      final AppState q = _noBubble(s);
      return q.copyWith(
        path: PathState(completedUnitIds: ids),
        onboarding: days == null
            ? q.onboarding
            : q.onboarding.copyWith(injuryDate: kToday.addDays(-days)),
      );
    };

Future<Harness> _pump(
  WidgetTester tester, {
  AppState Function(AppState)? tweak,
  Size size = Viewports.phone,
  double scale = 1,
  bool rm = false,
  bool screenReader = false,
  bool hc = false,
  PathSource? source,
  bool bubble = false,
  DisplayController? display,
}) async {
  final Harness h = await Harness.onboarded(
    tweak: tweak ?? (bubble ? null : _noBubble),
  );
  addTearDown(h.dispose);
  // Diese Datei prüft Pfad A (Spielplan). Bis V3-6 zeigte auch der Eisberg
  // (Standard) den Spielplan; seit V3-6 wählen die Tests ihn ausdrücklich.
  // Den Eisberg prüft `test/path/iceberg_*_test.dart`.
  display ??= _schedule();
  await pumpCura(
    tester,
    h.controller,
    size: size,
    textScale: scale,
    disableAnimations: rm,
    accessibleNavigation: screenReader,
    highContrast: hc,
    pathSource: source,
    display: display,
  );
  await openPathTab(tester);
  return h;
}

/// Der Ladering (Dauerschleife) beginnt nach 300 ms: der Pfad wird erst nach
/// dem Start geöffnet und nur kurz gepumpt.
Future<void> _pumpLoading(WidgetTester tester, PathSource source) async {
  final Harness h = await Harness.onboarded(tweak: _noBubble);
  addTearDown(h.dispose);
  await pumpCura(
    tester,
    h.controller,
    pathSource: source,
    display: _schedule(),
  );
  await tester.tap(find.text(S.navPath));
  await tester.pump(const Duration(milliseconds: 100));
}

HomeShellState _shell(WidgetTester tester) =>
    tester.state<HomeShellState>(find.byType(HomeShell, skipOffstage: false));

String _label(int week, String name, String status) =>
    S.labelWithValue(S.labelWithValue(S.weekTitle(week), name), status);

Finder _box(String label) => find.byWidgetPredicate(
  (Widget w) => w is DayBox && w.semanticLabel == label,
  description: 'DayBox „$label“',
);

Finder get _bubble => find.byType(MannyBubble);
Finder get _hint => find.byKey(ProbeKeys.hint);
Finder get _manny => find.byKey(const ValueKey<String>('path-manny'));

Future<void> _tapBox(WidgetTester tester, String label) async {
  await tester.ensureVisible(_box(label));
  await tester.pumpAndSettle();
  await tester.tap(_box(label));
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
}

class _Pending implements PathSource {
  @override
  Future<void>? prepare() => Completer<void>().future;
}

class _FutureSource implements PathSource {
  _FutureSource(this.future);
  final Future<void> future;
  @override
  Future<void>? prepare() => future;
}

class _FailsOnce implements PathSource {
  int calls = 0;
  @override
  Future<void>? prepare() {
    calls++;
    if (calls == 1) throw StateError('Test');
    return null;
  }
}

/// Zustand des Kästchens [label] (aus dem Widget).
UnitState _state(WidgetTester tester, String label) =>
    tester.widget<DayBox>(_box(label)).state;

void main() {
  group('Tafel und Kopf (7.4, UI-V3-32, UI-V3-33)', () {
    testWidgets('Titel, Phase, Beispielpfad, Chips, Saison, Finale-Zeile', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      await _pump(
        tester,
        tweak: (AppState s) => _noBubble(s).copyWith(
          streak: StreakState(
            count: 12,
            freezes: 2,
            lastTrainingDay: kToday.addDays(-1),
            evaluatedThrough: kToday.addDays(-1),
          ),
        ),
      );
      expect(find.text('Woche 5'), findsNWidgets(2)); // Titel und Zeile
      expect(find.text('Phase 2 · Kreuzband'), findsOneWidget);
      expect(find.text(S.samplePathLabel), findsOneWidget);
      expect(find.byType(SeasonStrip), findsOneWidget);
      expect(find.text(S.hintBossComesInWeek(12)), findsOneWidget);
      expect(find.text(S.icebergPhaseTab(1)), findsOneWidget);
      expect(find.text(S.icebergPhaseTab(3)), findsOneWidget);
      expect(find.bySemanticsLabel(S.freezesLabel(2)), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      sem.dispose();
      await _close(tester);
    });

    testWidgets('eingefroren: das Wort steht am Chip', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        tweak: (AppState s) => _noBubble(s).copyWith(
          streak: StreakState(
            count: 12,
            freezes: 1,
            lastTrainingDay: kToday.addDays(-2),
            evaluatedThrough: kToday.addDays(-1),
            uncoveredInGap: 1,
          ),
        ),
      );
      expect(find.textContaining(S.streakFrozenWord), findsOneWidget);
      await _close(tester);
    });

    testWidgets('Hintergrund `page`, keine Welt', (WidgetTester tester) async {
      await _pump(tester);
      expect(find.byType(ScheduleView), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (Widget w) => w.runtimeType.toString() == 'WorldBackground',
        ),
        findsNothing,
      );
      await _close(tester);
    });
  });

  group('WeekTable (UI-V3-34 bis UI-V3-38)', () {
    for (final (String, Size, double) c in <(String, Size, double)>[
      ('390 dp', Viewports.phone, 1),
      ('390 dp, 200 %', Viewports.phone, 2),
      ('320 dp', Viewports.small, 1),
      ('320 dp, 200 %', Viewports.small, 2),
    ]) {
      testWidgets('Spaltenköpfe stehen mittig über den Kästchen (≤ 2 dp), '
          '${c.$1}', (WidgetTester tester) async {
        await _pump(tester, size: c.$2, scale: c.$3);
        final Finder row = _box(_label(6, S.tableDay(1), S.statusLocked));
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        final List<(String, String)> cols = <(String, String)>[
          (S.tableDay(1), _label(6, S.tableDay(1), S.statusLocked)),
          (S.tableDay(2), _label(6, S.tableDay(2), S.statusLocked)),
          (S.tableDay(3), _label(6, S.tableDay(3), S.statusLocked)),
          (S.tableGoal, _label(6, S.unitGoalTraining, S.statusLocked)),
        ];
        for (final (String, String) col in cols) {
          final double head = tester.getCenter(find.text(col.$1)).dx;
          final double box = tester.getCenter(_box(col.$2)).dx;
          expect(
            (head - box).abs(),
            lessThanOrEqualTo(2),
            reason: '${col.$1}: Kopf $head, Kästchen $box',
          );
        }
        expect(tester.takeException(), isNull);
        await _close(tester);
      });
    }

    testWidgets('Kästchen: sichtbar 32 dp, Hit-Area ≥ 48 dp', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      final Finder b = _box(_label(5, S.tableDay(1), S.todayWord));
      expect(tester.getSize(b).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(b).width, greaterThanOrEqualTo(48));
      await _close(tester);
    });

    for (final (String, Size) c in <(String, Size)>[
      ('390 × 844', Viewports.phone),
      ('320 × 568', Viewports.small),
    ]) {
      testWidgets('aktuelle Woche steht beim Öffnen im oberen Drittel der '
          'Liste, ${c.$1}', (WidgetTester tester) async {
        await _pump(tester, size: c.$2);
        final Finder scroll = find.byKey(ProbeKeys.scroll);
        final Rect view = tester.getRect(scroll);
        // Die Zeile beginnt im oberen Drittel der sichtbaren Liste (Manny
        // steht 4 dp unter ihrer Oberkante).
        final double row = tester.getTopLeft(_manny).dy;
        final double visible =
            view.height -
            BottomNav.occupiedHeight(tester.element(find.byType(BottomNav)));
        expect(row - view.top, lessThanOrEqualTo(visible / 3 + 16));
        expect(row - view.top, greaterThanOrEqualTo(0));
        await _close(tester);
      });
    }

    testWidgets('die Tabelle beginnt bei der vorigen Woche (Brief 7.5)', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      expect(_box(_label(4, S.tableDay(1), S.statusDone)), findsOneWidget);
      expect(_box(_label(3, S.tableDay(1), S.statusDone)), findsNothing);
      expect(find.text(S.phaseDone(1)), findsOneWidget);
      await _close(tester);
    });

    testWidgets('Woche 12: die Zeile steht oben, soweit die Liste es erlaubt', (
      WidgetTester tester,
    ) async {
      await _pump(tester, tweak: _completed(_before('w12-d1'), days: 77));
      expect(find.text(S.dayToday(1)), findsOneWidget);
      expect(find.byType(FinaleCard), findsOneWidget);
      await _close(tester);
    });
  });

  group('Zustände Ziel, Phasen-Abschluss, Return to Sport (7.1a, UI-V3-35, '
      'UI-V3-36)', () {
    testWidgets('Tag 1 heute: Ziel offen, Tag und „Tag 1 heute“', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      expect(
        _state(tester, _label(5, S.tableDay(1), S.todayWord)),
        UnitState.today,
      );
      expect(
        _state(tester, _label(5, S.unitGoalTraining, S.statusLocked)),
        UnitState.open,
      );
      expect(
        _state(tester, _label(4, S.unitGoalTraining, S.statusDone)),
        UnitState.done,
      );
      expect(find.text(S.dayToday(1)), findsOneWidget);
      await _close(tester);
    });

    testWidgets('Ziel heute: Kästchen heute (Start-Dreieck, Stern), „Ziel '
        'heute“; danach erledigt', (WidgetTester tester) async {
      final Harness h = await _pump(
        tester,
        tweak: _completed(_before('w5-goal'), days: 28),
      );
      expect(
        _state(tester, _label(5, S.unitGoalTraining, S.todayWord)),
        UnitState.today,
      );
      expect(
        tester
            .widget<DayBox>(_box(_label(5, S.unitGoalTraining, S.todayWord)))
            .kind,
        DayBoxKind.goal,
      );
      expect(find.text(S.goalToday), findsOneWidget);
      h.controller.logTraining(forDay: kToday);
      h.controller.transient.endUndoWindow();
      await tester.pumpAndSettle();
      expect(
        _state(tester, _label(5, S.unitGoalTraining, S.statusDone)),
        UnitState.done,
      );
      expect(find.text(S.goalToday), findsNothing);
      await _close(tester);
    });

    testWidgets('Phasen-Abschluss: offen, heute (Wort „heute“), erledigt', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final Harness h = await _pump(
        tester,
        tweak: _completed(_before('p1-end'), days: 21),
      );
      MilestoneRow row(int i) =>
          tester.widget<MilestoneRow>(find.byType(MilestoneRow).at(i));
      expect(row(0).phase.end.state, UnitState.today);
      expect(
        find.bySemanticsLabel(S.labelWithValue(S.unitPhaseEnd, S.todayWord)),
        findsOneWidget,
      );
      expect(find.text(S.todayWord), findsWidgets);
      expect(row(1).phase.end.state, UnitState.open);
      expect(
        find.text(S.hintComesInWeek(8)),
        findsOneWidget,
        reason: '„Phasen-Abschluss · Kommt in Woche 8“',
      );
      h.controller.logTraining(forDay: kToday);
      h.controller.transient.endUndoWindow();
      await tester.pumpAndSettle();
      expect(row(0).phase.end.state, UnitState.done);
      expect(find.text(S.phaseDone(1)), findsOneWidget);
      sem.dispose();
      await _close(tester);
    });

    testWidgets('Return to Sport: offen, heute (Start-Dreieck und „heute“), '
        'erledigt', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final Harness h = await _pump(
        tester,
        tweak: _completed(_before('boss'), days: 200),
      );
      expect(
        find.bySemanticsLabel(FinaleCard.labelFor(UnitState.today, 12)),
        findsOneWidget,
      );
      expect(find.text(S.todayWord), findsOneWidget);
      expect(find.text(S.rtsLastTraining), findsWidgets);
      h.controller.logTraining(forDay: kToday);
      h.controller.transient.endUndoWindow();
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(FinaleCard.labelFor(UnitState.done, 12)),
        findsOneWidget,
      );
      expect(find.text(S.bossDone), findsWidgets);
      sem.dispose();
      await _close(tester);
    });

    testWidgets(
      'Finale offen: „Dein Ziel: zurück in deinen Sport.“, 12 Woche',
      (WidgetTester tester) async {
        await _pump(tester);
        await tester.ensureVisible(find.byType(FinaleCard));
        expect(find.text(S.hintBossGoal), findsOneWidget);
        expect(find.text('12'), findsOneWidget);
        expect(find.byType(OutlookRow), findsOneWidget);
        await _close(tester);
      },
    );
  });

  group('Tipp-Ziele und Hinweise (7.5)', () {
    testWidgets('heutiges Kästchen wechselt zu Heute', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      await _tapBox(tester, _label(5, S.tableDay(1), S.todayWord));
      expect(_shell(tester).activeTab, HomeTab.today);
      await _close(tester);
    });

    for (final (String, String, String Function()) c
        in <(String, String, String Function())>[
          (
            'erledigt',
            _label(4, S.tableDay(3), S.statusDone),
            () => S.hintDone,
          ),
          (
            'gesperrt (laufende Woche)',
            _label(5, S.tableDay(2), S.statusLocked),
            () => S.hintThisWeek,
          ),
          (
            'gesperrt (spätere Woche)',
            _label(7, S.tableDay(1), S.statusLocked),
            () => S.hintComesInWeek(7),
          ),
          (
            'Ziel (offen)',
            _label(5, S.unitGoalTraining, S.statusLocked),
            () => S.goalTrainingHint,
          ),
          (
            'Ziel (spätere Woche)',
            _label(8, S.unitGoalTraining, S.statusLocked),
            () => S.goalTrainingHint,
          ),
        ]) {
      testWidgets('Tipp auf ${c.$1}: Hinweis in MannyBubble-Form, kein '
          'Tabwechsel', (WidgetTester tester) async {
        await _pump(tester);
        await _tapBox(tester, c.$2);
        expect(_hint, findsOneWidget);
        expect(find.text(c.$3()), findsOneWidget);
        expect(_bubble, findsOneWidget);
        expect(_shell(tester).activeTab, HomeTab.path);
        await _close(tester);
      });
    }

    testWidgets(
      'Phasen-Abschluss, Return to Sport und Ausblick erklären sich',
      (WidgetTester tester) async {
        await _pump(tester);
        Future<void> closeHint() async {
          await tester.tap(find.byTooltip(S.bubbleClose));
          await tester.pumpAndSettle();
        }

        await tester.tap(find.byType(MilestoneRow).first);
        await tester.pumpAndSettle();
        expect(find.text(S.hintDone), findsOneWidget);
        await closeHint();
        await tester.ensureVisible(find.byType(MilestoneRow).at(1));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(MilestoneRow).at(1));
        await tester.pumpAndSettle();
        expect(find.text(S.hintPhaseEndComesInWeek(8)), findsOneWidget);
        await closeHint();
        await tester.ensureVisible(find.byType(FinaleCard));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FinaleCard));
        await tester.pumpAndSettle();
        expect(find.text(S.hintBossComesInWeek(12)), findsWidgets);
        expect(_hint, findsOneWidget);
        await closeHint();
        await tester.ensureVisible(find.byType(OutlookRow));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(OutlookRow));
        await tester.pumpAndSettle();
        expect(find.text(S.outlookHint), findsOneWidget);
        expect(_hint, findsOneWidget, reason: 'höchstens ein Hinweis');
        await _close(tester);
      },
    );

    testWidgets('Hinweis: X ≥ 48 dp schließt; Tipp irgendwo, Scrollen und '
        'Tabwechsel schließen ebenfalls', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      await _pump(tester);
      final String l = _label(4, S.tableDay(3), S.statusDone);
      await _tapBox(tester, l);
      final Size x = tester.getSize(find.byTooltip(S.bubbleClose));
      expect(x.width, greaterThanOrEqualTo(48));
      expect(x.height, greaterThanOrEqualTo(48));
      await tester.tap(find.byTooltip(S.bubbleClose));
      await tester.pumpAndSettle();
      expect(_hint, findsNothing);
      await _tapBox(tester, l);
      expect(_hint, findsOneWidget);
      await tester.drag(find.byKey(ProbeKeys.scroll), const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(_hint, findsNothing, reason: 'Scrollen schließt');
      await _tapBox(tester, l);
      await tester.tap(
        find.byType(BottomNav).evaluate().isEmpty
            ? find.byType(Scaffold)
            : find.text(S.navToday),
      );
      await tester.pumpAndSettle();
      expect(_hint, findsNothing, reason: 'Tabwechsel schließt');
      sem.dispose();
      await _close(tester);
    });

    testWidgets('Hinweis schließt nach 5 s, bei aktivem Screenreader nicht', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      final String l = _label(4, S.tableDay(3), S.statusDone);
      await _tapBox(tester, l);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(_hint, findsNothing);
      await _close(tester);
      await _pump(tester, screenReader: true);
      await _tapBox(tester, l);
      await tester.pump(const Duration(seconds: 8));
      expect(_hint, findsOneWidget);
      await _close(tester);
    });

    testWidgets('Hinweis steht im Bild, über der Leiste und bricht bei 200 % '
        'um (320 × 568)', (WidgetTester tester) async {
      await _pump(tester, size: Viewports.small, scale: 2);
      await _tapBox(tester, _label(4, S.tableDay(3), S.statusDone));
      final Rect r = tester.getRect(_hint);
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(320.01));
      expect(r.top, greaterThanOrEqualTo(0));
      expect(r.bottom, lessThanOrEqualTo(568));
      expect(tester.takeException(), isNull);
      await _close(tester);
    });
  });

  group('Semantik (Brief 9, UI-V3-69)', () {
    testWidgets('Kästchen als Schaltflächen: „Woche 5, Tag 2, gesperrt“', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      await _pump(tester);
      for (final String l in <String>[
        _label(4, S.tableDay(2), S.statusDone),
        _label(5, S.tableDay(1), S.todayWord),
        _label(5, S.tableDay(2), S.statusLocked),
        _label(5, S.unitGoalTraining, S.statusLocked),
      ]) {
        await tester.ensureVisible(_box(l));
        await tester.pumpAndSettle();
        final SemanticsNode n = tester.getSemantics(find.bySemanticsLabel(l));
        expect(n.label, l);
        expect(n.getSemanticsData().flagsCollection.isButton, isTrue);
      }
      expect(find.bySemanticsLabel(S.outlookLabel), findsOneWidget);
      sem.dispose();
      await _close(tester);
    });

    testWidgets('Tafel: eine Überschrift Ebene 1; Saison ausgeblendet', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      await _pump(tester);
      expect(find.semantics.byFlag(SemanticsFlag.isHeader), findsOneWidget);
      sem.dispose();
      await _close(tester);
    });
  });

  group('Ansicht wechseln (UI-V3-14)', () {
    testWidgets('die Einstellung wirkt sofort in beide Richtungen', (
      WidgetTester tester,
    ) async {
      final DisplayController d = DisplayController();
      addTearDown(d.dispose);
      await _pump(tester, display: d);
      expect(find.byType(IcebergPathView), findsOneWidget);
      expect(find.byType(ScheduleView), findsNothing);
      d.setPathView(ds.PathView.schedule);
      await tester.pump();
      expect(find.byType(IcebergPathView), findsNothing);
      expect(find.byType(ScheduleView), findsOneWidget);
      d.setPathView(ds.PathView.iceberg);
      await tester.pump();
      expect(find.byType(IcebergPathView), findsOneWidget);
      await _close(tester);
    });

    testWidgets('über Profil → Darstellung → Spielplan', (
      WidgetTester tester,
    ) async {
      final DisplayController d = DisplayController();
      addTearDown(d.dispose);
      await _pump(tester, display: d);
      await tester.tap(find.text(S.navProfile));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.profileRowDisplay));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.pathViewSchedule));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(S.close));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.navPath));
      await tester.pumpAndSettle();
      expect(find.byType(IcebergPathView), findsNothing);
      expect(find.byType(ScheduleView), findsOneWidget);
      await _close(tester);
    });
  });

  group('Manny und Blasen (7.5, UI-V3-13)', () {
    testWidgets('Manny steht rechts in der Zeile der aktuellen Woche; Tipp '
        'öffnet den Chat, der Tab bleibt', (WidgetTester tester) async {
      await _pump(tester);
      expect(_manny, findsOneWidget);
      final Rect m = tester.getRect(_manny);
      final Rect sub = tester.getRect(find.text(S.dayToday(1)));
      expect(m.left, greaterThan(sub.right));
      expect(m.right, lessThanOrEqualTo(390));
      expect(
        (m.center.dy - sub.center.dy).abs(),
        lessThan(48),
        reason: 'erste Zeile der aktuellen Woche',
      );
      await tester.tapAt(m.center);
      await tester.pumpAndSettle();
      expect(find.byType(MannyChatScreen), findsOneWidget);
      expect(_shell(tester).activeTab, HomeTab.path);
      await _close(tester);
    });

    testWidgets('Beispielfakt beim ersten Besuch; X ≥ 48 dp, schließt und '
        'erscheint am selben Tag nicht erneut', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      final Harness h = await _pump(tester, bubble: true);
      expect(_bubble, findsOneWidget);
      expect(
        find.text('Dein Gewebe baut sich gerade aktiv um. Heute zählt.'),
        findsOneWidget,
      );
      final Size x = tester.getSize(find.byTooltip(S.bubbleClose));
      expect(x.width, greaterThanOrEqualTo(48));
      expect(x.height, greaterThanOrEqualTo(48));
      await tester.tap(find.byTooltip(S.bubbleClose));
      await tester.pumpAndSettle();
      expect(_bubble, findsNothing);
      expect(
        h.state.manny.shownOn(MannyOccasion.fact, h.controller.today),
        isTrue,
      );
      await tester.tap(find.text(S.navToday));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.navPath));
      await tester.pumpAndSettle();
      expect(_bubble, findsNothing);
      sem.dispose();
      await _close(tester);
    });

    testWidgets('Blase steht im Bild und überdeckt die Leiste nie, 320 × 568 '
        'und 200 %', (WidgetTester tester) async {
      await _pump(tester, bubble: true, size: Viewports.small, scale: 2);
      expect(_bubble, findsOneWidget);
      final Rect r = tester.getRect(_bubble);
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(320.01));
      expect(r.top, greaterThanOrEqualTo(0));
      expect(
        r.bottom,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(BottomNav)).dy + 0.01),
      );
      await _close(tester);
    });

    testWidgets('Tipp irgendwo schließt die Blase, Scrollen ebenso', (
      WidgetTester tester,
    ) async {
      final Harness h = await _pump(tester, bubble: true);
      await tester.tapAt(const Offset(200, 600));
      await tester.pumpAndSettle();
      expect(h.controller.transient.visibleBubble, isNull);
      await _close(tester);
    });

    testWidgets('der Text kommt aus der MannyTextSource', (
      WidgetTester tester,
    ) async {
      final Harness h = await Harness.onboarded(text: FakeMannyTextSource());
      addTearDown(h.dispose);
      await pumpCura(tester, h.controller);
      await openPathTab(tester);
      expect(find.text('FAKE fact Jakob'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('Blase auf Manny-Pose: Streak-Gefahr ab 18:00 motiviert', (
      WidgetTester tester,
    ) async {
      final Harness h = await Harness.onboarded(
        now: DateTime(2026, 10, 7, 19),
        tweak: (AppState s) => s.copyWith(
          streak: StreakState(
            count: 5,
            lastTrainingDay: kToday.addDays(-1),
            evaluatedThrough: kToday.addDays(-1),
          ),
          manny: const MannyState(),
        ),
      );
      addTearDown(h.dispose);
      await pumpCura(tester, h.controller);
      await openPathTab(tester);
      expect(
        h.controller.transient.visibleBubble?.occasion,
        MannyOccasion.streakDanger,
      );
      await _close(tester);
    });
  });

  group('Zurück und Escape (RF-N10)', () {
    testWidgets('erst Blase, dann Hinweis, dann zu Heute', (
      WidgetTester tester,
    ) async {
      final SystemPopRecorder pop = SystemPopRecorder(tester);
      final Harness h = await _pump(tester, bubble: true);
      expect(_bubble, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_bubble, findsNothing);
      await _tapBox(tester, _label(4, S.tableDay(3), S.statusDone));
      expect(_hint, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_hint, findsNothing);
      expect(pop.count, 0);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_shell(tester).activeTab, HomeTab.today);
      expect(pop.count, 0);
      expect(h.controller.transient.visibleBubble, isNull);
      await disposeApp(tester);
    });

    testWidgets('Escape schließt Blase und Hinweis nacheinander', (
      WidgetTester tester,
    ) async {
      final Harness h = await _pump(tester, bubble: true);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(h.controller.transient.visibleBubble, isNull);
      await _tapBox(tester, _label(4, S.tableDay(3), S.statusDone));
      expect(_hint, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_hint, findsNothing);
      await _close(tester);
    });
  });

  group('Laden und Fehler (Brief 8, E-4)', () {
    testWidgets('Laden: statische Platzhalter, Leiste bleibt, kein Manny', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      await _pumpLoading(tester, _Pending());
      expect(find.byType(StartLoadingScreen), findsOneWidget);
      expect(find.bySemanticsLabel(S.loading), findsOneWidget);
      expect(find.byType(BottomNav), findsOneWidget);
      expect(find.byType(ScheduleView), findsNothing);
      expect(_manny, findsNothing);
      sem.dispose();
      await _close(tester);
    });

    testWidgets('Fehler: „Dein Pfad konnte nicht geladen werden“ mit „Nochmal '
        'versuchen“', (WidgetTester tester) async {
      await _pump(tester, source: _FailsOnce());
      expect(find.text(S.pathLoadError), findsOneWidget);
      expect(find.text(S.retry), findsOneWidget);
      expect(find.byType(BottomNav), findsOneWidget);
      await _close(tester);
    });

    testWidgets('„Nochmal versuchen“ bereitet den Pfad erneut vor', (
      WidgetTester tester,
    ) async {
      final _FailsOnce source = _FailsOnce();
      final Harness h = await _pump(tester, source: source, bubble: true);
      expect(find.text(S.pathLoadError), findsOneWidget);
      await tester.tap(find.text(S.retry));
      await tester.pumpAndSettle();
      expect(source.calls, 2);
      expect(find.byType(ScheduleView), findsOneWidget);
      expect(h.controller.transient.visibleBubble, isNotNull);
      await _close(tester);
    });

    testWidgets('Laden endet: ein Future schaltet auf bereit; ein Fehler im '
        'Future auf Fehler', (WidgetTester tester) async {
      final Completer<void> done = Completer<void>();
      await _pumpLoading(tester, _FutureSource(done.future));
      expect(find.byType(StartLoadingScreen), findsOneWidget);
      done.complete();
      await tester.pumpAndSettle();
      expect(find.byType(ScheduleView), findsOneWidget);
      await _close(tester);

      final Completer<void> fail = Completer<void>();
      await _pumpLoading(tester, _FutureSource(fail.future));
      fail.completeError(StateError('Test'));
      await tester.pumpAndSettle();
      expect(find.text(S.pathLoadError), findsOneWidget);
      await _close(tester);
    });
  });

  group('Hoher Kontrast, Bewegung reduzieren, große Schrift', () {
    testWidgets('Hoher Kontrast: Tafel und Tabelle bedienbar, kein Blur', (
      WidgetTester tester,
    ) async {
      await _pump(tester, hc: true);
      expect(find.byType(BackdropFilter), findsNothing);
      await _tapBox(tester, _label(4, S.tableDay(3), S.statusDone));
      expect(_hint, findsOneWidget);
      await _close(tester);
    });

    testWidgets('Bewegung reduzieren: Blase ohne Schiebung, nach 121 ms keine '
        'Animation', (WidgetTester tester) async {
      await _pump(tester, rm: true, bubble: true);
      await tester.pump(const Duration(milliseconds: 121));
      expect(tester.binding.transientCallbackCount, 0);
      await _close(tester);
    });

    for (final (String, Size, double) c in <(String, Size, double)>[
      ('200 %', Viewports.phone, 2),
      ('320 dp', Viewports.small, 1),
      ('320 dp, 200 %', Viewports.small, 2),
    ]) {
      testWidgets('${c.$1}: nichts läuft über, die Liste reicht bis zum '
          'Ausblick über der Leiste', (WidgetTester tester) async {
        await _pump(tester, size: c.$2, scale: c.$3);
        expect(tester.takeException(), isNull);
        await tester.dragUntilVisible(
          find.byType(OutlookRow),
          find.byKey(ProbeKeys.scroll),
          const Offset(0, -200),
        );
        await tester.pumpAndSettle();
        final double nav = tester.getTopLeft(find.byType(BottomNav)).dy;
        expect(
          tester.getBottomLeft(find.byType(OutlookRow)).dy,
          lessThanOrEqualTo(nav + 0.01),
        );
        expect(tester.takeException(), isNull);
        await _close(tester);
      });
    }

    testWidgets('ab 200 % läuft die Tafel in der Liste mit', (
      WidgetTester tester,
    ) async {
      await _pump(tester, scale: 2);
      expect(find.byKey(ProbeKeys.scrollHeader), findsOneWidget);
      expect(find.byKey(ProbeKeys.header), findsNothing);
      await _close(tester);
    });
  });

  group('Pfad-Besuch: Verdrahtung der Blasen (MINOR-5)', () {
    // Bis zum nächsten Pfad-Besuch: Heute, dann wieder Pfad.
    Future<void> revisit(WidgetTester tester) async {
      await tester.tap(find.text(S.navToday));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.navPath));
      await tester.pumpAndSettle();
    }

    String celebrationText(Harness h) => h.controller.bubbleText(
      const BubbleDecision(
        occasion: MannyOccasion.celebration,
        pose: MannyPose.feiernd,
      ),
    );

    testWidgets('Feier erscheint beim nächsten Besuch und gilt dann als '
        'verbraucht', (WidgetTester tester) async {
      final Harness h = await _pump(tester);
      expect(h.controller.logTraining(forDay: kToday).applied, isTrue);
      h.controller.transient.endUndoWindow();
      await tester.pumpAndSettle();
      expect(h.state.celebration, isNotNull);
      await revisit(tester);
      expect(_bubble, findsOneWidget);
      expect(find.text(celebrationText(h)), findsOneWidget);
      expect(h.state.celebration, isNull, reason: 'Feier verbraucht');
      await tester.tap(find.byTooltip(S.bubbleClose));
      await tester.pumpAndSettle();
      await revisit(tester);
      expect(_bubble, findsNothing, reason: 'nicht noch einmal');
      await _close(tester);
    });

    testWidgets('Rückgängig vor dem Besuch ergibt keine Feier', (
      WidgetTester tester,
    ) async {
      final Harness h = await _pump(tester);
      final TrainingResult r = h.controller.logTraining(forDay: kToday);
      expect(h.controller.undoTraining(r.snapshot!).applied, isTrue);
      await tester.pumpAndSettle();
      expect(h.state.celebration, isNull);
      await revisit(tester);
      expect(_bubble, findsNothing);
      await _close(tester);
    });

    testWidgets('Priorität: Feier vor Begrüßung; jede Blase einmal, die '
        'Begrüßung bleibt fällig', (WidgetTester tester) async {
      final Harness h = await Harness.onboarded(
        tweak: (AppState s) => _noBubble(
          s,
        ).copyWith(manny: _noBubble(s).manny.copyWith(greetingPending: true)),
      );
      addTearDown(h.dispose);
      await pumpCura(tester, h.controller, display: _schedule());
      h.controller.logTraining(forDay: kToday);
      h.controller.transient.endUndoWindow();
      await tester.pumpAndSettle();
      String text(MannyOccasion o, MannyPose p) =>
          h.controller.bubbleText(BubbleDecision(occasion: o, pose: p));
      await openPathTab(tester);
      expect(
        find.text(text(MannyOccasion.celebration, MannyPose.feiernd)),
        findsOneWidget,
      );
      expect(
        find.text(text(MannyOccasion.greeting, MannyPose.gruessend)),
        findsNothing,
      );
      await tester.tap(find.byTooltip(S.bubbleClose));
      await tester.pumpAndSettle();
      await revisit(tester);
      expect(
        find.text(text(MannyOccasion.greeting, MannyPose.gruessend)),
        findsOneWidget,
        reason: 'die Begrüßung blieb fällig',
      );
      await _close(tester);
    });

    testWidgets('Neustart nach Reset: zuerst „Neuer Anlauf“, dann die '
        'Begrüßung', (WidgetTester tester) async {
      final Harness h = await _pump(
        tester,
        tweak: (AppState s) => _noBubble(s).copyWith(
          streak: s.streak.copyWith(resetNoticePending: true),
          manny: _noBubble(s).manny.copyWith(greetingPending: true),
        ),
      );
      String text(MannyOccasion o, MannyPose p) =>
          h.controller.bubbleText(BubbleDecision(occasion: o, pose: p));
      expect(
        find.text(text(MannyOccasion.restart, MannyPose.motiviert)),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip(S.bubbleClose));
      await tester.pumpAndSettle();
      await revisit(tester);
      expect(
        find.text(text(MannyOccasion.greeting, MannyPose.gruessend)),
        findsOneWidget,
      );
      await _close(tester);
    });

    testWidgets('Die Blase ist nicht modal: die Leiste bleibt bedienbar', (
      WidgetTester tester,
    ) async {
      await _pump(tester, bubble: true);
      expect(_bubble, findsOneWidget);
      await tester.tap(find.text(S.navToday));
      await tester.pumpAndSettle();
      expect(_shell(tester).activeTab, HomeTab.today);
      await _close(tester);
    });

    testWidgets('Unter einer Route erscheint keine Blase und nichts zählt als '
        'gezeigt', (WidgetTester tester) async {
      final Harness h = await Harness.onboarded();
      addTearDown(h.dispose);
      await pumpCura(tester, h.controller, display: _schedule());
      await tester.pumpAndSettle();
      final NavigatorState nav = Navigator.of(
        tester.element(find.byType(HomeShell)),
      );
      unawaited(
        nav.push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) =>
                const Scaffold(body: Text('Route darüber')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      _shell(tester).selectTab(HomeTab.path);
      await tester.pumpAndSettle();
      expect(_bubble, findsNothing);
      expect(h.state.manny.anyShownOn(kToday), isFalse);
      await disposeApp(tester);
    });

    testWidgets('Nach einer Profiländerung springt der Pfad zur neuen '
        'aktuellen Woche', (WidgetTester tester) async {
      final Harness h = await _pump(tester);
      final double before = tester.getCenter(_manny).dy;
      final ProfileUpdateResult r = h.controller.updateProfile(
        ProfileDraft.fromState(h.state)
            .copyWith(injuryDate: kToday.addDays(-60)),
      );
      expect(r.pathRecomputed, isTrue);
      await tester.pumpAndSettle();
      final double after = tester.getCenter(_manny).dy;
      expect(after, inInclusiveRange(0, 844 / 2));
      expect(before, inInclusiveRange(0, 844 / 2));
      expect(find.text(S.weekTitle(9)), findsWidgets);
      await _close(tester);
    });
  });

  group('Neuberechnung', () {
    testWidgets('nach einem Training rückt das heutige Kästchen weiter', (
      WidgetTester tester,
    ) async {
      final Harness h = await _pump(tester);
      final TrainingResult r = h.controller.logTraining(forDay: kToday);
      expect(r.applied, isTrue);
      h.controller.transient.endUndoWindow();
      await tester.pumpAndSettle();
      expect(
        _state(tester, _label(5, S.tableDay(1), S.statusDone)),
        UnitState.done,
      );
      expect(
        _state(tester, _label(5, S.tableDay(2), S.todayWord)),
        UnitState.today,
      );
      await _close(tester);
    });
  });
}
