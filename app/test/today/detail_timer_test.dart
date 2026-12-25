// Timer und Zähler im Übungsdetail (F2-5d; Ergänzung 4, Abschnitt 10,
// UI-L4-45 bis UI-L4-47): Logik (`detail_timer.dart`) und Oberfläche über die
// echte `CuraApp` mit Sitzung und `FakePatientBackend`. Ziele erreichen die
// Tests über den Start der App (KONVENTIONEN 11).
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/detail_timer.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/plan_today_view.dart';
import 'package:curaone/logic/session_cues.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/today/components/detail_timer_section.dart';
import 'package:curaone/ui/today/components/exercise_detail_sheet.dart';
import 'package:curaone/ui/today/today_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/app_harness.dart';
import '../support/backend_rig.dart';
import '../support/framework_builders.dart';
import '../support/pump_app.dart';
import '../support/session_rig.dart' show FakeCueOutput;

final DateTime t0 = DateTime(2026, 10, 7, 12);

void main() {
  group('Ziel aus dem Umfang', () {
    test('Zeit, Minuten, Wiederholungen und eigene Übungen', () {
      expect(detailGoalOf('3 × 30 Sek.'), const DetailGoal.timer(30));
      expect(detailGoalOf('45 Sek.'), const DetailGoal.timer(45));
      expect(detailGoalOf('3 × 2 Min'), const DetailGoal.timer(120));
      expect(detailGoalOf('1 Min'), const DetailGoal.timer(60));
      expect(detailGoalOf('3 × 12 Wdh.'), const DetailGoal.counter(12));
      expect(detailGoalOf('12 Wdh.'), const DetailGoal.counter(12));
      expect(detailGoalOf('3 × 10'), const DetailGoal.counter(10));
    });

    test('ohne Zahl und ohne Dauer: kein Ziel', () {
      expect(detailGoalOf(''), isNull);
      expect(detailGoalOf('3 Sätze'), isNull);
      expect(detailGoalOf('1 Satz'), isNull);
      expect(detailGoalOf('0 Wdh.'), isNull);
      expect(detailGoalOf('nach Gefühl'), isNull);
    });

    test(
      'jeder Umfang aus `formatItemAmount` ergibt das Ziel der Position',
      () {
        for (final PlanItem i in <PlanItem>[
          item('a', sets: 3, reps: 12),
          item('a', reps: 8),
          item('a', sets: 2, durationSec: 30),
          item('a', durationSec: 90),
          item('a', sets: 3, durationSec: 120),
          item('a', sets: 3),
          item('a'),
        ]) {
          final DetailGoal? goal = detailGoalOf(formatItemAmount(i));
          if (i.durationSec != null) {
            expect(goal, DetailGoal.timer(i.durationSec!));
          } else if (i.reps != null) {
            expect(goal, DetailGoal.counter(i.reps!));
          } else {
            expect(goal, isNull);
          }
        }
      },
    );
  });

  group('DetailTimer', () {
    test('bereit zeigt die Dauer, nichts läuft von selbst', () {
      final DetailTimer t = DetailTimer.ready(30);
      expect(t.phase, DetailTimerPhase.ready);
      expect(t.remainingMs(t0.add(const Duration(minutes: 5))), 30000);
      expect(t.tick(t0.add(const Duration(minutes: 5))).cues, isEmpty);
    });

    test('Start, Lauf, zehn Sekunden vor Ablauf einmal, Ablauf einmal', () {
      DetailTimer t = DetailTimer.ready(30).start(t0);
      expect(t.remainingMs(t0.add(const Duration(seconds: 12))), 18000);
      DetailTick r = t.tick(t0.add(const Duration(seconds: 19)));
      expect(r.cues, isEmpty);
      r = t.tick(t0.add(const Duration(seconds: 20)));
      expect(r.cues, <SessionCue>[SessionCue.tenSecondsLeft]);
      t = r.timer;
      expect(t.tenLeft(t0.add(const Duration(seconds: 25))), isTrue);
      expect(t.tick(t0.add(const Duration(seconds: 25))).cues, isEmpty);
      r = t.tick(t0.add(const Duration(seconds: 30)));
      expect(r.cues, <SessionCue>[SessionCue.timerEnd]);
      expect(r.timer.phase, DetailTimerPhase.ended);
      expect(r.timer.remainingMs(t0.add(const Duration(minutes: 1))), 0);
      expect(r.timer.tick(t0.add(const Duration(minutes: 1))).cues, isEmpty);
    });

    test('Dauer bis 10 Sekunden: keine Zeile, kein Signal vor dem Ablauf', () {
      final DetailTimer t = DetailTimer.ready(10).start(t0);
      final DateTime at = t0.add(const Duration(seconds: 4));
      expect(t.tenLeft(at), isFalse);
      expect(t.tick(at).cues, isEmpty);
    });

    test('Pause zählt nicht, Fortsetzen macht an derselben Stelle weiter', () {
      DetailTimer t = DetailTimer.ready(30).start(t0);
      t = t.pause(t0.add(const Duration(seconds: 10)));
      expect(t.phase, DetailTimerPhase.paused);
      expect(t.remainingMs(t0.add(const Duration(minutes: 9))), 20000);
      final DateTime back = t0.add(const Duration(minutes: 9));
      t = t.resume(back);
      expect(t.remainingMs(back.add(const Duration(seconds: 5))), 15000);
    });

    test('Zurücksetzen und Nochmal beginnen von vorn', () {
      DetailTimer t = DetailTimer.ready(30).start(t0);
      t = t.tick(t0.add(const Duration(seconds: 31))).timer;
      expect(t.phase, DetailTimerPhase.ended);
      final DetailTimer again = t.start(t0.add(const Duration(minutes: 1)));
      expect(again.phase, DetailTimerPhase.running);
      expect(again.remainingMs(t0.add(const Duration(minutes: 1))), 30000);
      expect(again.tenCued, isFalse);
      expect(again.reset().phase, DetailTimerPhase.ready);
    });

    test('Zeit springt weit voraus: nur „abgelaufen“', () {
      final DetailTimer t = DetailTimer.ready(60).start(t0);
      final DetailTick r = t.tick(t0.add(const Duration(minutes: 30)));
      expect(r.cues, <SessionCue>[SessionCue.timerEnd]);
    });
  });

  group('DetailCounter', () {
    test('zählt, geht zurück nie unter 0, Ziel über y bleibt möglich', () {
      DetailCounter c = const DetailCounter(goal: 2);
      expect(c.minus().count, 0);
      c = c.plus();
      expect(c.goalReached, isFalse);
      c = c.plus().plus();
      expect(c.count, 3);
      expect(c.goalReached, isTrue);
      expect(c.minus().count, 2);
      expect(c.reset().count, 0);
    });
  });

  group('Oberfläche im Detail aus dem Plan', () {
    late Rig r;
    late FakeCueOutput cues;

    Framework detailFramework() => sampleFramework(
      plan0: plan(
        items: <PlanItem>[
          item('a', position: 0, sets: 3, reps: 3),
          item('b', position: 1, durationSec: 30, sets: 2, pauseSec: 30),
          item('e', position: 2, sets: 3),
        ],
      ),
    );

    Future<void> pumpToday(
      WidgetTester tester, {
      Size size = Viewports.phone,
      double textScale = 1,
    }) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      cues = FakeCueOutput();
      await tester.runAsync(() async {
        r = Rig(fw: detailFramework(), cueOutput: cues);
        await r.bind();
        await r.controller.idle;
        await r.restart();
      });
      addTearDown(() => r.dispose());
      await pumpCura(
        tester,
        r.controller,
        session: r.session,
        size: size,
        textScale: textScale,
      );
      expect(find.byType(TodayScreen), findsOneWidget);
      r.backend.sent.clear();
    }

    Future<void> openDetail(WidgetTester tester, String id, String name) async {
      final Finder label = find.descendant(
        of: find.byKey(ValueKey<String>('exercise:$id')),
        matching: find.text(name),
      );
      await tester.ensureVisible(label);
      await tester.pumpAndSettle();
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(find.byType(PlanExerciseDetailSheet), findsOneWidget);
    }

    Future<void> tapText(WidgetTester tester, String text) async {
      // Beschreibung und Angaben (F2-9c2, F4) schieben den Timer bei großer
      // Schrift aus dem Bild: erst in den Sichtbereich scrollen.
      await tester.ensureVisible(find.text(text).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).first);
      await tester.pumpAndSettle();
    }

    /// Lässt Uhr und Anzeige gemeinsam um [seconds] vergehen.
    Future<void> elapse(WidgetTester tester, int seconds) async {
      for (int i = 0; i < seconds; i++) {
        r.clock.advance(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
      }
    }

    Finder inSheet(Finder f) =>
        find.descendant(of: find.byType(PlanExerciseDetailSheet), matching: f);

    void expectNothingWritten() {
      expect(r.controller.state.day.checked, isEmpty);
      expect(r.backend.sent, isEmpty);
      expect(r.session.sender.outbox.isEmpty, isTrue);
    }

    testWidgets('Zeitübung: Abschnitt „Timer“ zwischen Kopf und Aktionen, '
        'Start von Hand, Ablauf, Nochmal; es wird nichts geschrieben', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await openDetail(tester, 'b', 'Übung b');
      expect(inSheet(find.text(S.detailTimer)), findsOneWidget);
      expect(inSheet(find.text(S.detailCount)), findsNothing);
      expect(inSheet(find.text('0:30')), findsOneWidget);
      expect(inSheet(find.text(S.timerReady)), findsOneWidget);
      expect(inSheet(find.text(S.detailNotSaved)), findsOneWidget);
      // Reihenfolge: Kopf, Abschnitt, Aktionen.
      final double head = tester.getTopLeft(find.text('Übung b').last).dy;
      final double section = tester.getTopLeft(find.text(S.detailTimer)).dy;
      final double actions = tester.getTopLeft(find.text(S.exerciseRemove)).dy;
      expect(head, lessThan(section));
      expect(section, lessThan(actions));
      // Der Countdown beginnt erst nach dem Tipp.
      await elapse(tester, 5);
      expect(inSheet(find.text('0:30')), findsOneWidget);
      await tapText(tester, S.timerStart);
      expect(inSheet(find.text(S.timerRunning)), findsOneWidget);
      expect(inSheet(find.text(S.pause)), findsOneWidget);
      expect(inSheet(find.text(S.detailReset)), findsOneWidget);
      await elapse(tester, 12);
      expect(inSheet(find.text('0:18')), findsOneWidget);
      await elapse(tester, 8);
      expect(inSheet(find.text(S.timerTenLeft)), findsOneWidget);
      expect(cues.sounds, <SessionCue>[SessionCue.tenSecondsLeft]);
      expect(cues.vibrations, <SessionCue>[SessionCue.tenSecondsLeft]);
      await elapse(tester, 10);
      expect(inSheet(find.text('0:00')), findsOneWidget);
      expect(inSheet(find.text(S.timerEnded)), findsOneWidget);
      expect(inSheet(find.text(S.detailAgain)), findsOneWidget);
      expect(cues.sounds, <SessionCue>[
        SessionCue.tenSecondsLeft,
        SessionCue.timerEnd,
      ]);
      await tapText(tester, S.detailAgain);
      expect(inSheet(find.text(S.timerRunning)), findsOneWidget);
      expect(inSheet(find.text('0:30')), findsOneWidget);
      expectNothingWritten();
      await disposeApp(tester);
    });

    testWidgets('Pause, Fortsetzen und Zurücksetzen', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await openDetail(tester, 'b', 'Übung b');
      await tapText(tester, S.timerStart);
      await elapse(tester, 10);
      await tapText(tester, S.pause);
      expect(inSheet(find.text(S.pausedTitle)), findsOneWidget);
      expect(inSheet(find.text(S.resume)), findsOneWidget);
      expect(inSheet(find.text('0:20')), findsOneWidget);
      await elapse(tester, 15);
      expect(inSheet(find.text('0:20')), findsOneWidget);
      await tapText(tester, S.resume);
      await elapse(tester, 5);
      expect(inSheet(find.text('0:15')), findsOneWidget);
      await tapText(tester, S.detailReset);
      expect(inSheet(find.text('0:30')), findsOneWidget);
      expect(inSheet(find.text(S.timerStart)), findsOneWidget);
      expectNothingWritten();
      await disposeApp(tester);
    });

    testWidgets('Fokus nach Start und Fortsetzen liegt auf „Pause“, nach '
        'Pause auf „Fortsetzen“ (immer ein Knopf mit Ring)', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await openDetail(tester, 'b', 'Übung b');
      await tapText(tester, S.timerStart);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Detail-Pause');
      await tapText(tester, S.pause);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'Detail-Fortsetzen',
      );
      await tapText(tester, S.resume);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Detail-Pause');
      await disposeApp(tester);
    });

    testWidgets('Fokus bei Ablauf auf „Nochmal“, bei Zurücksetzen auf '
        '„Start“', (WidgetTester tester) async {
      await pumpToday(tester);
      await openDetail(tester, 'b', 'Übung b');
      await tapText(tester, S.timerStart);
      await elapse(tester, 31);
      expect(inSheet(find.text(S.detailAgain)), findsOneWidget);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Detail-Nochmal');
      await tapText(tester, S.detailAgain);
      await tapText(tester, S.detailReset);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Detail-Start');
      await disposeApp(tester);
    });

    testWidgets('Hintergrund hält den Timer an: Rückkehr zeigt „Pausiert“', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await openDetail(tester, 'b', 'Übung b');
      await tapText(tester, S.timerStart);
      await elapse(tester, 4);
      for (final AppLifecycleState st in <AppLifecycleState>[
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(st);
      }
      await tester.pump();
      await elapse(tester, 20);
      for (final AppLifecycleState st in <AppLifecycleState>[
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(st);
      }
      await tester.pump();
      expect(inSheet(find.text(S.pausedTitle)), findsOneWidget);
      expect(inSheet(find.text('0:26')), findsOneWidget);
      expect(inSheet(find.text(S.resume)), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Zählübung: „Mitzählen“, +1 auf der Fläche, −1, Ziel, '
        'Zurücksetzen; nichts wird geschrieben', (WidgetTester tester) async {
      await pumpToday(tester);
      await openDetail(tester, 'a', 'Übung a');
      expect(inSheet(find.text(S.detailCount)), findsOneWidget);
      expect(inSheet(find.text(S.detailTimer)), findsNothing);
      expect(inSheet(find.text('0 / 3')), findsOneWidget);
      // „−1“ bei 0 deaktiviert.
      SecondaryButton minus() => tester.widget<SecondaryButton>(
        find.widgetWithText(SecondaryButton, S.counterUndo),
      );
      expect(minus().onPressed, isNull);
      for (int x = 0; x < 2; x++) {
        await tester.tap(find.bySemanticsLabel(S.counterValue(x, 3)));
        await tester.pumpAndSettle();
      }
      expect(inSheet(find.text('2 / 3')), findsOneWidget);
      expect(inSheet(find.text(S.counterGoal)), findsNothing);
      await tester.tap(find.bySemanticsLabel(S.counterValue(2, 3)));
      await tester.pumpAndSettle();
      expect(inSheet(find.text('3 / 3')), findsOneWidget);
      expect(inSheet(find.text(S.counterGoal)), findsOneWidget);
      // Zählen über das Ziel bleibt möglich.
      await tester.tap(find.bySemanticsLabel(S.counterValue(3, 3)));
      await tester.pumpAndSettle();
      expect(inSheet(find.text('4 / 3')), findsOneWidget);
      expect(minus().onPressed, isNotNull);
      await tester.tap(find.widgetWithText(SecondaryButton, S.counterUndo));
      await tester.pumpAndSettle();
      expect(inSheet(find.text('3 / 3')), findsOneWidget);
      await tapText(tester, S.detailReset);
      expect(inSheet(find.text('0 / 3')), findsOneWidget);
      // Der Zähler gibt keine Signale.
      expect(cues.sounds, isEmpty);
      expectNothingWritten();
      await disposeApp(tester);
    });

    testWidgets('Übung ohne Zahl und ohne Dauer: kein Abschnitt', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await openDetail(tester, 'e', 'Übung e');
      expect(find.byType(DetailTimerSection), findsNothing);
      expect(find.text(S.detailNotSaved), findsNothing);
      expect(inSheet(find.text(S.exerciseRemove)), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Schließen verwirft den Stand ohne Rückfrage', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await openDetail(tester, 'b', 'Übung b');
      await tapText(tester, S.timerStart);
      await elapse(tester, 5);
      await tester.tap(find.byTooltip(S.close));
      await tester.pumpAndSettle();
      expect(find.byType(PlanExerciseDetailSheet), findsNothing);
      await openDetail(tester, 'b', 'Übung b');
      expect(inSheet(find.text('0:30')), findsOneWidget);
      expect(inSheet(find.text(S.timerStart)), findsOneWidget);
      expectNothingWritten();
      await disposeApp(tester);
    });

    testWidgets('320 dp und 200 %: Knöpfe untereinander, nichts läuft über', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester, size: Viewports.small, textScale: 2);
      await openDetail(tester, 'b', 'Übung b');
      await tapText(tester, S.timerStart);
      expect(tester.takeException(), isNull);
      final Rect pause = tester.getRect(find.text(S.pause).first);
      final Rect reset = tester.getRect(find.text(S.detailReset).first);
      expect(reset.top, greaterThan(pause.bottom));
      await disposeApp(tester);
    });
  });
}
