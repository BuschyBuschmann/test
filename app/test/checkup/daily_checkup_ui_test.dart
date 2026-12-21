// Tages-Check-up auf Heute (F2-6c1-K; Brief E-V3-9, UI-L5-1 bis -35): echte
// `CuraApp` mit Sitzung und `FakePatientBackend`. Karte, Sheet mit sechs
// Fragen, „Heute nicht“ mit „Rückgängig“, fester Warnzeichen-Hinweis,
// Kürzungsanzeige in Heute A und D, Demo-Modus und Neustart.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/daily_checkup_draft.dart';
import 'package:curaone/logic/display_settings.dart' as ds;
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/state/display_controller.dart';
import 'package:curaone/ui/checkup/checkup_entry_card.dart';
import 'package:curaone/ui/checkup/daily_checkup_sheet.dart';
import 'package:curaone/ui/components/manny_bubble.dart';
import 'package:curaone/ui/components/notice_card.dart';
import 'package:curaone/ui/components/pain_slider.dart';
import 'package:curaone/theme/cura_component_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/app_harness.dart';
import '../support/backend_rig.dart';
import '../support/controller_harness.dart';
import '../support/pump_app.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

DailyCheckupDraft answered({
  int pain = 2,
  int swelling = 0,
  int mood = 4,
  int dayOffset = 0,
}) =>
    DailyCheckupDraft.start(d0.addDays(dayOffset))
        .withWellbeing(4)
        .withPain(pain)
        .withSwelling(swelling)
        .withMotivation(3)
        .withLimitations(DailyLimitation.mild)
        .withMood(mood);

