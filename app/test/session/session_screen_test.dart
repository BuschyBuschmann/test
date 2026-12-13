// Geführte Session im Vollbild (F2-5b2; UI-L4-1 bis -5, -8 bis -10, -12 ff.):
// die echte `CuraApp` mit Sitzung und `FakePatientBackend`. Ziele erreichen die
// Tests über den Start der App (KONVENTIONEN 11).

import 'dart:async';

import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/display_settings.dart' as ds;
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/session_machine.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/theme/cura_component_metrics.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/manny.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:curaone/ui/session/session_screen.dart';
import 'package:curaone/ui/session/work_surface.dart';
import 'package:curaone/ui/today/components/exercise_card.dart';
import 'package:curaone/ui/today/finish_summary_sheet.dart';
import 'package:curaone/ui/today/today_screen.dart';
import 'package:flutter/material.dart';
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

void main() {
  late Rig r;
  late FakeCueOutput cues;

  Future<void> pumpToday(
    WidgetTester tester, {
    DisplayController? display,
    Size size = Viewports.phone,
    double textScale = 1,
    bool fresh = true,
    Framework? fw,
  }) async {
    if (fresh) {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      cues = FakeCueOutput();
      await tester.runAsync(() async {
        r = Rig(fw: fw, cueOutput: cues);
        await r.bind();
        await r.controller.idle;
        await r.restart();
      });
      addTearDown(() => r.dispose());
    }
    await pumpCura(
      tester,
      r.controller,
      session: r.session,
      display: display,
      size: size,
      textScale: textScale,
    );
    if (!fresh) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }
    expect(find.byType(TodayScreen), findsOneWidget);
  }

  Framework swappableFramework({bool bandOnlyForA = false}) {
    final Framework base = sampleFramework(
      plan0: plan(
        items: <PlanItem>[
          item('a', position: 0, sets: 3, reps: 10),
          item('b', position: 1, durationSec: 30, sets: 2, pauseSec: 30),
          item('e', position: 2, sets: 30),
          item('f', position: 3, sets: 30),
          item('d', phaseId: 'ph2', position: 4),
        ],
      ),
    );
    if (!bandOnlyForA) return base;
    return Framework(
      patient: base.patient,
      injury: base.injury,
      plan: base.plan,
      exercises: <Exercise>[
        for (final Exercise e in base.exercises)
          Exercise(
            id: e.id,
            name: e.name,
            description: e.description,
            materials: e.name == 'Übung a' ? e.materials : const <String>[],
            locations: e.locations,
          ),
      ],
      treaters: base.treaters,
      appointments: base.appointments,
      history: base.history,
    );
  }

  /// Eine Aktion mit Schreibweg (Warteschlange braucht echte Zeit).
  Future<void> act(WidgetTester tester, Future<void> Function() tap) async {
    await tap();
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      act(tester, () => tester.tap(find.text(text).first));

  /// Lässt Sitzung und Anzeige gemeinsam um [d] vergehen.
  Future<void> elapse(WidgetTester tester, Duration d) async {
    for (int i = 0; i < d.inSeconds; i++) {
      r.clock.advance(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }

  Future<void> startToExercise(WidgetTester tester) async {
    await tester.ensureVisible(find.text(S.trainingStart));
    await tapText(tester, S.trainingStart);
    await tester.pumpAndSettle();
    expect(find.text(S.packTitle), findsOneWidget);
    await tester.ensureVisible(find.text(S.packGo));
    await tapText(tester, S.packGo);
    await tester.pumpAndSettle();
  }

  double centerY(WidgetTester tester, String text) =>
      tester.getCenter(find.text(text).first).dy;

  group('Heute und Start', () {
    testWidgets('A: „Training starten“ mit „2 Übungen offen“, Demo-Weg weg', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      expect(find.text(S.trainingStart), findsOneWidget);
      expect(find.text(S.openExercises(2)), findsOneWidget);
      expect(find.text(S.trainingLog), findsNothing);
      expect(find.byKey(ProbeKeys.primaryRow), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('D: der Knopf auf der Karte heißt „Training starten“', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        display: DisplayController()..setTodayView(ds.TodayView.cards),
      );
      expect(find.text(S.trainingStart), findsOneWidget);
      expect(find.text(S.trainingLog), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('Vollbild ohne Leiste, Packliste mit Material', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await tapText(tester, S.trainingStart);
      await tester.pumpAndSettle();
      expect(find.byType(SessionScreen), findsOneWidget);
      expect(find.byKey(ProbeKeys.nav), findsNothing);
      expect(find.text(S.packTitle), findsOneWidget);
      expect(find.text(S.packHint), findsOneWidget);
      expect(find.text('Band'), findsOneWidget);
      expect(find.text(S.packFor('Übung a, Übung b')), findsOneWidget);
      // Ohne Tausch-Kandidat steht die ruhige Zeile statt des Knopfes.
      expect(find.text(S.packNoSwap), findsOneWidget);
      expect(find.text(S.packSwap), findsNothing);
      expect(find.text(S.packGo), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('„Los geht’s“ ohne Haken: erste Übung, Kopf und Fläche', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      expect(find.text(S.exerciseOfN(1, 2)), findsOneWidget);
      expect(find.text(S.sessionTotalTime), findsOneWidget);
      expect(find.text('0:00'), findsOneWidget);
      expect(find.text('Übung a'), findsOneWidget);
      expect(find.text('0 / 10'), findsOneWidget);
      expect(find.text(S.counterFirstHint), findsOneWidget);
      expect(find.text(S.setOfN(1, 3)), findsOneWidget);
      // Satz fertig ist bei 0 deaktiviert.
      expect(
        tester
            .widget<PrimaryButton>(
              find.widgetWithText(PrimaryButton, S.setDone),
            )
            .onPressed,
        isNull,
      );
      await disposeApp(tester);
    });
  });

  group('Zählen und stabile Fläche (UI-L4-2, -8, -9)', () {
    testWidgets('Tippen zählt, −1 zählt zurück, Ziel erreicht mit Haken', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      final double y0 = centerY(tester, S.setDone);
      final Rect surface0 = tester.getRect(find.byType(WorkSurface));
      expect(surface0.height, greaterThanOrEqualTo(160));
      await tapText(tester, '0 / 10');
      expect(find.text('1 / 10'), findsOneWidget);
      expect(find.text(S.counterFirstHint), findsNothing);
      expect(centerY(tester, S.setDone), y0);
      await tapText(tester, S.counterUndo);
      expect(find.text('0 / 10'), findsOneWidget);
      for (int i = 0; i < 10; i++) {
        await act(tester, () => tester.tap(find.byType(WorkSurface)));
      }
      expect(find.text('10 / 10'), findsOneWidget);
      expect(find.text(S.counterGoal), findsOneWidget);
      // Über das Ziel zählen bleibt möglich.
      await act(tester, () => tester.tap(find.byType(WorkSurface)));
      expect(find.text('11 / 10'), findsOneWidget);
      expect(tester.getRect(find.byType(WorkSurface)), surface0);
      expect(centerY(tester, S.setDone), y0);
      await disposeApp(tester);
    });

    testWidgets('Satzpause: dieselbe Höhe, Hauptknopf steht still', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      final double y0 = centerY(tester, S.setDone);
      final double h0 = tester.getSize(find.byType(WorkSurface)).height;
      await tapText(tester, '0 / 10');
      await tapText(tester, S.setDone);
      expect(find.text(S.restTitle), findsOneWidget);
      expect(find.text(S.restSetDone(1, 3)), findsOneWidget);
      expect(find.text(S.restNext(2, 3)), findsOneWidget);
      expect(find.text('1:00'), findsOneWidget);
      expect(centerY(tester, S.restSkip), y0);
      expect(tester.getSize(find.byType(WorkSurface)).height, h0);
      await tapText(tester, S.restSkip);
      expect(find.text('0 / 10'), findsOneWidget);
      expect(find.text(S.setOfN(2, 3)), findsOneWidget);
      expect(centerY(tester, S.setDone), y0);
      await disposeApp(tester);
    });
  });

  group('Zeitübung, Pause, Überspringen', () {
    testWidgets('Start von Hand, noch 10 Sekunden, Ablauf, Signale', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      await tapText(tester, S.skipExercise);
      expect(find.text(S.skippedSnack), findsOneWidget);
      expect(find.text('Übung b'), findsOneWidget);
      expect(find.text('0:30'), findsOneWidget);
      expect(find.text(S.timerReady), findsOneWidget);
      expect(find.text(S.timerStart), findsOneWidget);
      final double y0 = centerY(tester, S.timerStart);
      // Der Countdown beginnt erst nach dem Tipp.
      await elapse(tester, const Duration(seconds: 5));
      expect(find.text('0:30'), findsOneWidget);
      await tapText(tester, S.timerStart);
      expect(find.text(S.timerRunning), findsOneWidget);
      expect(centerY(tester, S.setDone), y0);
      await elapse(tester, const Duration(seconds: 12));
      expect(find.text('0:18'), findsOneWidget);
      await elapse(tester, const Duration(seconds: 9));
      expect(find.text(S.timerTenLeft), findsOneWidget);
      expect(cues.sounds, contains(SessionCue.tenSecondsLeft));
      expect(cues.vibrations, contains(SessionCue.tenSecondsLeft));
      await elapse(tester, const Duration(seconds: 10));
      // Satz 1 endet von selbst, es folgt die Satzpause.
      expect(find.text(S.restTitle), findsOneWidget);
      expect(find.text(S.restSetDone(1, 2)), findsOneWidget);
      expect(cues.sounds, contains(SessionCue.timerEnd));
      await disposeApp(tester);
    });

    testWidgets('Pause hält die Zeit an, Fortsetzen übernimmt den Platz', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      await elapse(tester, const Duration(seconds: 4));
      expect(find.text('0:04'), findsOneWidget);
      await tapText(tester, S.pause);
      expect(find.text(S.pausedTitle), findsOneWidget);
      expect(find.text(S.pausedLine), findsOneWidget);
      expect(find.text(S.resume), findsOneWidget);
      expect(find.text(S.pause), findsNothing);
      expect(find.text(S.setDone), findsNothing);
      expect(find.text(S.counterUndo), findsNothing);
      await elapse(tester, const Duration(seconds: 20));
      expect(find.text('0:04'), findsOneWidget);
      await tapText(tester, S.resume);
      expect(find.text(S.pausedTitle), findsNothing);
      expect(find.text(S.pause), findsOneWidget);
      await elapse(tester, const Duration(seconds: 3));
      expect(find.text('0:07'), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('App im Hintergrund: Pausiert, Fokus auf „Fortsetzen“', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      for (final AppLifecycleState st in <AppLifecycleState>[
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(st);
      }
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      for (final AppLifecycleState st in <AppLifecycleState>[
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(st);
      }
      await tester.pump();
      await tester.pump();
      expect(find.text(S.pausedTitle), findsOneWidget);
      expect(find.text(S.resume), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Schmerz melden', () {
    testWidgets('ohne Variante: nur „Übung abbrechen“ und „Zurück“', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      await tapText(tester, S.reportPain);
      await tester.pumpAndSettle();
      expect(find.text(S.painBodyNone), findsOneWidget);
      expect(find.text(S.painVariant), findsNothing);
      expect(find.text(S.painAbort), findsOneWidget);
      await tapText(tester, S.painBack);
      await tester.pumpAndSettle();
      expect(find.text(S.painBodyNone), findsNothing);
      expect(find.text('Übung a'), findsOneWidget);
      expect(find.text(S.pausedTitle), findsNothing);
      await tapText(tester, S.reportPain);
      await tester.pumpAndSettle();
      await tapText(tester, S.painAbort);
      await tester.pumpAndSettle();
      expect(find.text(S.abortedSnack), findsOneWidget);
      expect(find.text('Übung b'), findsOneWidget);
      expect(r.session.guided!.progress.first.pain, isTrue);
      await disposeApp(tester);
    });
  });

  group('Beenden ist kein Abschluss (E2)', () {
    testWidgets('nichts erledigt: Text, Weitermachen zuerst, Beenden', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      await tester.tap(find.byTooltip(S.close));
      await tester.pumpAndSettle();
      expect(find.text(S.endTitle), findsOneWidget);
      expect(find.text(S.endBodyNone), findsOneWidget);
      expect(find.text(S.endContinue), findsOneWidget);
      // Weitermachen: weiter an derselben Stelle.
      await tapText(tester, S.endContinue);
      await tester.pumpAndSettle();
      expect(find.text(S.endTitle), findsNothing);
      expect(find.byType(SessionScreen), findsOneWidget);
      expect(find.text(S.pausedTitle), findsNothing);
      // Beenden: zurück auf Heute, kein Abschluss.
      await tester.tap(find.byTooltip(S.close));
      await tester.pumpAndSettle();
      await tapText(tester, S.endConfirm);
      await tester.pumpAndSettle();
      expect(find.byType(SessionScreen), findsNothing);
      expect(find.byType(FinishSummarySheet), findsNothing);
      expect(find.text(S.endedSnack), findsOneWidget);
      expect(find.text(S.trainingStart), findsOneWidget);
      expect(find.text(S.resumeTraining), findsNothing);
      expect(r.session.guided, isNull);
      expect(r.controller.state.day.done, isFalse);
      await disposeApp(tester);
    });

    testWidgets('mit erledigter Übung: Text zum Wochenziel, Tag bleibt offen', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      await tapText(tester, S.skipExercise);
      // Übung b läuft: erst jetzt gibt es eine übersprungene, keine erledigte.
      await tester.tap(find.byTooltip(S.close));
      await tester.pumpAndSettle();
      expect(find.text(S.endBodyNone), findsOneWidget);
      await tapText(tester, S.endConfirm);
      await tester.pumpAndSettle();
      expect(find.text(S.endedSnack), findsOneWidget);
      expect(r.controller.state.day.done, isFalse);
      await disposeApp(tester);
    });

    testWidgets('Zurück-Taste öffnet den Dialog statt still zu schließen', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(S.endTitle), findsOneWidget);
      expect(find.byType(SessionScreen), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Zeit steht, solange der Dialog offen ist', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      await elapse(tester, const Duration(seconds: 3));
      await tester.tap(find.byTooltip(S.close));
      await tester.pumpAndSettle();
      final int before = r.session.guided!.activeSecondsAt(r.clock.now);
      await elapse(tester, const Duration(seconds: 30));
      expect(r.session.guided!.activeSecondsAt(r.clock.now), before);
      await tapText(tester, S.endContinue);
      await tester.pumpAndSettle();
      await elapse(tester, const Duration(seconds: 2));
      expect(
        r.session.guided!.activeSecondsAt(r.clock.now),
        greaterThan(before),
      );
      await disposeApp(tester);
    });
  });

  group('Wiederaufnahme (Plan A6)', () {
    testWidgets('nach Neustart: „Training fortsetzen“, Pausiert, Fokus', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      await disposeApp(tester);
      await tester.runAsync(() async {
        await r.restart();
      });
      await pumpToday(tester, fresh: false);
      expect(find.text(S.resumeTraining), findsOneWidget);
      expect(find.text(S.trainingStart), findsNothing);
      expect(find.text(S.exerciseOfN(1, 2)), findsOneWidget);
      // Nichts öffnet sich von selbst.
      expect(find.byType(SessionScreen), findsNothing);
      await tapText(tester, S.resumeTraining);
      await tester.pumpAndSettle();
      expect(find.text(S.pausedTitle), findsOneWidget);
      final FocusNode? focus = FocusManager.instance.primaryFocus;
      expect(focus, isNotNull);
      expect(
        find.descendant(
          of: find.byType(SessionScreen),
          matching: find.text(S.resume),
        ),
        findsOneWidget,
      );
      await tapText(tester, S.resume);
      expect(find.text(S.pausedTitle), findsNothing);
      await disposeApp(tester);
    });
  });

  group('Nachbesserungen K4', () {
    for (final (Size size, double scale) in <(Size, double)>[
      (Viewports.small, 1),
      (Viewports.small, 2),
      (Viewports.phone, 2),
    ]) {
      testWidgets('Meta des Startknopfs ($size ×$scale): einzeilig oder weg', (
        WidgetTester tester,
      ) async {
        await pumpToday(tester, size: size, textScale: scale);
        final Finder meta = find.text(S.openExercises(2));
        if (meta.evaluate().isNotEmpty) {
          expect(
            tester.getSize(meta.first).height / scale,
            lessThanOrEqualTo(24),
          );
        }
        expect(find.text(S.trainingStart), findsWidgets);
        await disposeApp(tester);
      });
    }

    for (final (Size size, double scale) in <(Size, double)>[
      (Viewports.small, 1),
      (Viewports.small, 2),
    ]) {
      testWidgets('„12 / 12“ und „−1“ überlappen nicht ($size ×$scale)', (
        WidgetTester tester,
      ) async {
        final Framework fw = sampleFramework(
          plan0: plan(
            items: <PlanItem>[item('a', position: 0, sets: 3, reps: 12)],
          ),
        );
        await pumpToday(tester, size: size, textScale: scale, fw: fw);
        await startToExercise(tester);
        for (int i = 0; i < 12; i++) {
          await tester.ensureVisible(find.byType(WorkSurface));
          await act(tester, () => tester.tap(find.byType(WorkSurface)));
        }
        final Rect number = tester.getRect(find.text('12 / 12'));
        final Rect minus = tester.getRect(
          find
              .ancestor(
                of: find.byWidgetPredicate(
                  (Widget w) =>
                      w is Text &&
                      (w.data == S.counterUndo || w.data == S.counterUndoLabel),
                ),
                matching: find.byWidgetPredicate(
                  (Widget w) => w is DecoratedBox || w is SecondaryButton,
                ),
              )
              .first,
        );
        expect(number.overlaps(minus), isFalse, reason: '$number $minus');
        expect(tester.takeException(), isNull);
        await disposeApp(tester);
      });
    }
  });

  group('Wiederaufnahme auf der Karte (D)', () {
    testWidgets(
      'D: „Training fortsetzen“ mit Meta, die Karte zeigt die laufende Übung',
      (WidgetTester tester) async {
        await pumpToday(tester);
        await startToExercise(tester);
        await tester.ensureVisible(find.text(S.skipExercise));
        await tapText(tester, S.skipExercise);
        expect(find.text('Übung b'), findsOneWidget);
        await disposeApp(tester);
        await tester.runAsync(() async {
          await r.restart();
        });
        await pumpToday(
          tester,
          fresh: false,
          display: DisplayController()..setTodayView(ds.TodayView.cards),
        );
        expect(find.text(S.resumeTraining), findsOneWidget);
        expect(find.text(S.exerciseOfN(2, 2)), findsOneWidget);
        // Die Karte zeigt die laufende Übung (b), nicht die erste offene (a).
        Finder inCard(String t) => find.descendant(
          of: find.byType(ExerciseCard),
          matching: find.text(t),
        );
        expect(inCard('Übung b'), findsOneWidget);
        expect(inCard('Übung a'), findsNothing);
        expect(
          find.bySemanticsLabel(S.resumeTrainingLabel(S.exerciseOfN(2, 2))),
          findsOneWidget,
        );
        await disposeApp(tester);
      },
    );
  });

  group('Ende der Session', () {
    testWidgets('Übung geschafft hält 1,2 s, „Weiter“ springt sofort', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      for (int set = 0; set < 3; set++) {
        await tapText(tester, '0 / 10');
        await tapText(tester, S.setDone);
        if (set < 2) await tapText(tester, S.restSkip);
      }
      expect(find.text(S.exerciseDoneTitle), findsOneWidget);
      expect(find.text(S.continueNext), findsOneWidget);
      expect(find.text('Übung a'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text(S.exerciseDoneTitle), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text(S.exerciseDoneTitle), findsNothing);
      expect(find.text('Übung b'), findsOneWidget);
      expect(find.text(S.exerciseOfN(2, 2)), findsOneWidget);
      expect(cues.sounds, contains(SessionCue.exerciseDone));
      await disposeApp(tester);
    });

    testWidgets(
      'letzte Übung beendet: das Vollbild schließt, Zusammenfassung',
      (WidgetTester tester) async {
        await pumpToday(tester);
        await startToExercise(tester);
        await tapText(tester, S.skipExercise);
        await tapText(tester, S.skipExercise);
        await tester.pumpAndSettle();
        expect(find.byType(SessionScreen), findsNothing);
        expect(find.byType(FinishSummarySheet), findsOneWidget);
        await disposeApp(tester);
      },
    );
  });

  group('Grenzfälle', () {
    testWidgets('320 × 568, 100 %: Hauptknopf in allen Zuständen ohne Scrollen im Bild '
        '(UI-L4-4)', (WidgetTester tester) async {
      await pumpToday(tester, size: Viewports.small);
      await startToExercise(tester);
      expect(tester.takeException(), isNull);

      /// Der Hauptknopf (Primär- oder Sekundärknopf mit [label]) liegt
      /// vollständig im Bild, ohne dass gescrollt wurde.
      void mainInView(String label) {
        final Finder button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (Widget w) => w is PrimaryButton || w is SecondaryButton,
          ),
        );
        final Rect rect = tester.getRect(button.first);
        expect(rect.top, greaterThanOrEqualTo(0), reason: label);
        expect(rect.bottom, lessThanOrEqualTo(568), reason: label);
      }

      // „−1“ bleibt sichtbar (in der Fläche), auch bei 0.
      expect(find.text(S.counterUndo), findsOneWidget);
      expect(find.bySemanticsLabel(S.counterUndoLabel), findsOneWidget);
      mainInView(S.setDone);
      final double y0 = centerY(tester, S.setDone);
      await tapText(tester, '0 / 10');
      mainInView(S.setDone);
      expect(centerY(tester, S.setDone), y0);
      // Satzpause
      await tapText(tester, S.setDone);
      debugPrint(
        'DBGR ${tester.getRect(find.text(S.restTitle))} ${tester.getRect(find.text(S.restSetDone(1, 3)))} ${tester.getRect(find.text("1:00"))} ${tester.getRect(find.byType(WorkSurface))}',
      );
      mainInView(S.restSkip);
      // Zeit bereit (Übung b)
      await act(tester, () async {
        unawaited(r.session.sessionEvent(SessionEvent.skipExercise));
      });
      expect(find.text(S.timerReady), findsOneWidget);
      mainInView(S.timerStart);
      await disposeApp(tester);
    });

    testWidgets('320 × 568, 100 %, REALE Texte (zwei Chip-Zeilen, drei Anleitungszeilen): '
        'Hauptknopf in allen Zuständen im Bild (UI-L4-4)', (WidgetTester tester) async {
      final Framework base = sampleFramework();
      final Framework fw = Framework(
        patient: base.patient,
        injury: base.injury,
        plan: base.plan,
        exercises: <Exercise>[
          for (final Exercise e in base.exercises)
            Exercise(
              id: e.id,
              name: 'Kniebeuge mit Widerstandsband',
              description: e.description,
              shortInstruction:
                  'Stelle dich hüftbreit hin, beuge langsam die Knie und '
                  'halte den Rücken gerade. Richte dich danach wieder auf.',
              materials: const <String>['Widerstandsband', 'Matte'],
              locations: const <String>['home', 'practice', 'gym'],
            ),
        ],
        treaters: base.treaters,
        appointments: base.appointments,
        history: base.history,
      );
      await pumpToday(tester, size: Viewports.small, fw: fw);
      await startToExercise(tester);

      expect(tester.takeException(), isNull);

      void mainInView(String label) {
        final Finder button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (Widget w) => w is PrimaryButton || w is SecondaryButton,
          ),
        );
        final Rect rect = tester.getRect(button.first);
        expect(rect.top, greaterThanOrEqualTo(0), reason: label);
        expect(rect.bottom, lessThanOrEqualTo(568), reason: label);
      }

      // „−1“ liegt in der Fläche (kein eigener Streifen darunter).
      final Rect surface = tester.getRect(find.byType(WorkSurface));
      final Rect minus = tester.getRect(
        find.bySemanticsLabel(S.counterUndoLabel),
      );
      expect(surface.contains(minus.center), isTrue);
      mainInView(S.setDone);
      final Rect s0 = tester.getRect(find.byType(WorkSurface));
      await tapText(tester, '0 / 10');
      mainInView(S.setDone);
      expect(tester.getRect(find.byType(WorkSurface)), s0);
      for (int i = 0; i < 9; i++) {
        await tapText(tester, '${i + 1} / 10');
      }
      expect(find.text('10 / 10'), findsOneWidget);
      mainInView(S.setDone);
      expect(tester.getRect(find.byType(WorkSurface)), s0);
      await tapText(tester, S.setDone);
      debugPrint(
        'DBGR ${tester.getRect(find.text(S.restTitle))} ${tester.getRect(find.text(S.restSetDone(1, 3)))} ${tester.getRect(find.text("1:00"))} ${tester.getRect(find.byType(WorkSurface))}',
      );
      mainInView(S.restSkip);
      await tester.ensureVisible(find.text(S.pause));
      await tapText(tester, S.pause);
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pump();
      mainInView(S.resume);
      await tapText(tester, S.resume);
      await act(tester, () async {
        unawaited(r.session.sessionEvent(SessionEvent.skipExercise));
      });
      expect(find.text(S.timerReady), findsOneWidget);
      mainInView(S.timerStart);
      expect(tester.getRect(find.byType(WorkSurface)), s0);
      await disposeApp(tester);
    });

    testWidgets('390 dp: die drei unteren Knöpfe sind gleich hoch', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      await tester.ensureVisible(find.text(S.reportPain));
      await tester.pump();
      double heightOf(String label) => tester
          .getSize(
            find
                .ancestor(
                  of: find.text(label),
                  matching: find.byType(SecondaryButton),
                )
                .first,
          )
          .height;
      final double h = heightOf(S.pause);
      expect(heightOf(S.skipExercise), h);
      expect(heightOf(S.reportPain), h);
      await disposeApp(tester);
    });

    testWidgets('200 % Schrift: nichts läuft über, alles per Scrollen da', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester, textScale: 2);
      await startToExercise(tester);
      expect(tester.takeException(), isNull);
      await tapText(tester, '0 / 10');
      expect(find.text(S.counterUndoLabel), findsOneWidget);
      for (final String label in <String>[
        S.setDone,
        S.pause,
        S.skipExercise,
        S.reportPain,
      ]) {
        await tester.ensureVisible(find.text(label).first);
        await tester.pump();
        expect(find.text(label), findsWidgets);
      }
      expect(tester.takeException(), isNull);
      await disposeApp(tester);
    });

    testWidgets('Packliste 390 × 844: „Los geht’s“ fest unten (UI-L4-28)', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await tapText(tester, S.trainingStart);
      await tester.pumpAndSettle();
      final Rect go = tester.getRect(find.text(S.packGo));
      expect(go.bottom, greaterThan(844 - 100));
      expect(go.bottom, lessThanOrEqualTo(844));
      // Die Liste scrollt darüber; der Knopf bleibt stehen.
      expect(find.byType(SingleChildScrollView), findsWidgets);
      expect(find.byType(MannyIllustration), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Packliste 320 × 568: „Los geht’s“ im Scrollinhalt, „Übung '
        'tauschen“ bündig links', (WidgetTester tester) async {
      await pumpToday(tester, size: Viewports.small, fw: swappableFramework());
      await tapText(tester, S.trainingStart);
      await tester.pumpAndSettle();
      expect(find.byType(MannyIllustration), findsNothing);
      final Finder swap = find.text(S.packSwap).first;
      final Finder name = find.text('Band').first;
      expect(tester.getTopLeft(swap).dx, tester.getTopLeft(name).dx);
      // Der Knopf gehört zum Scrollinhalt.
      expect(
        find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.text(S.packGo),
        ),
        findsOneWidget,
      );
      await disposeApp(tester);
    });

    testWidgets(
      'Leere Packliste nach dem Tausch: nur ein Manny, in der Karte',
      (WidgetTester tester) async {
        await pumpToday(tester, fw: swappableFramework(bandOnlyForA: true));
        await tapText(tester, S.trainingStart);
        await tester.pumpAndSettle();
        expect(find.byType(MannyIllustration), findsOneWidget);
        await tapText(tester, S.packSwap);
        await tester.pumpAndSettle();
        expect(find.text(S.packEmptyTitle), findsOneWidget);
        expect(find.byType(MannyIllustration), findsOneWidget);
        expect(
          tester.getSize(find.byType(MannyIllustration)).height,
          CuraSessionDim.mannyPackEmpty,
        );
        await disposeApp(tester);
      },
    );

    testWidgets('Packliste bei 320 dp: kein Manny, nichts abgeschnitten', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester, size: Viewports.small);
      await tapText(tester, S.trainingStart);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(S.packTitle), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Variante und Tausch mit echtem Kandidaten', () {
    testWidgets('Schmerz melden mit Variante: Leichtere Variante', (
      WidgetTester tester,
    ) async {
      final Framework fw = sampleFramework(
        plan0: plan(
          items: <PlanItem>[
            item('a', position: 0, sets: 2, reps: 10),
            item('v', position: 1, sets: 1, reps: 5, easierVariantOf: 'a'),
          ],
        ),
      );
      await pumpToday(tester, fw: fw);
      await startToExercise(tester);
      await tapText(tester, S.reportPain);
      await tester.pumpAndSettle();
      expect(find.text(S.painBodyVariant), findsOneWidget);
      expect(find.text(S.painVariant), findsOneWidget);
      expect(find.text(S.painAbort), findsOneWidget);
      await tapText(tester, S.painVariant);
      await tester.pumpAndSettle();
      expect(find.text(S.painBodyVariant), findsNothing);
      expect(find.text('Übung v'), findsOneWidget);
      expect(find.text(S.variantChip), findsOneWidget);
      expect(find.text('0 / 5'), findsOneWidget);
      expect(r.session.guided!.progress.first.variantUsed, isTrue);
      await disposeApp(tester);
    });

    testWidgets('Packliste: Tauschen über das Sheet, Snackbar und Liste', (
      WidgetTester tester,
    ) async {
      final Framework fw = sampleFramework(
        plan0: plan(
          items: <PlanItem>[
            item('a', position: 0, sets: 3, reps: 10),
            item('b', position: 1, durationSec: 30, sets: 2, pauseSec: 30),
            item('e', position: 2, sets: 30),
            item('f', position: 3, sets: 30),
            item('d', phaseId: 'ph2', position: 4),
          ],
        ),
      );
      await pumpToday(tester, fw: fw);
      await tapText(tester, S.trainingStart);
      await tester.pumpAndSettle();
      expect(find.text(S.packSwap), findsOneWidget);
      expect(find.text(S.packNoSwap), findsNothing);
      // Band betrifft zwei Übungen: das Sheet fragt, welche.
      await tapText(tester, S.packSwap);
      await tester.pumpAndSettle();
      expect(find.text(S.packSwapWhich), findsOneWidget);
      await tapText(tester, 'Übung a');
      await tester.pumpAndSettle();
      expect(find.text(S.packSwapWhich), findsNothing);
      expect(find.text(S.packSwapped('Übung e', 'Übung a')), findsOneWidget);
      expect(find.text(S.packFor('Übung e, Übung b')), findsOneWidget);
      expect(r.session.guided!.items.first.itemId, 'e');
      await disposeApp(tester);
    });
  });

  group('Nachbesserungen K2', () {
    testWidgets('390 dp: „Überspringen“ bricht nicht im Wort, Ort deutsch', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await startToExercise(tester);
      final Size w = tester.getSize(find.text(S.skipExercise));
      final Size p = tester.getSize(find.text(S.pause));
      expect(w.height, p.height);
      expect(find.text('Zuhause'), findsOneWidget);
      expect(find.text('home'), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('200 %: „10 / 10“ bleibt einzeilig innerhalb der Fläche', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester, textScale: 2);
      await startToExercise(tester);
      for (int i = 0; i < 10; i++) {
        await tester.ensureVisible(find.byType(WorkSurface));
        await act(tester, () => tester.tap(find.byType(WorkSurface)));
      }
      final Rect number = tester.getRect(find.text('10 / 10'));
      final Rect surface = tester.getRect(find.byType(WorkSurface));
      expect(number.height, lessThanOrEqualTo(96 * 1.3 + 1));
      expect(number.width, lessThanOrEqualTo(surface.width));
      expect(tester.takeException(), isNull);
      await disposeApp(tester);
    });
  });
}
