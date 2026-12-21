// Szenarien `dc-*`, `kz-*` und `fq-*` (F2-6d): jedes Szenario zeigt den
// Zustand, den sein Name und die Ergänzung 5 des Briefs verlangen. Die
// Szenarien laufen über die echten Wege (Karte, Sheet mit Gesichtern, Regler
// und Vierfachwahl, „Heute nicht“, Profil-Zeile, Textfeld); nur der Ausgang
// des Versands, die Fragen am Server und der Tageswechsel sind vorbereitet.
import 'package:curaone/dev/preview_app.dart';
import 'package:curaone/dev/scenarios.dart';
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/date_format.dart';
import 'package:curaone/ui/components/stale_notice.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/pump_app.dart';

/// Kurzform des Datums wie die Zeilen der Fragenliste („7. Okt.“).
String _short(int day, int month) =>
    formatDateShort(LocalDay(2026, month, day), currentYear: 2026);

void main() {
  Future<void> show(
    WidgetTester tester,
    String id, {
    Size size = Viewports.phone,
    bool loops = false,
  }) async {
    setViewport(tester, size);
    await tester.pumpWidget(PreviewApp(config: PreviewConfig(scenarioId: id)));
    if (loops) {
      // Dauerschleife: viele kleine Frames (das Skript braucht je Schritt
      // einige), kein Settle.
      await tester.pump();
      for (int i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    } else {
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull, reason: id);
  }

  Future<void> expectTexts(
    WidgetTester tester,
    String id, {
    List<String> shown = const <String>[],
    List<String> absent = const <String>[],
    Size size = Viewports.phone,
    bool loops = false,
  }) async {
    await show(tester, id, size: size, loops: loops);
    // Die Meta-Zeilen tragen ein geschütztes Leerzeichen vor „Min“.
    String norm(String x) => x.replaceAll(RegExp('[\u00A0\u202F]'), ' ');
    Finder has(String t) => find.byWidgetPredicate(
      (Widget w) =>
          (w is Text &&
              norm(w.data ?? w.textSpan?.toPlainText() ?? '')
                  .contains(norm(t))) ||
          (w is RichText && norm(w.text.toPlainText()).contains(norm(t))),
    );
    for (final String t in shown) {
      expect(has(t), findsWidgets, reason: '$id zeigt "$t"');
    }
    for (final String t in absent) {
      expect(
        find.textContaining(t),
        findsNothing,
        reason: '$id zeigt "$t" nicht',
      );
    }
    await disposeApp(tester);
  }

  List<String> idsWith(String prefix) => <String>[
    for (final Scenario s in kScenarios)
      if (s.id.startsWith(prefix)) s.id,
  ];

  test('alle dc-, kz- und fq-Kennungen sind registriert', () {
    expect(idsWith('dc-'), hasLength(28));
    expect(idsWith('kz-'), hasLength(9));
    expect(idsWith('fq-'), hasLength(15));
  });

  group('Tages-Check-up: Karte', () {
    for (final String id in <String>['dc-entry', 'dc-entry-d']) {
      testWidgets('$id: Titel, „6 kurze Fragen“, „Heute nicht“, „Los“', (
        WidgetTester tester,
      ) async {
        await expectTexts(
          tester,
          id,
          shown: <String>[S.dcEntryTitle, S.checkupCount, 'Heute nicht', 'Los'],
          absent: <String>[S.warnTitle, S.shortTitle],
        );
      });
    }

    for (final String id in <String>['dc-begun', 'dc-begun-d']) {
      testWidgets('$id: „Frage 3 von 6“ und „Weiter“', (
        WidgetTester tester,
      ) async {
        await expectTexts(
          tester,
          id,
          shown: <String>[S.dcEntryProgress(3), S.dcEntryContinue],
          absent: <String>[S.checkupCount],
        );
      });
    }

    testWidgets('dc-sending, dc-waiting, dc-sent: Chip der Zeile „erledigt“', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'dc-sending',
        shown: <String>[S.checkupDone, 'Wird gesendet'],
        absent: <String>[S.dcEntryTitle],
      );
      await expectTexts(
        tester,
        'dc-waiting',
        shown: <String>[
          S.checkupDone,
          'Wartet auf Verbindung',
          S.dcOfflineLine,
        ],
      );
      await expectTexts(
        tester,
        'dc-waiting-d',
        shown: <String>[
          S.checkupDone,
          'Wartet auf Verbindung',
          S.dcOfflineLine,
        ],
      );
      await expectTexts(
        tester,
        'dc-sent',
        shown: <String>[S.checkupDone, 'Gesendet'],
        absent: <String>[S.dcOfflineLine, S.warnTitle],
      );
      await expectTexts(
        tester,
        'dc-sent-d',
        shown: <String>[S.checkupDone, 'Gesendet'],
      );
    });
  });

  group('Tages-Check-up: Sheet', () {
    final Map<int, String> questions = <int, String>{
      1: S.dcQuestion1,
      2: S.dcQuestion2,
      3: S.dcQuestion3,
      4: S.dcQuestion4,
      5: S.dcQuestion5,
      6: S.dcQuestion6,
    };
    const Map<String, int> number = <String, int>{
      'dc-q1-empty': 1,
      'dc-q1': 1,
      'dc-q2-empty': 2,
      'dc-q2': 2,
      'dc-q2-high': 2,
      'dc-q3-empty': 3,
      'dc-q3': 3,
      'dc-q4': 4,
      'dc-q5': 5,
      'dc-q6': 6,
    };
    for (final MapEntry<String, int> e in number.entries) {
      testWidgets('${e.key}: Frage ${e.value} von 6', (
        WidgetTester tester,
      ) async {
        await expectTexts(
          tester,
          e.key,
          shown: <String>[S.dcEntryProgress(e.value), questions[e.value]!],
        );
      });
    }

    testWidgets('Schmerzregler: vor der Wahl, 3, 8', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'dc-q2-empty',
        shown: <String>[S.dcPainNone, S.dcNext, S.dcBack],
      );
      await expectTexts(tester, 'dc-q2', shown: <String>[S.dcPainValue(3)]);
      await expectTexts(
        tester,
        'dc-q2-high',
        shown: <String>[S.dcPainValue(8)],
      );
    });

    testWidgets('Vierfachwahl und Gesichter zeigen die gewählte Antwort', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'dc-q3',
        shown: <String>[S.dcLevelNone, S.dcLevelSevere, 'Ausgewählt: leicht'],
      );
      await expectTexts(
        tester,
        'dc-q5',
        shown: <String>['Ausgewählt: deutlich'],
      );
      await expectTexts(
        tester,
        'dc-q4',
        shown: <String>['Ausgewählt: sehr gut'],
      );
      await expectTexts(tester, 'dc-q1', shown: <String>['Ausgewählt: gut']);
    });

    testWidgets('Frage 6: „Fertig“ statt „Weiter“', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'dc-q6',
        shown: <String>[S.dcFinish],
        absent: <String>[S.dcNext],
      );
    });
  });

  group('Fester Warnzeichen-Hinweis', () {
    for (final String id in <String>[
      'dc-warn-pain',
      'dc-warn-pain-d',
      'dc-warn-swelling',
    ]) {
      testWidgets('$id: Titel und Text', (WidgetTester tester) async {
        await expectTexts(
          tester,
          id,
          shown: <String>[S.warnTitle, S.warnBody, S.checkupDone, 'Gesendet'],
        );
      });
    }

    testWidgets('Schwellung allein kürzt nicht, Schmerz 7 kürzt', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'dc-warn-swelling',
        absent: <String>[S.shortTitle],
      );
      await expectTexts(tester, 'dc-warn-pain', shown: <String>[S.shortTitle]);
    });

    testWidgets('offline kein Hinweis, Stimmung ohne Hinweis', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'dc-warn-offline',
        shown: <String>['Wartet auf Verbindung', S.shortTitle],
        absent: <String>[S.warnTitle, S.warnBody],
      );
      await expectTexts(
        tester,
        'dc-mood-low',
        shown: <String>[S.checkupDone, 'Gesendet'],
        absent: <String>[S.warnTitle, S.shortTitle],
      );
    });
  });

  group('„Heute nicht“', () {
    for (final String id in <String>['dc-skip', 'dc-skip-d']) {
      testWidgets('$id: Karte weg, Snackbar mit „Rückgängig“', (
        WidgetTester tester,
      ) async {
        await expectTexts(
          tester,
          id,
          shown: <String>[S.dcSkippedSnack, S.undo],
          absent: <String>[S.dcEntryTitle],
        );
      });
    }

    testWidgets('dc-skip-undo: die Karte steht wieder da', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'dc-skip-undo',
        shown: <String>[S.dcEntryTitle, S.checkupCount],
      );
    });

    testWidgets('dc-newday: am nächsten Tag kommt die Karte wieder', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'dc-newday',
        shown: <String>[S.dcEntryTitle, 'Donnerstag'],
        absent: <String>[S.dcSkippedSnack],
      );
    });
  });

  group('Kürzung', () {
    for (final String id in <String>['kz-today', 'kz-today-d']) {
      testWidgets('$id: Hinweis, leichtere Variante, gekürzt', (
        WidgetTester tester,
      ) async {
        await expectTexts(
          tester,
          id,
          shown: <String>[
            S.shortTitle,
            S.shortBody(9, 14),
            S.variantChip,
            S.shortChip,
            '2 × 2 statt 3 × 2',
          ],
        );
      });
    }

    for (final String id in <String>['kz-today-plain', 'kz-today-plain-d']) {
      testWidgets('$id: „2 × 20 statt 3 × 20“ ohne Variante', (
        WidgetTester tester,
      ) async {
        await expectTexts(
          tester,
          id,
          shown: <String>[S.shortTitle, S.shortChip, '2 × 20 statt 3 × 20'],
          absent: <String>[S.variantChip],
        );
      });
    }

    testWidgets('kz-pain5: Schmerz 5 ändert nichts', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'kz-pain5',
        shown: <String>[S.checkupDone, '3 × 20 Wdh. · 6 Min'],
        absent: <String>[S.shortTitle, S.shortChip, S.variantChip],
      );
    });

    testWidgets('kz-offline: gekürzt, obwohl der Check-up wartet', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'kz-offline',
        shown: <String>[S.shortTitle, 'Wartet auf Verbindung'],
        absent: <String>[S.warnTitle],
      );
    });

    testWidgets('Detailzeile im Übungsdetail', (WidgetTester tester) async {
      await expectTexts(
        tester,
        'kz-detail',
        shown: <String>[S.shortDetail('2', '3', S.shortUnitSets)],
      );
      await expectTexts(
        tester,
        'kz-detail-plain',
        shown: <String>[S.shortDetail('2', '3', S.shortUnitSets)],
      );
      await expectTexts(
        tester,
        'kz-detail-lighter',
        shown: <String>['3 × 10 Wdh. · 4 Min'],
      );
    });
  });

  group('Frage an meinen Physio', () {
    testWidgets('Profil-Zeile ohne und mit offenen Fragen', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'fq-profile-row',
        shown: <String>[S.askTitle, S.askNoneOpen],
      );
      await expectTexts(
        tester,
        'fq-profile-row-count',
        shown: <String>[S.askTitle, S.askOpenCount(2)],
        absent: <String>[S.askNoneOpen],
      );
    });

    testWidgets('fq-empty: Eingabe und leere Liste', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'fq-empty',
        shown: <String>[
          S.askTitle,
          S.askSend,
          S.askCounter(0, 500),
          S.askEmpty,
        ],
      );
    });

    testWidgets('fq-loading: Platzhalter statt Liste', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'fq-loading',
        shown: <String>[S.askTitle, S.askLoading],
        absent: <String>[S.askEmpty],
        loops: true,
      );
    });

    testWidgets('fq-error: Fehler mit „Nochmal versuchen“', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'fq-error',
        shown: <String>[S.askLoadError, S.askRetry, S.askSend],
        absent: <String>[S.askEmpty],
      );
    });

    testWidgets('fq-stale und fq-offline: „Nicht aktuell“ mit Liste', (
      WidgetTester tester,
    ) async {
      await show(tester, 'fq-stale');
      expect(find.byType(StaleNotice), findsOneWidget);
      for (final String t in <String>[
        'besprochen',
        'offen',
        S.askDiscussedOn(_short(1, 10)),
        S.askSentOn(_short(5, 10)),
      ]) {
        expect(find.textContaining(t), findsWidgets, reason: t);
      }
      await disposeApp(tester);
      await expectTexts(
        tester,
        'fq-offline',
        shown: <String>['Wartet auf Verbindung', S.dcOfflineLine, 'offen'],
      );
    });

    testWidgets('fq-list: alle vier Status', (WidgetTester tester) async {
      await expectTexts(
        tester,
        'fq-list',
        shown: <String>[
          'Wird gesendet',
          'Wartet auf Verbindung',
          'offen',
          'besprochen',
        ],
      );
    });

    testWidgets('fq-sent-open: „offen“ mit Datum, kein Hochzählen', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'fq-sent-open',
        shown: <String>[
          'offen',
          S.askSentOn(_short(7, 10)),
          S.askCounter(0, 500),
        ],
        absent: <String>[S.askEmpty],
      );
    });

    testWidgets('fq-discussed: besprochen am 1. Okt.', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'fq-discussed',
        shown: <String>['besprochen', S.askDiscussedOn(_short(1, 10))],
      );
    });

    testWidgets('Eingabe: Text, nah am Limit, zu lang', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'fq-text',
        shown: <String>[S.askCounter(43, 500)],
        absent: <String>[S.askLeft(30)],
      );
      await expectTexts(
        tester,
        'fq-near-limit',
        shown: <String>[S.askCounter(470, 500), S.askLeft(30)],
      );
      await expectTexts(
        tester,
        'fq-too-long',
        shown: <String>[S.askCounter(512, 500), S.askTooLong(12)],
      );
    });

    testWidgets('fq-rejected: gehalten, „Nicht gesendet“ ohne Zusage', (
      WidgetTester tester,
    ) async {
      await expectTexts(
        tester,
        'fq-rejected',
        shown: <String>[S.statusNotSent, S.askNotSentLine],
        absent: <String>[S.statusWaiting, S.dcOfflineLine],
      );
    });

    testWidgets('fq-keyboard: Feld fokussiert, Tastatur davor', (
      WidgetTester tester,
    ) async {
      await expectTexts(tester, 'fq-keyboard', shown: <String>[S.askLabel]);
    });
  });
}