void main() {
  late Rig r;

  Future<void> pumpToday(
    WidgetTester tester, {
    bool cards = false,
    Size size = Viewports.phone,
    double textScale = 1,
    bool settle = true,
    Future<void> Function()? before,
    Future<void> Function()? afterRestart,
  }) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.runAsync(() async {
      r = Rig();
      await r.bind();
      await r.controller.idle;
      if (before != null) await before();
      await r.restart();
      if (afterRestart != null) await afterRestart();
    });
    addTearDown(() => r.dispose());
    await pumpCura(
      tester,
      r.controller,
      session: r.session,
      display: cards
          ? (DisplayController()..setTodayView(ds.TodayView.cards))
          : null,
      size: size,
      textScale: textScale,
      settle: settle,
    );
  }

  Future<void> act(WidgetTester tester, Future<void> Function() tap) async {
    await tap();
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      act(tester, () async {
        await tester.ensureVisible(find.text(text).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(text).first);
      });

  Future<void> tapLabel(WidgetTester tester, String label) =>
      act(tester, () async {
        await tester.tap(find.bySemanticsLabel(label).first);
      });

  /// Antwortet über die Sitzung (nicht über die Oberfläche), liefert aus und
  /// baut Heute neu auf.
  Future<void> submitViaSession(
    WidgetTester tester,
    DailyCheckupDraft draft,
  ) async {
    await tester.runAsync(() async {
      await r.session.submitDailyCheckup(draft);
      for (int i = 0; i < 10; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      await r.session.drainNow();
      for (int i = 0; i < 10; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    });
    await tester.pumpAndSettle();
  }

  int submits() => <OutboxEntry>[
    ...r.backend.sent,
    ...r.session.sender.outbox.entries,
  ].where((OutboxEntry e) => e.kind == OutboxKind.dailyCheckupSubmit).length;

  Future<void> answerQuestion(WidgetTester tester, int q) async {
    switch (q) {
      case 1 || 4 || 6:
        await tapText(tester, 'okay');
      case 2:
        await tapLabel(tester, S.dcPainPlus);
        await tapLabel(tester, S.dcPainPlus);
      case 3 || 5:
        await tapText(tester, S.dcLevelMild);
    }
  }

  Finder noticeWith(String title) =>
      find.byWidgetPredicate((Widget w) => w is NoticeCard && w.title == title);

  group('Karte und Sheet', () {
    testWidgets('Heute A: Karte mit Titel, „6 kurze Fragen“, „Los“, „Heute '
        'nicht“', (WidgetTester tester) async {
      await pumpToday(tester);
      expect(find.byType(CheckupEntryCard), findsOneWidget);
      expect(find.text(S.dcEntryTitle), findsOneWidget);
      expect(find.text(S.checkupCount), findsOneWidget);
      expect(find.text(S.checkupGo), findsOneWidget);
      expect(find.text(S.checkupSkip), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Sheet: Weiter ohne Antwort tut nichts, Zurück behält die '
        'Antwort, Fertig sendet genau einmal, Snackbar „Gespeichert“', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await tapText(tester, S.checkupGo);
      expect(find.byType(DailyCheckupSheet), findsOneWidget);
      expect(find.text(S.dcQuestion1), findsOneWidget);
      expect(find.text(S.dcBack), findsNothing);
      // Ohne Antwort: Weiter ist gesperrt, der Hinweis steht da.
      await tapText(tester, S.dcNext);
      expect(find.text(S.dcQuestion1), findsOneWidget);
      expect(find.text(S.dcQuestion2), findsNothing);

      await answerQuestion(tester, 1);
      await tapText(tester, S.dcNext);
      expect(find.text(S.dcQuestion2), findsOneWidget);
      expect(find.byType(PainSlider), findsOneWidget);
      // Zurück: Frage 1 mit gewählter Kachel.
      await tapText(tester, S.dcBack);
      expect(find.text(S.dcQuestion1), findsOneWidget);
      expect(
        find.bySemanticsLabel(S.ratingLabel('okay', 3, true)),
        findsOneWidget,
      );
      await tapText(tester, S.dcNext);
      for (int q = 2; q <= 6; q++) {
        await answerQuestion(tester, q);
        await tapText(tester, q == 6 ? S.dcFinish : S.dcNext);
      }
      expect(find.byType(DailyCheckupSheet), findsNothing);
      expect(submits(), 1);
      expect(find.text(S.cuSaved), findsOneWidget);
      expect(find.text(S.checkupDone), findsOneWidget);
      expect(find.text(S.checkupGo), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('X behält den Entwurf im Speicher: „Frage 2 von 6“ und '
        '„Weiter“, die Antwort bleibt', (WidgetTester tester) async {
      await pumpToday(tester);
      await tapText(tester, S.checkupGo);
      await answerQuestion(tester, 1);
      await tapText(tester, S.dcNext);
      await act(
        tester,
        () => tester.tap(
          find.descendant(
            of: find.byType(DailyCheckupSheet),
            matching: find.bySemanticsLabel(S.close),
          ),
        ),
      );
      expect(find.byType(DailyCheckupSheet), findsNothing);
      expect(submits(), 0);
      expect(find.text(S.dcEntryProgress(2)), findsOneWidget);
      expect(find.text(S.dcEntryContinue), findsOneWidget);
      await tapText(tester, S.dcEntryContinue);
      expect(find.text(S.dcQuestion2), findsOneWidget);
      await tapText(tester, S.dcBack);
      expect(
        find.bySemanticsLabel(S.ratingLabel('okay', 3, true)),
        findsOneWidget,
      );
      await disposeApp(tester);
    });

    testWidgets('Fragen 3 und 5: eine Wahl bleibt gewählt (nicht abwählbar)', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await tapText(tester, S.checkupGo);
      await answerQuestion(tester, 1);
      await tapText(tester, S.dcNext);
      await answerQuestion(tester, 2);
      await tapText(tester, S.dcNext);
      expect(find.text(S.dcQuestion3), findsOneWidget);
      await tapText(tester, S.dcLevelMild);
      await tapText(tester, S.dcLevelMild);
      await tapText(tester, S.dcNext);
      expect(find.text(S.dcQuestion4), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Höhe des Skalenbereichs: dailyScaleAreaMinHeight nicht unter '
        'der gemessenen Höhe (alle sechs Fragen, 100 %)', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await tapText(tester, S.checkupGo);
      final Finder area = find.byWidgetPredicate(
        (Widget w) =>
            w is ConstrainedBox &&
            w.constraints.minHeight == CuraCheckupDim.dailyScaleAreaMinHeight,
      );
      final List<double> heights = <double>[];
      for (int q = 1; q <= 6; q++) {
        expect(area, findsOneWidget, reason: 'Frage $q: fester Footer');
        heights.add(tester.getSize(area).height);
        if (q == 6) break;
        await answerQuestion(tester, q);
        await tapText(tester, S.dcNext);
      }
      // Wächst eine Frage über die Mindesthöhe, springen die Fußknöpfe beim
      // Fragewechsel: alle Fragen haben genau die Mindesthöhe.
      expect(
        heights,
        everyElement(CuraCheckupDim.dailyScaleAreaMinHeight),
        reason: 'gemessene Höhen je Frage: $heights',
      );
      await disposeApp(tester);
    });
  });

  group('Heute nicht', () {
    testWidgets('Karte weg, Snackbar mit „Rückgängig“; Rückgängig bringt die '
        'Karte zurück; nichts gesendet', (WidgetTester tester) async {
      await pumpToday(tester);
      await tapText(tester, S.checkupSkip);
      expect(find.byType(CheckupEntryCard), findsNothing);
      expect(find.text(S.dcSkippedSnack), findsOneWidget);
      expect(find.text(S.undo), findsOneWidget);
      expect(submits(), 0);
      await tapText(tester, S.undo);
      expect(find.byType(CheckupEntryCard), findsOneWidget);
      expect(find.text(S.checkupGo), findsOneWidget);
      expect(submits(), 0);
      await disposeApp(tester);
    });
  });

  group('Fester Warnzeichen-Hinweis', () {
    Future<void> expectNotice(WidgetTester tester) async {
      expect(noticeWith(S.warnTitle), findsOneWidget);
      expect(find.text(S.warnBody), findsOneWidget);
      // Nicht wegklickbar: kein Schließen im Hinweis.
      expect(
        find.descendant(
          of: noticeWith(S.warnTitle),
          matching: find.bySemanticsLabel(S.close),
        ),
        findsNothing,
      );
      // Oben bei den Hinweisen: vor der Übungsliste.
      expect(
        tester.getTopLeft(noticeWith(S.warnTitle)).dy,
        lessThan(tester.getTopLeft(find.text('Übung a').first).dy),
      );
    }

    for (final bool cards in <bool>[false, true]) {
      final String view = cards ? 'Heute D' : 'Heute A';
      testWidgets('$view: Schmerz 7 zeigt den Hinweis erst nach dem Senden', (
        WidgetTester tester,
      ) async {
        await pumpToday(tester, cards: cards);
        expect(noticeWith(S.warnTitle), findsNothing);
        await submitViaSession(tester, answered(pain: 7));
        await expectNotice(tester);
        await disposeApp(tester);
      });
    }

    testWidgets('Schwellung stark: Hinweis, gleicher Text', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await submitViaSession(tester, answered(swelling: 3));
      await expectNotice(tester);
      await disposeApp(tester);
    });

    testWidgets('Schmerzanstieg um 3 gegenüber gestern: Hinweis', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        before: () async {
          await r.backend.send(
            dailyCheckupEntry(
              entryId: 'pre-1',
              now: DateTime.utc(2026, 10, 6),
              checkupId: 'pre-1',
              localDay: d0.addDays(-1),
              pain: 1,
              wellbeing: 4,
              motivation: 3,
              swelling: 0,
              limitations: 'none',
              mood: 4,
            ),
          );
        },
      );
      await submitViaSession(tester, answered(pain: 4));
      await expectNotice(tester);
      await disposeApp(tester);
    });

    testWidgets('niedrige Werte und Stimmung: kein Hinweis', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await submitViaSession(tester, answered(pain: 3, mood: 1));
      expect(noticeWith(S.warnTitle), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('bleibt nach Neustart bis Tagesende, am nächsten Tag weg', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await submitViaSession(tester, answered(pain: 8));
      await expectNotice(tester);
      await tester.runAsync(() => r.restart());
      await disposeApp(tester);
      await pumpCura(tester, r.controller, session: r.session);
      await expectNotice(tester);
      await disposeApp(tester);
    });
  });

  group('Kürzung', () {
    for (final bool cards in <bool>[false, true]) {
      final String view = cards ? 'Heute D' : 'Heute A';
      testWidgets('$view: Schmerz 8 zeigt Hinweis mit Minuten, Chip und „x '
          'statt y“', (WidgetTester tester) async {
        await pumpToday(tester, cards: cards);
        expect(noticeWith(S.shortTitle), findsNothing);
        await submitViaSession(tester, answered(pain: 8));
        expect(noticeWith(S.shortTitle), findsOneWidget);
        expect(find.textContaining('statt'), findsWidgets);
        expect(find.text(S.shortChip), findsWidgets);
        expect(
          find.textContaining('Weil dein Schmerz heute höher ist'),
          findsOneWidget,
        );
        await disposeApp(tester);
      });
    }

    testWidgets('Detail: Zeile mit den Planwerten', (
      WidgetTester tester,
    ) async {
      await pumpToday(tester);
      await submitViaSession(tester, answered(pain: 8));
      await tapText(tester, 'Übung a');
      expect(find.textContaining('Heute gekürzt'), findsOneWidget);
      expect(find.textContaining('Dein Physio hat'), findsOneWidget);
      await disposeApp(tester);
    });

    testWidgets('Schmerz 5: keine Kürzung', (WidgetTester tester) async {
      await pumpToday(tester);
      await submitViaSession(tester, answered(pain: 5));
      expect(noticeWith(S.shortTitle), findsNothing);
      expect(find.text(S.shortChip), findsNothing);
      await disposeApp(tester);
    });
  });

  group('Neustart (UI-L5-6)', () {
    testWidgets('weggeklickt: nach dem Neustart in keinem Frame eine Karte', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        settle: false,
        afterRestart: () async {
          await r.session.start();
          await r.session.dismissDailyCheckup();
          await r.restart();
        },
      );
      for (int i = 0; i < 5; i++) {
        expect(find.byType(CheckupEntryCard), findsNothing, reason: 'Frame $i');
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      expect(find.byType(CheckupEntryCard), findsNothing);
      await disposeApp(tester);
    });

    testWidgets('gesendet: nach dem Neustart in keinem Frame „Los“', (
      WidgetTester tester,
    ) async {
      await pumpToday(
        tester,
        settle: false,
        afterRestart: () async {
          await r.session.start();
          await r.session.submitDailyCheckup(answered());
          await r.session.drainNow();
          await r.restart();
        },
      );
      for (int i = 0; i < 5; i++) {
        expect(find.text(S.checkupGo), findsNothing, reason: 'Frame $i');
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      expect(find.text(S.checkupGo), findsNothing);
      await disposeApp(tester);
    });
  });

  group('Demo-Modus', () {
    testWidgets('ohne Sitzung: keine Tages-Karte, kein Hinweis, keine '
        'Kürzung', (WidgetTester tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final Harness h = (await tester.runAsync(() => Harness.onboarded()))!;
      addTearDown(h.dispose);
      await pumpCura(tester, h.controller);
      expect(find.text(S.dcEntryTitle), findsNothing);
      expect(noticeWith(S.warnTitle), findsNothing);
      expect(noticeWith(S.shortTitle), findsNothing);
      expect(find.text(S.shortChip), findsNothing);
      await disposeApp(tester);
    });
  });

  // UI-L5-22 / UI-L5-23: die Stimmung (Frage 6) löst nichts aus.
  group('Stimmung ohne Folgen', () {
    /// Alle sichtbaren Texte (nur `Text`, sortiert, ohne Wiederholungen).
    Set<String> visibleTexts(WidgetTester tester) => <String>{
      for (final Element e in find.byType(Text).evaluate())
        if ((e.widget as Text).data != null) (e.widget as Text).data!,
    };

    final List<String> moodWords = <String>[
      S.rating1,
      S.rating2,
      S.rating3,
      S.rating4,
      S.rating5,
    ];

    // Je Wert ein eigener Lauf (eine Sitzung je Test); der letzte Test
    // vergleicht die gemerkten Stände. Die Tests laufen in dieser Reihenfolge.
    final List<Set<String>> shown = <Set<String>>[];
    final List<List<int>> cards = <List<int>>[];
    for (int mood = 1; mood <= 5; mood++) {
      testWidgets('Stimmung $mood: Ablauf nach Frage 6 und Heute', (
        WidgetTester tester,
      ) async {
        await pumpToday(tester);
        await tapText(tester, S.checkupGo);
        for (int q = 1; q <= 5; q++) {
          await answerQuestion(tester, q);
          await tapText(tester, S.dcNext);
        }
        await tapText(tester, moodWords[mood - 1]);
        await tapText(tester, S.dcFinish);
        expect(find.byType(DailyCheckupSheet), findsNothing);
        expect(submits(), 1);
        shown.add(visibleTexts(tester));
        cards.add(<int>[
          find.byType(NoticeCard).evaluate().length,
          find.byType(CheckupEntryCard).evaluate().length,
          find.byType(MannyBubble).evaluate().length,
        ]);
        expect(noticeWith(S.warnTitle), findsNothing);
        await disposeApp(tester);
      });
    }

    test('Stimmung 1 bis 5: identische Texte und Karten', () {
      expect(shown, hasLength(5));
      for (int i = 1; i < 5; i++) {
        expect(shown[i], shown[0], reason: 'Texte bei Stimmung ${i + 1}');
        expect(cards[i], cards[0], reason: 'Karten bei Stimmung ${i + 1}');
      }
    });

    final List<Set<String>> added = <Set<String>>[];
    for (int day = 0; day < 5; day++) {
      testWidgets('sehr schlechter Tag ${day + 1} von 5: nichts Neues', (
        WidgetTester tester,
      ) async {
        await pumpToday(tester, before: () async => r.clock.advanceDays(day));
        final Set<String> before = visibleTexts(tester);
        await submitViaSession(
          tester,
          answered(pain: 2, mood: 1, dayOffset: day),
        );
        added.add(visibleTexts(tester).difference(before));
        expect(noticeWith(S.warnTitle), findsNothing);
        expect(noticeWith(S.shortTitle), findsNothing);
        expect(find.byType(MannyBubble), findsNothing);
        await disposeApp(tester);
      });
    }

    test('fünf sehr schlechte Tage: überall dieselben neuen Texte', () {
      expect(added, hasLength(5));
      for (int i = 1; i < 5; i++) {
        expect(added[i], added[0], reason: 'Neue Texte an Tag ${i + 1}');
      }
    });
  });
}
