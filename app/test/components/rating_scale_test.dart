// Bewertungsskala, Schrittskala und Check-up-Eintrag (F2-5c2; Brief v3-E4 6
// und 7): Auswahl, Semantik, Zeilen bei Enge und großer Schrift, Zustände.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/session_checkup_draft.dart';
import 'package:curaone/ui/checkup/checkup_entry_card.dart';
import 'package:curaone/ui/components/rating_scale.dart';
import 'package:curaone/ui/components/status_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  Finder tile(String word, int i, bool selected) =>
      find.bySemanticsLabel(S.ratingLabel(word, i, selected));

  Widget scale(int? value, ValueChanged<int> on) =>
      RatingScale(value: value, onChanged: on, groupLabel: S.checkupQuestion);

  group('RatingScale', () {
    testWidgets('Auswahl per Tippen, „Ausgewählt: …“ und Semantik', (
      WidgetTester tester,
    ) async {
      int? picked;
      int? value;
      late StateSetter set;
      await pumpApp(
        tester,
        StatefulBuilder(
          builder: (BuildContext c, StateSetter s) {
            set = s;
            return scale(value, (int v) {
              picked = v;
              set(() => value = v);
            });
          },
        ),
      );
      expect(tile(S.rating1, 1, false), findsOneWidget);
      await tester.tap(tile(S.rating4, 4, false));
      await tester.pumpAndSettle();
      expect(picked, 4);
      expect(tile(S.rating4, 4, true), findsOneWidget);
      expect(find.text(S.selectedValue(S.rating4)), findsOneWidget);
    });

    testWidgets('320 dp oder 200 %: Zeilen statt Kacheln, nichts läuft über', (
      WidgetTester tester,
    ) async {
      await pumpApp(
        tester,
        SingleChildScrollView(child: scale(3, (int _) {})),
        size: const Size(320, 568),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      final double y1 = tester.getTopLeft(tile(S.rating1, 1, false)).dy;
      final double y2 = tester.getTopLeft(tile(S.rating2, 2, false)).dy;
      expect(y2, greaterThan(y1));
    });

    testWidgets('390 dp, 100 %: fünf Kacheln nebeneinander, je mind. 65 x 80', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, scale(null, (int _) {}));
      final Rect a = tester.getRect(tile(S.rating1, 1, false));
      final Rect b = tester.getRect(tile(S.rating5, 5, false));
      expect(b.top, a.top);
      expect(a.width, greaterThanOrEqualTo(65));
      expect(a.height, greaterThanOrEqualTo(80));
    });
  });

  group('Anordnung bei 390 dp (Nutzerentscheid: Kacheln und 2x2)', () {
    testWidgets('Gesichter: Kacheln mit Wort darunter, "schlecht" ohne Bruch', (
      WidgetTester tester,
    ) async {
      await pumpApp(
        tester,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: scale(2, (int _) {}),
        ),
      );
      final Rect a = tester.getRect(tile(S.rating1, 1, false));
      final Rect b = tester.getRect(tile(S.rating2, 2, true));
      expect(b.top, a.top);
      expect(b.left, greaterThan(a.right));
    });

    testWidgets('Vierfachwahl: 2x2-Raster, je 48 dp hoch', (
      WidgetTester tester,
    ) async {
      await pumpApp(
        tester,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: StepScale(
            labels: const <String>[
              S.diffEasy,
              S.diffRight,
              S.diffHard,
              S.diffPain,
            ],
            selected: 3,
            onSelected: (int _) {},
            groupLabel: 'x',
          ),
        ),
      );
      Rect r(String w, int i, bool on) =>
          tester.getRect(find.bySemanticsLabel(S.stepLabel(w, i, 4, on)));
      final Rect t1 = r(S.diffEasy, 1, false);
      final Rect t2 = r(S.diffRight, 2, false);
      final Rect t3 = r(S.diffHard, 3, false);
      final Rect t4 = r(S.diffPain, 4, true);
      expect(t2.top, t1.top);
      expect(t3.top, greaterThan(t1.bottom - 1));
      expect(t3.left, t1.left);
      expect(t4.left, t2.left);
      for (final Rect x in <Rect>[t1, t2, t3, t4]) {
        expect(x.height, greaterThanOrEqualTo(48));
      }
    });
  });

  group('StepScale', () {
    testWidgets('vier Schritte, Semantik mit „i von 4“, Auswahl', (
      WidgetTester tester,
    ) async {
      int? picked;
      await pumpApp(
        tester,
        StepScale(
          labels: const <String>[
            S.diffEasy,
            S.diffRight,
            S.diffHard,
            S.diffPain,
          ],
          selected: 1,
          onSelected: (int i) => picked = i,
          groupLabel: S.cuDifficultyGroup('Übung a'),
        ),
      );
      expect(
        find.bySemanticsLabel(S.stepLabel(S.diffRight, 2, 4, true)),
        findsOneWidget,
      );
      await tester.tap(find.text(S.diffHard));
      expect(picked, 2);
    });
  });

  group('CheckupEntryCard', () {
    Future<void> pump(
      WidgetTester tester,
      CheckupEntryStatus status, {
      Size size = const Size(390, 844),
      double scale = 1,
      VoidCallback? onOpen,
    }) => pumpApp(
      tester,
      CheckupEntryCard(
        entry: CheckupEntry(status: status, sessionId: 's'),
        onOpen: onOpen ?? () {},
      ),
      size: size,
      textScale: scale,
    );

    testWidgets('angeboten: Frage, „Los“ öffnet', (WidgetTester tester) async {
      int opened = 0;
      await pump(tester, CheckupEntryStatus.offered, onOpen: () => opened++);
      expect(find.text(S.cuEntryTitle), findsOneWidget);
      await tester.tap(find.text(S.checkupGo));
      expect(opened, 1);
      expect(tester.getSize(find.byType(CheckupEntryCard)).height, 68);
    });

    for (final CheckupEntryStatus s in <CheckupEntryStatus>[
      CheckupEntryStatus.sending,
      CheckupEntryStatus.waiting,
      CheckupEntryStatus.sent,
    ]) {
      testWidgets('$s: „Check-up erledigt“ mit Chip, kein „Los“', (
        WidgetTester tester,
      ) async {
        await pump(tester, s);
        expect(find.text(S.checkupDone), findsOneWidget);
        expect(find.byType(StatusChip), findsOneWidget);
        expect(find.text(S.checkupGo), findsNothing);
      });
    }

    testWidgets('320 dp und 200 %: gestapelt, „Los“ über die volle Breite', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        CheckupEntryStatus.offered,
        size: const Size(320, 568),
        scale: 2,
      );
      expect(tester.takeException(), isNull);
      final Rect card = tester.getRect(find.byType(CheckupEntryCard));
      final Rect go = tester.getRect(find.text(S.checkupGo));
      expect(go.bottom, lessThanOrEqualTo(card.bottom));
    });
  });
}
