// Szenarien `se-*` (F2-5b3): jedes Szenario zeigt den Zustand, den sein Name
// und der Brief E-V3-8 verlangen. Die Szenarien laufen über die echten Wege
// (Tipps auf „Training starten“, Zähler, „Start“, „Pause“ …); nur die Zeit
// (`previewAdvance`) und die gespeicherte Session (`se-today-resume*`) sind
// vorbereitet.
import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/dev/scenarios.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/ui/components/cura_buttons.dart';
import 'package:curaone/ui/components/probe_keys.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/pump_app.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    String id, {
    Size size = Viewports.phone,
    double scale = 1,
  }) async {
    setViewport(tester, size);
    await tester.pumpWidget(
      PreviewApp(
        config: PreviewConfig(scenarioId: id, textScale: scale),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> expectTexts(
    WidgetTester tester,
    String id, {
    List<String> shown = const <String>[],
    List<String> absent = const <String>[],
  }) async {
    await show(tester, id);
    expect(tester.takeException(), isNull, reason: id);
    for (final String t in shown) {
      expect(find.text(t), findsWidgets, reason: '$id zeigt "$t"');
    }
    for (final String t in absent) {
      expect(find.text(t), findsNothing, reason: '$id zeigt "$t" nicht');
    }
    await disposeApp(tester);
  }

  test('alle se-Kennungen sind registriert', () {
    final List<String> ids = <String>[
      for (final Scenario s in kScenarios)
        if (s.id.startsWith('se-')) s.id,
    ];
    expect(ids, hasLength(25));
    expect(ids.toSet(), hasLength(25));
  });

  group('Heute mit Start und Fortsetzen', () {
    testWidgets('A: „Training starten“ in der Startleiste, mit Marker', (
      WidgetTester tester,
    ) async {
      await show(tester, 'se-today-start');
      expect(find.text(S.trainingStart), findsOneWidget);
      expect(find.text(S.openExercises(3)), findsOneWidget);
      expect(find.byKey(ProbeKeys.primary), findsOneWidget);
      expect(find.byKey(ProbeKeys.primaryRow), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('A: gespeicherte Session, „Training fortsetzen“ mit Meta', (
      WidgetTester tester,
    ) async {
      await show(tester, 'se-today-resume');
      expect(find.text(S.resumeTraining), findsOneWidget);
      expect(find.text(S.exerciseOfN(2, 3)), findsOneWidget);
      expect(find.text(S.trainingStart), findsNothing);
      expect(find.byKey(ProbeKeys.primary), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('D: Start und Fortsetzen auf der Karte', (
      WidgetTester tester,
    ) async {
      await show(tester, 'se-today-start-d');
      expect(find.text(S.trainingStart), findsOneWidget);
      await disposeApp(tester);
      await show(tester, 'se-today-resume-d');
      expect(find.text(S.resumeTraining), findsOneWidget);
      expect(find.text(S.trainingStart), findsNothing);
      await disposeApp(tester);
    });
  });

  group('Packliste', () {
    testWidgets('se-pack: zwei Zeilen, „Los geht’s“ immer aktiv', (
      WidgetTester tester,
    ) async {
      await show(tester, 'se-pack');
      expect(find.text(S.packTitle), findsOneWidget);
      expect(find.text('Stuhl'), findsOneWidget);
      expect(find.text('Handtuch'), findsOneWidget);
      expect(
        find.text(S.packFor('Kniebeuge am Stuhl, Wandsitzen')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<PrimaryButton>(find.widgetWithText(PrimaryButton, S.packGo))
            .onPressed,
        isNotNull,
      );
      await disposeApp(tester);
    });

    testWidgets(
      'se-pack-checked: Stuhl abgehakt, keine „Übung tauschen“ dort',
      (WidgetTester tester) async {
        await show(tester, 'se-pack-checked');
        expect(find.text(S.packSwap), findsOneWidget);
        await disposeApp(tester);
      },
    );

    testWidgets('se-pack-swapped / se-pack-empty: Snackbar „Getauscht“', (
      WidgetTester tester,
    ) async {
      await show(tester, 'se-pack-swapped');
      expect(find.text(S.packSwapped('Brücke', 'Wandsitzen')), findsOneWidget);
      await disposeApp(tester);
      await show(tester, 'se-pack-empty');
      expect(find.text(S.packEmptyTitle), findsOneWidget);
      expect(find.text(S.packEmptyLine), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('se-swap-sheet: beide Übungen zur Wahl', (
      WidgetTester tester,
    ) async {
      await show(tester, 'se-swap-sheet');
      expect(find.text(S.packSwapWhich), findsOneWidget);
      expect(find.text('3 × 12 Wdh.'), findsOneWidget);
      await disposeApp(tester);
    });
  });

  group('Übungen', () {
    testWidgets('Zählen: 0, laufend, Ziel erreicht', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'se-count-0',
        shown: <String>['0 / 12', S.counterFirstHint, S.setOfN(1, 3)],
      );
      await expectTexts(
        tester,
        'se-count-run',
        shown: <String>['5 / 12'],
        absent: <String>[S.counterFirstHint, S.counterGoal],
      );
      await expectTexts(
        tester,
        'se-count-goal',
        shown: <String>['12 / 12', S.counterGoal],
      );
    });

    testWidgets('Satzpause: 12 s nach „Satz fertig“ noch 0:48', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'se-rest',
        shown: <String>[
          S.restTitle,
          '0:48',
          S.restSetDone(1, 3),
          S.restNext(2, 3),
          S.restSkip,
          '0:12',
        ],
      );
    });

    testWidgets('Zeit: bereit, läuft, letzte 10 s', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'se-time-ready',
        shown: <String>[S.timeKind, '0:30', S.timerReady, S.timerStart],
      );
      await expectTexts(
        tester,
        'se-time-run',
        shown: <String>['0:18', S.timerRunning, S.setDone],
        absent: <String>[S.timerStart],
      );
      await expectTexts(
        tester,
        'se-time-ten',
        shown: <String>['0:08', S.timerTenLeft],
      );
    });

    testWidgets('Übung ohne Zahl und „Übung geschafft“', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'se-sets-only',
        shown: <String>[S.setsKind, '0 / 2', S.setsOnlyHint],
      );
      await expectTexts(
        tester,
        'se-done',
        shown: <String>[S.exerciseDoneTitle, S.continueNext],
      );
    });

    testWidgets('Pausiert: Zähler und Zeit bleiben stehen', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'se-paused',
        shown: <String>[S.pausedTitle, '3 / 12', S.pausedLine, S.resume],
        absent: <String>[S.pause],
      );
      await expectTexts(
        tester,
        'se-paused-time',
        shown: <String>[S.pausedTitle, '0:18', S.resume],
      );
    });

    testWidgets('„Training beenden?“ mit und ohne Erledigtes', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'se-end-none',
        shown: <String>[S.endTitle, S.endBodyNone, S.endContinue, S.endConfirm],
        absent: <String>[S.endBodyDone],
      );
      await expectTexts(
        tester,
        'se-end-done',
        shown: <String>[S.endTitle, S.endBodyDone],
        absent: <String>[S.endBodyNone],
      );
    });

    testWidgets('Schmerz melden: mit und ohne Variante, nach der Wahl', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'se-pain-variant',
        shown: <String>[S.painBodyVariant, S.painVariant, S.painAbort],
      );
      await expectTexts(
        tester,
        'se-pain-none',
        shown: <String>[S.painBodyNone, S.painAbort],
        absent: <String>[S.painVariant],
      );
      await expectTexts(
        tester,
        'se-variant',
        shown: <String>[S.variantChip, '0 / 10', 'Kniebeuge am Stuhl leicht'],
      );
    });
  });
}
