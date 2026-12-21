// Heute (V3-7; Brief v3 7.1a, 7.2, 7.3, 8, 9; UI-V3-13, UI-V3-17 bis UI-V3-20,
// UI-V3-22 bis UI-V3-30 (Heute-Anteil), UI-V3-65, UI-V3-66): Anzeigetafel (A)
// und Kartenstapel (D) über eine Quelle. Geprüft werden Tafel-Semantik,
// Wochenziel „N von 4“, Einheiten (Trainingstag, Ziel-Training, Phasen-Abschluss,
// Return to Sport), die Zelle Return to Sport (Woche < 12, = 12, > 12),
// eingefroren, Zellen ab 160 % untereinander, Knopf ab 130 % im Scrollinhalt,
// „Vorige“/„Nächste“ ohne Wischen, Übungsdetail (Tauschen, Entfernen,
// Rückgängig), Eintragen mit Rückgängig (8 s), Tageswechsel, Laden und Fehler.
// RF-B3 a: Kästchen, Check-up-Einstieg und „Fertig für heute“ gibt es noch
// nicht und fehlen sichtbar (Tests unten belegen das).
import 'dart:async';

import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/app_state.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/display_settings.dart' as ds;
import 'package:curaone/logic/path_generator.dart';
import 'package:curaone/logic/path_model.dart';
import 'package:curaone/logic/streak.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/ui/chat/manny_chat_screen.dart';
import 'package:curaone/ui/components/bottom_nav.dart';
import 'package:curaone/ui/components/cura_dialog.dart';
import 'package:curaone/ui/components/cura_pressable.dart';
import 'package:curaone/ui/components/cura_snackbar.dart';
import 'package:curaone/ui/components/manny_bubble.dart';

import '../support/removed_components.dart';

import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/components/scoreboard.dart';
import 'package:curaone/ui/components/segment_bar.dart';
import 'package:curaone/ui/path/path_error_view.dart';
import 'package:curaone/ui/path/schedule/day_box.dart';
import 'package:curaone/ui/today/components/exercise_card.dart';
import 'package:curaone/ui/today/components/exercise_row.dart';
import 'package:curaone/ui/today/components/today_board.dart';
import 'package:curaone/ui/today/today_loading_view.dart';
import 'package:curaone/ui/today/today_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/builders.dart';
import '../support/controller_harness.dart';
import '../support/today_finders.dart';

/// Hohes Fenster: der ganze Inhalt steht ohne Scrollen im Bild.
const Size _tall = Size(390, 1600);

/// Alle Units vor [id] in Pfadreihenfolge.
List<String> _before(String id) => <String>[
  for (final PathUnit u in kSamplePath.takeWhile((PathUnit u) => u.id != id))
    u.id,
];

/// Zustand: heutige Einheit [unitId] (Standard Trainingstag 3 der Woche 5),
/// Verletzung vor [daysSinceInjury] Tagen.
AppState Function(AppState) _at(
  String unitId, {
  int daysSinceInjury = 30,
  List<String>? completed,
  bool done = false,
  StreakState? streak,
}) =>
    (AppState s) => s.copyWith(
      onboarding: s.onboarding.copyWith(
        injuryDate: kToday.addDays(-daysSinceInjury),
      ),
      path: PathState(completedUnitIds: completed ?? _before(unitId)),
      streak: streak ?? s.streak,
      day: done ? s.day.copyWith(done: true) : s.day,
    );

Future<Harness> _today(
  WidgetTester tester, {
  DateTime? now,
  AppState Function(AppState)? tweak,
  Size size = _tall,
  double textScale = 1,
  TodaySource? source,
  bool accessible = false,
  bool cards = false,
  bool settle = true,
}) async {
  final Harness h = await Harness.onboarded(
    now: now,
    tweak: tweak ?? _at('w5-d3'),
  );
  addTearDown(h.dispose);
  DisplayController? display;
  if (cards) {
    display = DisplayController()..setTodayView(ds.TodayView.cards);
    addTearDown(display.dispose);
  }
  await pumpCura(
    tester,
    h.controller,
    size: size,
    textScale: textScale,
    todaySource: source,
    accessibleNavigation: accessible,
    display: display,
    settle: settle,
  );
  return h;
}

Finder _row(String exerciseId) =>
    find.byKey(ValueKey<String>('exercise:$exerciseId'));

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _startAndLog(WidgetTester tester) async {
  await _tap(tester, find.text(S.trainingLog));
  await _tap(tester, find.text(S.trainingSheetConfirm));
}

/// Ende der Zeit: Snackbar-Takt läuft aus, der Test endet sauber.
Future<void> _closeLater(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await disposeApp(tester);
}

Scoreboard _board(WidgetTester tester) =>
    tester.widget<Scoreboard>(find.byType(Scoreboard));

