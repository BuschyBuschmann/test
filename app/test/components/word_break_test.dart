// Kein Wortbruch (F2-5c2-K; Brief v3-E4 6.1 und 8): Bewertungsskala,
// Vierfachwahl, Gründe und Zahlenkarte des Abschlusses brechen nur an
// Leerzeichen. Gemessen wird am echten Absatz: Ist er schmaler als sein
// längstes Wort, wurde das Wort gebrochen.
import 'package:curaone/l10n/strings_de.dart';
import 'package:curaone/logic/abschluss_view.dart';
import 'package:curaone/logic/session_machine.dart';
import 'package:curaone/ui/checkup/checkup_sheet.dart';
import 'package:curaone/ui/components/rating_scale.dart';
import 'package:curaone/ui/components/word_fit.dart';
import 'package:curaone/ui/session/finish_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

/// Wörter, die breiter als ihr Absatz sind (= mitten im Wort gebrochen).
List<String> brokenWords(WidgetTester tester, Finder root) {
  final List<String> broken = <String>[];
  for (final Element e
      in find
          .descendant(of: root, matching: find.byType(RichText))
          .evaluate()) {
    final RenderParagraph p = e.renderObject! as RenderParagraph;
    final InlineSpan span = p.text;
    if (span is! TextSpan) continue;
    final String text = span.toPlainText();
    final double widest = longestWordWidth(
      text,
      span.style ?? const TextStyle(),
      p.textScaler,
    );
    if (p.size.width + 0.5 < widest) broken.add(text);
  }
  return broken;
}

const List<Size> kSizes = <Size>[
  Size(320, 640),
  Size(390, 844),
  Size(430, 932),
];
const List<double> kScales = <double>[1, 1.3, 2];

void main() {
  for (final Size size in kSizes) {
    for (final double scale in kScales) {
      final String where =
          '${size.width.toInt()} dp, ${(scale * 100).toInt()} %';

      testWidgets('RatingScale: kein Wortbruch bei $where', (
        WidgetTester tester,
      ) async {
        for (int v = 0; v <= 5; v++) {
          await pumpApp(
            tester,
            SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: RatingScale(
                  value: v == 0 ? null : v,
                  onChanged: (int _) {},
                  groupLabel: S.checkupQuestion,
                ),
              ),
            ),
            size: size,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          expect(
            brokenWords(tester, find.byType(RatingScale)),
            isEmpty,
            reason: 'Wahl $v',
          );
        }
      });

      testWidgets('StepScale: kein Wortbruch bei $where', (
        WidgetTester tester,
      ) async {
        const List<List<String>> sets = <List<String>>[
          <String>[S.diffEasy, S.diffRight, S.diffHard, S.diffPain],
          <String>[S.skipTime, S.skipPain, S.skipMaterial, S.skipOther],
        ];
        for (final List<String> labels in sets) {
          for (int sel = -1; sel < labels.length; sel++) {
            await pumpApp(
              tester,
              SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: StepScale(
                    labels: labels,
                    selected: sel < 0 ? null : sel,
                    onSelected: (int _) {},
                    groupLabel: 'x',
                  ),
                ),
              ),
              size: size,
              textScale: scale,
            );
            expect(tester.takeException(), isNull);
            expect(
              brokenWords(tester, find.byType(StepScale)),
              isEmpty,
              reason: '$labels, Wahl $sel',
            );
          }
        }
      });

      testWidgets('Abschluss-Zellen: kein Wortbruch bei $where', (
        WidgetTester tester,
      ) async {
        for (final int? minutes in <int?>[null, 12]) {
          for (final int streak in <int>[1, 12, 100]) {
            await pumpApp(
              tester,
              SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AbschlussNumbers(
                    view: AbschlussView(
                      way: SessionWay.guided,
                      week: 3,
                      reward: AbschlussReward.weekProgress,
                      weekDone: 1,
                      doneCount: 3,
                      totalCount: 4,
                      minutes: minutes,
                      streakDays: streak,
                    ),
                  ),
                ),
              ),
              size: size,
              textScale: scale,
            );
            expect(tester.takeException(), isNull);
            expect(
              brokenWords(tester, find.byType(AbschlussNumbers)),
              isEmpty,
              reason: 'Zeit $minutes, Streak $streak',
            );
          }
        }
      });
    }
  }

  group('Singular und Plural', () {
    Future<void> pumpStreak(WidgetTester tester, int n) => pumpApp(
      tester,
      AbschlussNumbers(
        view: AbschlussView(
          way: SessionWay.guided,
          week: 1,
          reward: AbschlussReward.weekProgress,
          weekDone: 1,
          doneCount: 1,
          totalCount: 1,
          streakDays: n,
        ),
      ),
    );

    testWidgets('Streak 1: „Tag“, Streak 2 und 0: „Tage“', (
      WidgetTester tester,
    ) async {
      await pumpStreak(tester, 1);
      expect(find.text(S.unitDay), findsOneWidget);
      expect(find.text(S.unitDays), findsNothing);
      expect(find.bySemanticsLabel(S.streakLabel(S.dayOne)), findsOneWidget);
      await pumpStreak(tester, 2);
      expect(find.text(S.unitDays), findsOneWidget);
      await pumpStreak(tester, 0);
      expect(find.text(S.unitDays), findsOneWidget);
    });
  });

  group('Umfang im Check-up-Blatt', () {
    SessionItem item({int sets = 2, int? reps, int? sec}) => SessionItem(
      itemId: 'a',
      exerciseId: 'a',
      sets: sets,
      reps: reps,
      durationSec: sec,
    );

    test('ein Format wie in Heute, nie „0:10“', () {
      expect(checkupAmount(item(sec: 10)), '2 × 10 Sek.');
      expect(checkupAmount(item(sets: 3, sec: 120)), '3 × 2 Min');
      expect(checkupAmount(item(sets: 3, reps: 12)), '3 × 12 Wdh.');
      expect(checkupAmount(item(sets: 3)), '3 Sätze');
      expect(checkupAmount(item(sets: 1)), '1 Satz');
      expect(checkupAmount(item(sec: 10)).contains(':'), isFalse);
    });
  });
}
