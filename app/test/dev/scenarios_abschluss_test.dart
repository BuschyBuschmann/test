// Szenarien `ab-*` und `cn-*` (F2-5c3): jedes Szenario zeigt den Zustand, den
// sein Name und die Ergänzung 4 des Briefs (Abschnitte 6 bis 8) verlangen. Die
// Szenarien laufen über die echten Wege (Session bis zum Ende, „Fertig für
// heute“, Gesichter, Details, „Speichern“, „Später“); nur die Uhr
// (`previewAdvance`) und der Versand des Check-ups (`CheckupSendSeed`) sind
// vorbereitet.
import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/dev/scenarios.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/ui/components/status_chip.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/pump_app.dart';

void main() {
  Future<void> expectTexts(
    WidgetTester tester,
    String id, {
    List<String> shown = const <String>[],
    List<String> absent = const <String>[],
    List<String> hidden = const <String>[],
    Size size = Viewports.phone,
  }) async {
    setViewport(tester, size);
    await tester.pumpWidget(PreviewApp(config: PreviewConfig(scenarioId: id)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: id);
    for (final String t in shown) {
      expect(find.text(t), findsWidgets, reason: '$id zeigt "$t"');
    }
    for (final String t in absent) {
      expect(find.text(t), findsNothing, reason: '$id zeigt "$t" nicht');
    }
    // Reserviert, aber nicht sichtbar (z. B. der Hinweis zur Pflichtfrage).
    for (final String t in hidden) {
      expect(
        find.text(t).hitTestable(),
        findsNothing,
        reason: '$id zeigt "$t" nicht',
      );
    }
    await disposeApp(tester);
  }

  test('alle ab- und cn-Kennungen sind registriert', () {
    final List<String> ab = <String>[
      for (final Scenario s in kScenarios)
        if (s.id.startsWith('ab-')) s.id,
    ];
    final List<String> cn = <String>[
      for (final Scenario s in kScenarios)
        if (s.id.startsWith('cn-')) s.id,
    ];
    expect(ab, hasLength(8));
    expect(cn, hasLength(13));
    expect(<String>{...ab, ...cn}, hasLength(21));
  });

  group('Abschluss', () {
    testWidgets('geführte Session: drei Zellen mit Zeit, Übungen, Streak', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'ab-guided',
        shown: <String>[
          S.doneTitle,
          S.statTime,
          '18',
          S.statExercises,
          S.ofN(3),
          S.statStreak,
          '13',
          S.toCheckup,
          S.later,
        ],
      );
    });

    testWidgets('1 von 3 nach Überspringen: Titel bleibt „Geschafft“', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'ab-guided-partial',
        shown: <String>[S.doneTitle, S.statTime, S.ofN(3), S.toCheckup],
      );
    });

    testWidgets('„Fertig für heute“: keine Zelle Zeit', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'ab-today-all',
        shown: <String>[S.doneTitle, S.statExercises, S.statStreak],
        absent: <String>[S.statTime],
      );
    });

    testWidgets('„Fertig für heute“ vorzeitig: 1 von 3, „Geschafft“', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'ab-today-early',
        shown: <String>[S.doneTitle, S.ofN(3), S.toCheckup],
        absent: <String>[S.statTime],
      );
    });

    testWidgets('Streak 1 und Wochenziel mit „Als Nächstes“', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'ab-streak-one',
        shown: <String>[S.statStreak, '1', S.nextUnit('Trainingstag 3')],
      );
    });

    testWidgets('Wochenziel geschafft mit Stern', (WidgetTester tester) async {
      await expectTexts(
        tester,
        'ab-week-goal',
        shown: <String>[S.weekGoalDone, S.weekGoalLine(4, 4)],
      );
    });

    testWidgets('Phase geschafft mit Pokal', (WidgetTester tester) async {
      await expectTexts(
        tester,
        'ab-phase-done',
        shown: <String>[S.phaseDone(2), S.doneTitle],
      );
    });

    testWidgets('Return to Sport geschafft', (WidgetTester tester) async {
      await expectTexts(
        tester,
        'ab-rts',
        shown: <String>[S.bossDone, S.doneTitle],
      );
    });
  });

  group('Check-up Sheet', () {
    testWidgets('leer: Speichern gesperrt, Hinweis „Wähle zuerst …“', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'cn-empty',
        shown: <String>[
          S.checkupQuestion,
          S.rating1,
          S.rating5,
          S.cuDetails,
          S.cuNeedRating,
          S.cuSave,
        ],
        absent: <String>[S.selectedValue(S.rating4)],
      );
    });

    testWidgets('Gesicht gewählt: „Ausgewählt: gut“, kein Hinweis', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'cn-rating',
        shown: <String>[S.selectedValue(S.rating4), S.cuSave],
        absent: <String>['Kniebeuge am Stuhl'],
        hidden: <String>[S.cuNeedRating],
      );
    });

    testWidgets('Details offen: Vierfachwahl und „Gewicht erhöht“', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'cn-details',
        shown: <String>[
          'Kniebeuge am Stuhl',
          'Wandsitzen',
          'Wadendehnung',
          S.diffEasy,
          S.diffRight,
          S.diffHard,
          S.diffPain,
          S.weightIncreased,
        ],
      );
    });

    testWidgets('Antworten gesetzt: Gewicht erhöht „An“', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'cn-details-set',
        shown: <String>[S.weightIncreased, S.switchOn],
      );
    });

    testWidgets('übersprungene Übungen: Gründe als Zeilen', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'cn-skipped',
        shown: <String>[
          S.cuSkipped,
          S.cuWhySkipped,
          S.skipTime,
          S.skipMaterial,
          S.skipOther,
        ],
      );
    });

    testWidgets('Schmerz-Vorbelegung öffnet die Details von selbst', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'cn-pain-prefill',
        shown: <String>[
          'Kniebeuge am Stuhl leicht',
          S.diffPain,
          S.cuNeedRating,
        ],
      );
    });

    testWidgets('Weg „Fertig für heute“: nur die erledigte Übung', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'cn-today-details',
        shown: <String>['Kniebeuge am Stuhl', S.weightIncreased],
        absent: <String>[S.cuSkipped, S.cuWhySkipped],
      );
    });
  });

  group('Eintrag auf Heute', () {
    testWidgets('„Später“: Karte mit „Los“ (A)', (WidgetTester tester) async {
      await expectTexts(
        tester,
        'cn-entry-offered',
        shown: <String>[S.cuEntryTitle, S.cuEntryLine, S.checkupGo],
        absent: <String>[S.checkupDone],
      );
    });

    testWidgets('„Später“: Karte mit „Los“ (D)', (WidgetTester tester) async {
      await expectTexts(
        tester,
        'cn-entry-offered-d',
        shown: <String>[S.cuEntryTitle, S.checkupGo],
      );
    });

    testWidgets('gespeichert: „Check-up erledigt“, Gesendet (A und D)', (
      WidgetTester tester,
    ) async {
      for (final String id in <String>['cn-saved', 'cn-saved-d']) {
        await expectTexts(
          tester,
          id,
          shown: <String>[S.checkupDone, StatusChip.labelFor(StatusKind.sent)],
          absent: <String>[S.cuEntryTitle],
        );
      }
    });

    testWidgets('wird gesendet', (WidgetTester tester) async {
      await expectTexts(
        tester,
        'cn-entry-sending',
        shown: <String>[S.checkupDone, StatusChip.labelFor(StatusKind.sending)],
      );
    });

    testWidgets('wartet auf Verbindung', (WidgetTester tester) async {
      await expectTexts(
        tester,
        'cn-entry-waiting',
        shown: <String>[S.checkupDone, StatusChip.labelFor(StatusKind.waiting)],
      );
    });
  });
}