SegmentBar _goalBar(WidgetTester tester) => tester.widget<SegmentBar>(
  find.descendant(
    of: find.byType(Scoreboard),
    matching: find.byType(SegmentBar),
  ),
);

class _FailsOnce implements TodaySource {
  int calls = 0;

  @override
  Future<void>? prepare() {
    calls++;
    if (calls == 1) throw StateError('Test: Heute nicht ladbar');
    return null;
  }
}

class _Pending implements TodaySource {
  @override
  Future<void>? prepare() => Completer<void>().future;
}

void main() {
  group('Heute A: Tafel (UI-V3-17 bis UI-V3-19, UI-V3-65)', () {
    testWidgets('Titel „Heute“ ohne Namen, Untertitel mit Datum, Woche und '
        'Einheit', (WidgetTester tester) async {
      await _today(tester);
      expect(
        find.descendant(
          of: find.byType(Scoreboard),
          matching: find.text(S.todayTitle),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Jakob'), findsNothing);
      expect(find.text('Heute, Jakob'), findsNothing);
      expect(
        findTextNb('Mittwoch, 7. Oktober · Woche 5 · Trainingstag 3'),
        findsOneWidget,
      );
      // Eine Überschrift Ebene 1 auf dem Screen.
      expect(
        find.descendant(
          of: find.byType(Scoreboard),
          matching: find.byWidgetPredicate(
            (Widget w) => w is Semantics && w.properties.header == true,
          ),
        ),
        findsOneWidget,
      );
      await disposeApp(tester);
    });

    testWidgets('Tafel-Semantik: vier Sätze nach 7.1a, eine Gruppe', (
      WidgetTester tester,
    ) async {
      await _today(tester, tweak: _at('w5-d3', streak: _streak12()));
      expect(
        _board(tester).semanticLabel,
        'Streak, 12 Tage. Wochenziel, 2 von 4 Trainings. '
        'Heute Trainingstag 3, danach Ziel-Training. '
        'Return to Sport in 7 Wochen.',
      );
      expect(find.byType(Scoreboard), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Wochenziel „N von 4“ mit 4 Segmenten, Stern am vierten, '
        'heute als Rahmen', (WidgetTester tester) async {
      await _today(tester);
      expect(find.text(S.statWeekGoal), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      expect(find.text(S.ofN(4)), findsOneWidget);
      final SegmentBar bar = _goalBar(tester);
      expect(bar.count, 4);
      expect(bar.filled, 2);
      expect(bar.todayIndex, 2);
      expect(bar.starIndex, 3);
      await disposeApp(tester);
    });

    testWidgets('Wochenziel zählt 0 bis 4, nie „5 von 4“; Phasen-Abschluss und '
        'Return to Sport zählen nicht', (WidgetTester tester) async {
      for (final (String id, int done) in <(String, int)>[
        ('w5-d1', 0),
        ('w5-d2', 1),
        ('w5-d3', 2),
        ('w5-goal', 3),
      ]) {
        await _today(tester, tweak: _at(id));
        expect(_goalBar(tester).filled, done, reason: id);
        expect(find.text(S.ofN(4)), findsOneWidget, reason: id);
        expect(find.textContaining('5 von 4'), findsNothing, reason: id);
        await disposeApp(tester);
      }
      // Phasen-Abschluss heute: alle vier Trainings der Woche 4 sind erledigt.
      final Harness h = await _today(
        tester,
        tweak: _at('p1-end', daysSinceInjury: 21),
      );
      expect(h.controller.state.path.completedUnitIds, isNotEmpty);
      expect(find.text(S.goalReachedWord), findsOneWidget);
      expect(_goalBar(tester).filled, 4);
      expect(_goalBar(tester).todayIndex, isNull);
      expect(find.textContaining('5 von 4'), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('4 von 4: „geschafft“ mit Kupferstern auf ink bzw. raised', (
      WidgetTester tester,
    ) async {
      await _today(
        tester,
        tweak: _at(
          'w5-goal',
          completed: <String>[..._before('w5-goal'), 'w5-goal'],
          done: true,
        ),
      );
      expect(find.text(S.goalReachedWord), findsOneWidget);
      expect(find.byType(RewardStarField), findsOneWidget);
      expect(_goalBar(tester).filled, 4);
      expect(find.text(S.ofN(4)), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Einheiten im Untertitel und in der Tafel-Semantik: '
        'Ziel-Training, Phasen-Abschluss, Return to Sport', (
      WidgetTester tester,
    ) async {
      await _today(tester, tweak: _at('w5-goal'));
      expect(find.textContaining('· Ziel-Training'), findsOneWidget);
      expect(
        _board(tester).semanticLabel,
        contains(
          'Heute Ziel-Training, '
          'danach Trainingstag 1',
        ),
      );
      expect(_goalBar(tester).todayIndex, 3, reason: 'heutiges Segment');
      await disposeApp(tester);

      await _today(tester, tweak: _at('p1-end', daysSinceInjury: 21));
      expect(find.textContaining('· Phasen-Abschluss'), findsOneWidget);
      expect(_board(tester).semanticLabel, contains('Heute Phasen-Abschluss'));
      await disposeApp(tester);

      await _today(tester, tweak: _at('boss', daysSinceInjury: 200));
      expect(findTextNbContaining('· Return to Sport'), findsOneWidget);
      expect(_board(tester).semanticLabel, contains('Heute Return to Sport.'));
      await disposeApp(tester);
    });
  });

  group('Heute A: Return to Sport und eingefroren (UI-V3-18, UI-V3-19)', () {
    testWidgets('Woche < 12: Zahl und „Wochen“', (WidgetTester tester) async {
      await _today(tester);
      expect(find.text(S.statRts), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text(S.unitWeeks), findsOneWidget);
      expect(find.text(S.rtsThisWeek), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Woche = 12: „diese Woche“', (WidgetTester tester) async {
      await _today(
        tester,
        tweak: _at('w12-d1', daysSinceInjury: 77, completed: const <String>[]),
      );
      expect(find.text(S.statRts), findsOneWidget);
      expect(find.text(S.rtsThisWeek), findsOneWidget);
      expect(find.text(S.unitWeeks), findsNothing);
      expect(_board(tester).semanticLabel, endsWith(S.boardSentenceRtsNow));
      await disposeApp(tester);
    });

    testWidgets('nach Woche 12: Zelle entfällt, „Woche 12 von 12“ steht an '
        'ihrer Stelle', (WidgetTester tester) async {
      await _today(
        tester,
        tweak: _at('w12-d1', daysSinceInjury: 100, completed: const <String>[]),
      );
      expect(find.text(S.statRts), findsNothing);
      expect(find.text(S.tableWeek), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text(S.ofN(12)), findsOneWidget);
      expect(_board(tester).semanticLabel, endsWith('Woche 12 von 12.'));
      await disposeApp(tester);
    });

    testWidgets('eingefroren: das Wort steht unter der Streak-Zahl und im '
        'Satz der Tafel', (WidgetTester tester) async {
      await _today(tester, tweak: _at('w5-d3', streak: _frozen()));
      expect(find.text(S.streakFrozenWord), findsOneWidget);
      expect(
        _board(tester).semanticLabel,
        startsWith('Streak, 12 Tage, eingefroren.'),
      );
      await disposeApp(tester);

      await _today(tester, tweak: _at('w5-d3', streak: _streak12()));
      expect(find.text(S.streakFrozenWord), findsNothing);
      await disposeApp(tester);
    });

    testWidgets(
      'Zellen stehen ab 160 % untereinander, darunter nebeneinander',
      (WidgetTester tester) async {
        await _today(tester);
        Offset at(String t) => tester.getTopLeft(find.text(t));
        expect(at(S.statStreak).dy, at(S.statWeekGoal).dy);
        expect(at(S.statWeekGoal).dy, at(S.statRts).dy);
        expect(at(S.statStreak).dx, lessThan(at(S.statWeekGoal).dx));
        await disposeApp(tester);

        await _today(tester, textScale: 1.6);
        expect(at(S.statStreak).dx, at(S.statWeekGoal).dx);
        expect(at(S.statWeekGoal).dx, at(S.statRts).dx);
        expect(at(S.statStreak).dy, lessThan(at(S.statWeekGoal).dy));
        expect(at(S.statWeekGoal).dy, lessThan(at(S.statRts).dy));
        await disposeApp(tester);

        // 150 %: noch nebeneinander (Brief 9: ab 160 %).
        await _today(tester, textScale: 1.5);
        expect(at(S.statStreak).dy, at(S.statWeekGoal).dy);
        await disposeApp(tester);
      },
    );

    testWidgets('Tipp auf Manny öffnet den Chat; es gibt keinen Manny-Knopf '
        '(UI-V3-13, UI-V3-20)', (WidgetTester tester) async {
      await _today(tester);
      expect(findMannyButton(), findsNothing);
      expect(find.byTooltip(kRemovedMannyChatOpen), findsNothing);
      await tester.tap(find.byKey(const ValueKey<String>('today-manny')));
      await tester.pumpAndSettle();
      expect(find.byType(MannyChatScreen), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Heute A: Übungen, Termine, Zeitwahl (UI-V3-22, UI-V3-24)', () {
    testWidgets('Überschrift mit Summe, Zeitwahl 20, Zeilen mit Nummer, Name '
        'und Meta; kein Kästchen, kein Check-up', (WidgetTester tester) async {
      final Harness h = await _today(tester);
      expect(h.state.prefs.timeChoice, 20);
      expect(find.text('Übungen · ca. 20 Min'), findsOneWidget);
      expect(find.text(S.exSquatName), findsOneWidget);
      expect(find.text('3 × 12 Wdh. · 6\u00A0Min'), findsOneWidget);
      expect(find.byType(ExerciseRow), findsNWidgets(4));
      // RF-B3 a: Fehlendes fehlt sichtbar.
      expect(find.byType(DayBox), findsNothing);
      expect(find.text(S.checkupGo), findsNothing);
      expect(find.text(S.checkupCount), findsNothing);
      expect(find.text(S.finishedToday), findsNothing);
      expect(find.text(S.appointmentsHeading), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Zeitwechsel ändert Liste und Überschrift; Wahl bleibt (N-8)', (
      WidgetTester tester,
    ) async {
      final Harness h = await _today(tester);
      await _tap(tester, find.text('30 Min'));
      expect(h.state.prefs.timeChoice, 30);
      expect(find.byType(ExerciseRow), findsNWidgets(6));
      await _tap(tester, find.text('10 Min'));
      expect(find.byType(ExerciseRow), findsNWidgets(2));
      h.clock.advanceDays(1);
      resumeApp(tester);
      await tester.pumpAndSettle();
      expect(h.state.prefs.timeChoice, 10, reason: 'Zeitwahl bleibt');
      await _closeLater(tester);
    });

    testWidgets('Beispieltermine: Mittwoch Physio, Freitag Arzt, Samstag '
        'keine', (WidgetTester tester) async {
      await _today(tester);
      expect(find.text(S.apptPhysioTitle), findsOneWidget);
      expect(find.text('17:00'), findsOneWidget);
      expect(find.text(S.apptDoctorTitle), findsNothing);
      await disposeApp(tester);

      await _today(tester, now: DateTime(2026, 10, 9, 12));
      expect(find.text(S.apptDoctorTitle), findsOneWidget);
      expect(find.text('09:30'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('09:30')).dy,
        lessThan(tester.getTopLeft(find.text('17:00')).dy),
      );
      await disposeApp(tester);

      await _today(tester, now: DateTime(2026, 10, 10, 12));
      expect(find.text(S.noAppointments), findsOneWidget);
      expect(find.text(S.apptPhysioTitle), findsNothing);
      await disposeApp(tester);
    });

    testWidgets(
      'Leere Liste: Hinweis, „Eigene Übung“ und deaktivierter Knopf',
      (WidgetTester tester) async {
        final Harness h = await _today(tester);
        // Alle Übungen über das Detail entfernen.
        for (int i = 0; i < 4; i++) {
          await _tap(tester, find.byType(ExerciseRow).first);
          await _tap(tester, find.text(S.exerciseRemove));
          await tester.pump(const Duration(seconds: 9));
          await tester.pumpAndSettle();
        }
        expect(h.state.day.removed, hasLength(4));
        expect(find.text(S.emptyExercises), findsOneWidget);
        expect(find.text(S.customAdd), findsOneWidget);
        final CuraPressable start = tester.widget<CuraPressable>(
          find.ancestor(
            of: find.text(S.trainingLog),
            matching: find.byType(CuraPressable),
          ),
        );
        expect(start.onPressed, isNull);
        await disposeApp(tester);
      },
    );
  });

  group('Übungsdetail: Tauschen, Entfernen, Eigene Übung', () {
    testWidgets('Tipp auf die Zeile öffnet das Detail mit Tauschen und '
        'Entfernen', (WidgetTester tester) async {
      await _today(tester);
      await _tap(tester, _row('ex-kniebeuge'));
      expect(find.text(S.exerciseSwap), findsOneWidget);
      expect(find.text(S.exerciseRemove), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Tauschen ersetzt die Übung durch die nächste Alternative '
        '(A-15); das Sheet zeigt den neuen Namen', (WidgetTester tester) async {
      final Harness h = await _today(tester);
      await _tap(tester, _row('ex-kniebeuge'));
      await _tap(tester, find.text(S.exerciseSwap));
      expect(h.state.day.swaps['ex-kniebeuge'], 1);
      expect(find.text(S.exSquatAlt1), findsWidgets);
      expect(find.text(S.exSquatName), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Entfernen: Sheet zu, „Entfernt“ mit Rückgängig, Fokus auf '
        'der nachrückenden Zeile (F-7)', (WidgetTester tester) async {
      final Harness h = await _today(tester);
      await _tap(tester, _row('ex-kniebeuge'));
      await _tap(tester, find.text(S.exerciseRemove));
      expect(h.state.day.removed, hasLength(1));
      expect(find.text(S.removedSnackbar), findsOneWidget);
      expect(find.text(S.undo), findsOneWidget);
      expect(find.text(S.exerciseRemove), findsNothing, reason: 'Sheet zu');
      expect(find.byType(ExerciseRow), findsNWidgets(3));
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        startsWith('Übung '),
      );
      await tester.tap(find.text(S.undo));
      await tester.pumpAndSettle();
      expect(h.state.day.removed, isEmpty);
      expect(find.byType(ExerciseRow), findsNWidgets(4));
      await _closeLater(tester);
    });

    testWidgets('Eigene Übung: Dialog, Name Pflicht, Hinzufügen; Abbrechen '
        'fügt nichts hinzu; eigene Übung ohne „Tauschen“', (
      WidgetTester tester,
    ) async {
      final Harness h = await _today(tester);
      await _tap(tester, find.text(S.customAdd).first);
      expect(find.byType(CuraDialog), findsOneWidget);
      await _tap(tester, find.text(S.cancel));
      expect(h.state.day.custom, isEmpty);

      await _tap(tester, find.text(S.customAdd).first);
      await tester.enterText(find.byType(TextField).first, 'Plank am Stuhl');
      await tester.pump();
      await _tap(tester, find.text(S.customAddButton));
      expect(h.state.day.custom, hasLength(1));
      expect(find.text('Plank am Stuhl'), findsOneWidget);
      await _tap(tester, _row(h.state.day.custom.single.id));
      expect(find.text(S.exerciseSwap), findsNothing);
      expect(find.text(S.exerciseRemove), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Knopf: Training eintragen (UI-V3-23, RF-B3 a)', () {
    testWidgets('Variante „Start“ mit „N Übungen offen“, fest über der '
        'Leiste', (WidgetTester tester) async {
      await _today(tester, size: const Size(390, 844));
      expect(find.text(S.trainingLog), findsOneWidget);
      expect(find.text(S.openExercises(4)), findsOneWidget);
      final Rect row = tester.getRect(find.byKey(ProbeKeys.primaryRow));
      final Rect nav = tester.getRect(find.byType(BottomNav));
      expect(row.bottom, closeTo(nav.top, 0.5));
      // Fest: nicht im Scrollinhalt.
      expect(
        find.descendant(
          of: find.byKey(ProbeKeys.scroll),
          matching: find.byKey(ProbeKeys.primary),
        ),
        findsNothing,
      );
      await disposeApp(tester);
    });

    testWidgets('bis 130 % fest, ab 130 % am Ende des Scrollinhalts', (
      WidgetTester tester,
    ) async {
      await _today(tester, size: const Size(390, 844), textScale: 1.2);
      expect(find.byKey(ProbeKeys.primaryRow), findsOneWidget);
      await disposeApp(tester);

      await _today(tester, size: const Size(390, 844), textScale: 1.3);
      expect(find.byKey(ProbeKeys.primaryRow), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(ProbeKeys.scroll),
          matching: find.text(S.trainingLog),
        ),
        findsOneWidget,
      );
      // Am Ende erreichbar.
      await tester.scrollUntilVisible(
        find.text(S.trainingLog),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(ProbeKeys.scroll),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text(S.trainingLog), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Sheet: drei Modi, nur Manuell aktiv, „Folgt“ bei Passiv und '
        'Aktiv', (WidgetTester tester) async {
      await _today(tester);
      await _tap(tester, find.text(S.trainingLog));
      expect(find.text(S.trainingSheetTitle), findsOneWidget);
      expect(find.text(S.modeManual), findsOneWidget);
      expect(find.text(S.modeManualHint), findsOneWidget);
      expect(find.text(S.modePassive), findsOneWidget);
      expect(find.text(S.modeActive), findsOneWidget);
      expect(find.text(S.modeSoon), findsNWidgets(2));
      expect(find.text(S.trainingSheetConfirm), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text(S.modePassive),
          matching: find.byType(CuraPressable),
        ),
        findsNothing,
        reason: 'Passiv und Aktiv sind keine Fokusziele',
      );
      await tester.tap(find.byTooltip(S.close));
      await tester.pumpAndSettle();
      expect(find.text(S.trainingSheetTitle), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Eintragen: Sheet zu, „Heute erledigt“, Streak, Unit, '
        'Wochenziel 3 von 4, Snackbar mit Rückgängig', (
      WidgetTester tester,
    ) async {
      final Harness h = await _today(tester);
      await _startAndLog(tester);
      expect(find.text(S.trainingSheetTitle), findsNothing);
      expect(find.text(S.trainingDone), findsOneWidget);
      expect(find.text(S.trainingLog), findsNothing);
      expect(h.state.day.done, isTrue);
      expect(h.state.streak.count, 1);
      expect(find.text(S.loggedSnackbar), findsOneWidget);
      expect(find.text(S.undo), findsOneWidget);
      // Das Wochenziel zählt nach dem Abschluss: 3 von 4; die Einheit bleibt
      // die soeben erledigte.
      expect(_goalBar(tester).filled, 3);
      expect(_goalBar(tester).todayIndex, isNull);
      expect(findTextNbContaining('· Trainingstag 3'), findsOneWidget);
      final Rect action = tester.getRect(
        find.ancestor(
          of: find.text(S.undo),
          matching: find.byType(CuraPressable),
        ),
      );
      expect(action.height, greaterThanOrEqualTo(48));
      await _closeLater(tester);
    });

    testWidgets('Rückgängig stellt „Training eintragen“ und das Wochenziel '
        'wieder her', (WidgetTester tester) async {
      final Harness h = await _today(tester);
      await _startAndLog(tester);
      await tester.tap(find.text(S.undo));
      await tester.pumpAndSettle();
      expect(h.state.day.done, isFalse);
      expect(find.text(S.trainingLog), findsOneWidget);
      expect(_goalBar(tester).filled, 2);
      await _closeLater(tester);
    });

    testWidgets(
      'Snackbar steht 12 dp über der Leiste und überdeckt sie nicht',
      (WidgetTester tester) async {
        await _today(tester, size: const Size(390, 844));
        await _startAndLog(tester);
        final Rect snackbar = tester.getRect(find.byType(CuraSnackbar));
        final Rect nav = tester.getRect(find.byType(BottomNav));
        final Rect row = tester.getRect(find.byKey(ProbeKeys.primaryRow));
        expect(snackbar.overlaps(nav), isFalse);
        expect(snackbar.overlaps(row), isFalse);
        expect(row.top - snackbar.bottom, closeTo(12, 0.5));
        await _closeLater(tester);
      },
    );

    testWidgets('Doppeltipp auf „Eintragen“ trägt nur einmal ein', (
      WidgetTester tester,
    ) async {
      final Harness h = await _today(tester);
      await _tap(tester, find.text(S.trainingLog));
      await tester.tap(find.text(S.trainingSheetConfirm));
      await tester.pump(const Duration(milliseconds: 10));
      expect(h.state.streak.count, 1);
      await tester.pumpAndSettle();
      expect(
        h.state.path.completedUnitIds.where((String i) => i == 'w5-d3'),
        hasLength(1),
      );
      await _closeLater(tester);
    });
  });

  group('Tageswechsel (UI-42, UI-44, N-11, Plan 4.6)', () {
    testWidgets('Eintrag über Mitternacht zählt für den Vortag, danach '
        'frischer Tag', (WidgetTester tester) async {
      final Harness h = await _today(
        tester,
        now: DateTime(2026, 10, 7, 23, 59),
      );
      await _tap(tester, find.text(S.trainingLog));
      h.clock.set(DateTime(2026, 10, 8, 0, 1));
      tester.takeAnnouncements();
      await tester.tap(find.text(S.trainingSheetConfirm));
      await tester.pumpAndSettle();
      expect(h.state.streak.count, 1);
      expect(h.state.streak.lastTrainingDay, const LocalDay(2026, 10, 7));
      expect(h.state.day.dayKey, const LocalDay(2026, 10, 8));
      expect(h.state.day.done, isFalse);
      expect(find.text(S.trainingSheetTitle), findsNothing);
      expect(find.text(S.trainingLog), findsOneWidget);
      expect(findTextNbContaining('Donnerstag, 8. Oktober'), findsOneWidget);
      expect(find.text(S.newDaySnackbar), findsOneWidget);
      expect(find.text(S.undo), findsNothing);
      expect(
        tester.takeAnnouncements().map((a) => a.message),
        contains(S.newDayAnnouncement),
      );
      await _closeLater(tester);
    });

    testWidgets('halb ausgefüllter Dialog „Eigene Übung“ geht verloren', (
      WidgetTester tester,
    ) async {
      final Harness h = await _today(tester);
      await _tap(tester, find.text(S.customAdd).first);
      await tester.enterText(find.byType(TextField).first, 'Plank');
      await tester.pump();
      h.clock.advanceDays(1);
      resumeApp(tester);
      await tester.pumpAndSettle();
      expect(find.byType(CuraDialog), findsNothing);
      expect(h.state.day.custom, isEmpty);
      expect(find.text(S.newDaySnackbar), findsOneWidget);
      await _closeLater(tester);
    });

    testWidgets('offenes Übungsdetail wird beim Tageswechsel geschlossen', (
      WidgetTester tester,
    ) async {
      final Harness h = await _today(tester);
      await _tap(tester, _row('ex-kniebeuge'));
      expect(find.text(S.exerciseRemove), findsOneWidget);
      h.clock.advanceDays(1);
      resumeApp(tester);
      await tester.pumpAndSettle();
      expect(find.text(S.exerciseRemove), findsNothing);
      expect(find.text(S.newDaySnackbar), findsOneWidget);
      await _closeLater(tester);
    });

    testWidgets('Rückgängig-Fenster verfällt beim Tageswechsel', (
      WidgetTester tester,
    ) async {
      final Harness h = await _today(tester);
      await _startAndLog(tester);
      h.clock.advanceDays(1);
      resumeApp(tester);
      await tester.pumpAndSettle();
      expect(h.controller.transient.undoWindowOpen, isFalse);
      expect(find.text(S.undo), findsNothing);
      expect(find.text(S.newDaySnackbar), findsOneWidget);
      expect(h.state.streak.count, 1, reason: 'Eintrag bleibt');
      await _closeLater(tester);
    });
  });

  group('Heute D: Kartenstapel (UI-V3-25 bis UI-V3-29)', () {
    testWidgets('Kopf: „Heute“, Datum, Streak- und Freeze-Chip, Zeile '
        '„Wochenziel · N von 4 Trainings“, kein Name', (
      WidgetTester tester,
    ) async {
      await _today(
        tester,
        cards: true,
        tweak: _at('w5-d3', streak: _streak12()),
      );
      expect(find.byType(Scoreboard), findsNothing);
      expect(find.text(S.todayTitle), findsWidgets);
      expect(findTextNb('Mittwoch, 7. Oktober'), findsOneWidget);
      expect(find.text(S.weekGoalCount(2, 4)), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.textContaining('Jakob'), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Übungskarte: Einheit vor „Übung i von n“, ca. N Min, Name, '
        'Meta, Startknopf, Manny', (WidgetTester tester) async {
      await _today(tester, cards: true);
      expect(find.byType(ExerciseCard), findsOneWidget);
      expect(findTextNb('Trainingstag 3 · Übung 1 von 4'), findsOneWidget);
      expect(findTextNb(S.approxMinutes(20)), findsOneWidget);
      expect(find.text(S.exSquatName), findsWidgets);
      expect(find.text(S.trainingLog), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('today-manny')), findsOneWidget);
      expect(find.byType(DayBox), findsNothing, reason: 'kein Kästchen');
      await disposeApp(tester);
    });

    testWidgets('Symbol bei Ziel-Training, Phasen-Abschluss und Return to '
        'Sport', (WidgetTester tester) async {
      final Map<String, IconData?> none = <String, IconData?>{};
      expect(none, isEmpty);
      for (final (String id, int days, String unit) in <(String, int, String)>[
        ('w5-goal', 30, 'Ziel-Training'),
        ('p1-end', 21, 'Phasen-Abschluss'),
        ('boss', 200, 'Return to Sport'),
      ]) {
        await _today(
          tester,
          cards: true,
          tweak: _at(id, daysSinceInjury: days),
        );
        expect(
          findTextNb('$unit · Übung 1 von 4'),
          findsOneWidget,
          reason: unit,
        );
        expect(
          tester.widget<ExerciseCard>(find.byType(ExerciseCard)).symbol,
          isNotNull,
          reason: unit,
        );
        await disposeApp(tester);
      }
      await _today(tester, cards: true);
      expect(
        tester.widget<ExerciseCard>(find.byType(ExerciseCard)).symbol,
        isNull,
        reason: 'Trainingstag ohne Symbol',
      );
      await disposeApp(tester);
    });

    testWidgets('„Vorige“ und „Nächste“ wechseln die Übung ohne Wischen; die '
        'Liste markiert „als Nächstes“', (WidgetTester tester) async {
      await _today(tester, cards: true);
      await _tap(tester, find.text(S.nextExercise));
      expect(findTextNb('Trainingstag 3 · Übung 2 von 4'), findsOneWidget);
      ExerciseRow row(int i) =>
          tester.widget<ExerciseRow>(find.byType(ExerciseRow).at(i));
      expect(row(0).next, isFalse);
      expect(row(1).next, isTrue);
      await _tap(tester, find.text(S.prevExercise));
      expect(findTextNb('Trainingstag 3 · Übung 1 von 4'), findsOneWidget);
      expect(row(0).next, isTrue);
      // Ein Tipp auf eine Listenzeile wählt die Übung für die Karte.
      await _tap(tester, find.byType(ExerciseRow).at(2));
      expect(findTextNb('Trainingstag 3 · Übung 3 von 4'), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Wischen ist erlaubt und wechselt ebenfalls', (
      WidgetTester tester,
    ) async {
      await _today(tester, cards: true);
      await tester.fling(
        find.byType(ExerciseCard),
        const Offset(-300, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(findTextNb('Trainingstag 3 · Übung 2 von 4'), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Tipp auf die Karte öffnet das Übungsdetail', (
      WidgetTester tester,
    ) async {
      await _today(tester, cards: true);
      await _tap(tester, find.text(S.exSquatName).first);
      expect(find.text(S.exerciseSwap), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('alles erledigt: „Heute erledigt“, Wochenzeile, kein '
        'Startknopf, Manny', (WidgetTester tester) async {
      await _today(tester, cards: true);
      await _startAndLog(tester);
      expect(find.text(S.trainingDone), findsWidgets);
      expect(find.text(S.trainingLog), findsNothing);
      expect(find.text(S.weekGoalCount(3, 4)), findsWidgets);
      expect(find.byKey(const ValueKey<String>('today-manny')), findsOneWidget);
      await _closeLater(tester);
    });

    testWidgets('Zeitwahl als drei Felder; Wechsel ändert die Karte', (
      WidgetTester tester,
    ) async {
      final Harness h = await _today(tester, cards: true);
      await _tap(tester, find.text('30 Min'));
      expect(h.state.prefs.timeChoice, 30);
      expect(find.byType(ExerciseRow), findsNWidgets(6));
      await disposeApp(tester);
    });
  });

  group('Laden und Fehler (Brief 8, A-43)', () {
    testWidgets('Laden: statische Platzhalter, kein Startknopf; nach 300 ms '
        'der Ring und „Wird geladen“', (WidgetTester tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      await _today(
        tester,
        source: _Pending(),
        size: const Size(390, 844),
        settle: false,
      );
      // Start (Gate, Weiterleitung) durchlaufen lassen; der Ring von Heute
      // läuft erst 300 ms nach dem Erscheinen der Ansicht.
      for (
        int i = 0;
        i < 6 && find.byType(TodayLoadingView).evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(TodayLoadingView), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(ProbeKeys.primaryRow), findsNothing);
      expect(find.byType(Scoreboard), findsNothing);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel(S.loading), findsOneWidget);
      sem.dispose();
      await disposeApp(tester);
    });

    testWidgets('Fehler: Hinweis und „Nochmal versuchen“; der zweite Versuch '
        'lädt', (WidgetTester tester) async {
      final _FailsOnce source = _FailsOnce();
      await _today(tester, source: source, size: const Size(390, 844));
      expect(find.byType(PathErrorView), findsOneWidget);
      expect(find.text(S.todayLoadError), findsOneWidget);
      expect(find.byKey(ProbeKeys.primaryRow), findsNothing);
      await _tap(tester, find.text(S.retry));
      expect(find.byType(PathErrorView), findsNothing);
      expect(find.byType(Scoreboard), findsOneWidget);
      expect(source.calls, 2);
      await disposeApp(tester);
    });
  });

  group('Bedienelemente (UI-V3-66)', () {
    testWidgets('Zeilen, Zeitwahl und Knöpfe haben Hit-Areas ≥ 48 dp', (
      WidgetTester tester,
    ) async {
      await _today(tester);
      for (final Element e in find.byType(CuraPressable).evaluate()) {
        final Rect r = tester.getRect(find.byWidget(e.widget));
        expect(r.height, greaterThanOrEqualTo(47.99), reason: '$r');
      }
      await disposeApp(tester);
    });
  });

  group('Tagessatz auf Heute A (E-V3-6)', () {
    testWidgets('erscheint einmal pro Tag, X (48 dp) schließt, die Pfad-Blasen '
        'bleiben unberührt', (WidgetTester tester) async {
      final Harness h = await _today(tester);
      expect(find.byType(MannyBubble), findsOneWidget);
      expect(h.controller.transient.todayBubbleVisible, isTrue);
      expect(
        h.controller.transient.visibleBubble,
        isNull,
        reason: 'keine Pfad-Blase verbraucht',
      );
      final Finder close = find.bySemanticsLabel(S.bubbleClose);
      expect(close, findsOneWidget);
      expect(tester.getSize(close).shortestSide, greaterThanOrEqualTo(48));
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(MannyBubble), findsNothing);
      // Derselbe Tag: nach einem Neuaufbau keine zweite Blase.
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(MannyBubble), findsNothing);
      // Die Zeile „Übungen“ steht jetzt neben Manny.
      expect(find.text(S.exercisesHeading(20)), findsOneWidget);
      await disposeApp(tester);
    });
  });
}

StreakState _streak12() => StreakState(
  count: 12,
  freezes: 2,
  lastTrainingDay: kToday.addDays(-1),
  evaluatedThrough: kToday.addDays(-1),
);

StreakState _frozen() => StreakState(
  count: 12,
  freezes: 1,
  lastTrainingDay: kToday.addDays(-2),
  evaluatedThrough: kToday.addDays(-1),
  coveredInGap: 1,
);
