// Tages-Check-up (Plan F2-6, 2, 8.6): Entwurf, Antworten, ID aus Patient und
// Tag, Stufen und lokale Darstellung.
import 'dart:convert';

import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/daily_checkup_draft.dart';
import 'package:curaone/logic/ids.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:flutter_test/flutter_test.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);
const String p1 = '11111111-1111-4111-8111-111111111111';
const String p2 = '22222222-2222-4222-8222-222222222222';

DailyCheckupAnswers answers({int pain = 3}) => DailyCheckupAnswers(
  wellbeing: 4,
  pain: pain,
  swelling: 1,
  motivation: 3,
  limitations: DailyLimitation.mild,
  mood: 2,
);

DailyCheckupDraft complete() =>
    const DailyCheckupDraft.start(d0)
        .withWellbeing(4)
        .withPain(3)
        .withSwelling(1)
        .withMotivation(3)
        .withLimitations(DailyLimitation.mild)
        .withMood(2);

void main() {
  group('ID (Risiko 3)', () {
    test('stabil je Patient und Tag, UUID-Form', () {
      expect(dailyCheckupIdFor(p1, d0), dailyCheckupIdFor(p1, d0));
      expect(isUuid(dailyCheckupIdFor(p1, d0)), isTrue);
    });

    test('anderer Patient oder anderer Tag: andere ID', () {
      expect(dailyCheckupIdFor(p1, d0), isNot(dailyCheckupIdFor(p2, d0)));
      expect(
        dailyCheckupIdFor(p1, d0),
        isNot(dailyCheckupIdFor(p1, d0.addDays(1))),
      );
    });

    test(
      'unterscheidet sich von der Session-Check-up-ID und der Ergebnis-ID',
      () {
        expect(
          dailyCheckupIdFor(p1, d0),
          isNot(uuidFromSeed('checkup|$p1|$d0')),
        );
        expect(dailyCheckupIdFor(p1, d0), uuidFromSeed('daily|$p1|2026-10-07'));
      },
    );

    test('Entwurf trägt den Tag des Öffnens', () {
      final DailyCheckupDraft d = complete();
      expect(d.checkupId(p1), dailyCheckupIdFor(p1, d0));
    });
  });

  group('Entwurf', () {
    test('Reihenfolge der sechs Fragen und Nummern', () {
      expect(DailyCheckupQuestion.values, <DailyCheckupQuestion>[
        DailyCheckupQuestion.wellbeing,
        DailyCheckupQuestion.pain,
        DailyCheckupQuestion.swelling,
        DailyCheckupQuestion.motivation,
        DailyCheckupQuestion.limitations,
        DailyCheckupQuestion.mood,
      ]);
      expect(DailyCheckupQuestion.mood.number, kDailyCheckupQuestionCount);
      expect(DailyCheckupQuestion.wellbeing.number, 1);
    });

    test('leer: nicht begonnen, nicht vollständig, erste offene Frage 1', () {
      const DailyCheckupDraft d = DailyCheckupDraft.start(d0);
      expect(d.isStarted, isFalse);
      expect(d.isComplete, isFalse);
      expect(d.answers, isNull);
      expect(d.firstOpenQuestion, DailyCheckupQuestion.wellbeing);
      expect(
        d.toEntry(entryId: 'e', now: DateTime.utc(2026), patientId: p1),
        isNull,
      );
    });

    test('„Speichern“ erst bei sechs Antworten (L5-A1)', () {
      DailyCheckupDraft d = const DailyCheckupDraft.start(d0);
      d = d.withWellbeing(3);
      expect(d.isStarted, isTrue);
      expect(d.answeredCount, 1);
      d = d.withPain(0).withSwelling(0).withMotivation(1).withMood(5);
      expect(d.answeredCount, 5);
      expect(d.isComplete, isFalse);
      expect(d.firstOpenQuestion, DailyCheckupQuestion.limitations);
      d = d.withLimitations(DailyLimitation.none);
      expect(d.isComplete, isTrue);
      expect(d.firstOpenQuestion, isNull);
      expect(d.answers!.pain, 0);
    });

    test('Wertebereiche: ungültige Werte ändern nichts', () {
      const DailyCheckupDraft d = DailyCheckupDraft.start(d0);
      expect(d.withWellbeing(0).wellbeing, isNull);
      expect(d.withWellbeing(6).wellbeing, isNull);
      expect(d.withPain(-1).pain, isNull);
      expect(d.withPain(11).pain, isNull);
      expect(d.withPain(10).pain, 10);
      expect(d.withPain(0).pain, 0);
      expect(d.withSwelling(4).swelling, isNull);
      expect(d.withSwelling(3).swelling, 3);
      expect(d.withMotivation(0).motivation, isNull);
      expect(d.withMood(6).mood, isNull);
      expect(d.withMood(1).mood, 1);
    });

    test('eine Wahl wird nur durch eine andere ersetzt, nie aufgehoben', () {
      final DailyCheckupDraft d = const DailyCheckupDraft.start(d0)
          .withMood(2)
          .withMood(2);
      expect(d.mood, 2);
      expect(d.withMood(4).mood, 4);
    });

    test(
      'Zurück ohne Verlust: Antworten bleiben beim Ändern anderer Fragen',
      () {
        final DailyCheckupDraft d = complete().withPain(8);
        expect(d.wellbeing, 4);
        expect(d.mood, 2);
        expect(d.pain, 8);
      },
    );

    test('Antwort-Eintrag: genau die Schlüssel der Warteschlange', () {
      final OutboxEntry e = complete().toEntry(
        entryId: 'e1',
        now: DateTime.utc(2026, 10, 7, 8),
        patientId: p1,
      )!;
      expect(e.kind, OutboxKind.dailyCheckupSubmit);
      expect(e.payload, <String, Object?>{
        'id': dailyCheckupIdFor(p1, d0),
        'local_day': '2026-10-07',
        'pain': 3,
        'wellbeing': 4,
        'motivation': 3,
        'swelling': 1,
        'limitations': 'mild',
        'mood': 2,
      });
    });

    test('Begrenzungswerte der Stufen', () {
      expect(
        <String>[
          for (final DailyLimitation l in DailyLimitation.values) l.wire,
        ],
        <String>['none', 'mild', 'marked', 'severe'],
      );
      expect(DailyLimitation.fromWire('marked'), DailyLimitation.marked);
      expect(DailyLimitation.fromWire('x'), isNull);
      expect(DailyLimitation.fromWire(null), isNull);
    });
  });

  group('Antworten (lokal)', () {
    test('Rundlauf', () {
      final DailyCheckupAnswers a = answers();
      expect(DailyCheckupAnswers.fromJson(a.toJson()), a);
    });

    test(
      'Wert außerhalb des Bereichs, falscher Typ oder fehlend: unlesbar',
      () {
        Json patched(String k, Object? v) => <String, Object?>{
          ...answers().toJson(),
          k: v,
        };
        expect(
          () => DailyCheckupAnswers.fromJson(patched('pain', 11)),
          throwsA(isA<UnreadableDataException>()),
        );
        expect(
          () => DailyCheckupAnswers.fromJson(patched('mood', 0)),
          throwsA(isA<UnreadableDataException>()),
        );
        expect(
          () => DailyCheckupAnswers.fromJson(patched('swelling', '1')),
          throwsA(isA<UnreadableDataException>()),
        );
        expect(
          () => DailyCheckupAnswers.fromJson(patched('limitations', 'x')),
          throwsA(isA<UnreadableDataException>()),
        );
        expect(
          () => DailyCheckupAnswers.fromJson(<String, Object?>{}),
          throwsA(isA<UnreadableDataException>()),
        );
      },
    );
  });

  group('Stufen der Karte', () {
    test('open -> dismiss: nur lokal; danach noch beantwortbar (A5)', () {
      const DailyCheckupDay open = DailyCheckupDay.open(d0);
      expect(open.isCardOpen, isTrue);
      final DailyCheckupDay d = open.dismiss();
      expect(d.stage, DailyCheckupStage.dismissed);
      expect(d.isCardOpen, isFalse);
      expect(d.canAnswer, isTrue);
      expect(d.dismiss(), d.dismiss());
      expect(d.answers, isNull);
    });

    test('Beantworten: sending, dann waiting, sending, done', () {
      DailyCheckupDay d = const DailyCheckupDay.open(d0).answered(answers());
      expect(d.stage, DailyCheckupStage.sending);
      expect(d.canAnswer, isFalse);
      d = d.markWaiting();
      expect(d.stage, DailyCheckupStage.waiting);
      expect(d.markWaiting(), d.markWaiting());
      d = d.markSending();
      expect(d.stage, DailyCheckupStage.sending);
      d = d.markSent();
      expect(d.stage, DailyCheckupStage.done);
      expect(d.warningNotice, isFalse);
    });

    test('nach Wegklicken beantwortet; zweites Beantworten wirkungslos', () {
      final DailyCheckupDay d = const DailyCheckupDay.open(d0)
          .dismiss()
          .answered(answers());
      expect(d.stage, DailyCheckupStage.sending);
      final DailyCheckupDay again = d.answered(answers(pain: 9));
      expect(identical(again, d), isTrue);
      expect(again.answers!.pain, 3);
    });

    test('Hinweis nur beim ersten Übergang nach done, quittierbar', () {
      DailyCheckupDay d = const DailyCheckupDay.open(d0)
          .answered(answers(pain: 8));
      d = d.markSent(warningRaised: true);
      expect(d.warningNotice, isTrue);
      // Wiederholung ändert nichts (kein zweiter Hinweis).
      expect(d.markSent(warningRaised: true), d);
      d = d.acknowledgeNotice();
      expect(d.warningNotice, isFalse);
      expect(d.markSent(warningRaised: true).warningNotice, isFalse);
      expect(d.acknowledgeNotice(), d);
    });

    test('markSent ohne Antworten (offen/weggeklickt): wirkungslos', () {
      const DailyCheckupDay open = DailyCheckupDay.open(d0);
      expect(open.markSent(warningRaised: true), open);
      final DailyCheckupDay dismissed = open.dismiss();
      expect(identical(dismissed.markSent(), dismissed), isTrue);
    });

    test('Schmerz des Tages nur für den eigenen Tag (Kürzung)', () {
      final DailyCheckupDay d = const DailyCheckupDay.open(d0)
          .answered(answers(pain: 7));
      expect(d.painFor(d0), 7);
      expect(d.painFor(d0.addDays(1)), isNull);
      expect(d.painFor(d0.addDays(-1)), isNull);
      expect(const DailyCheckupDay.open(d0).painFor(d0), isNull);
      expect(const DailyCheckupDay.open(d0).dismiss().painFor(d0), isNull);
    });

    test('JSON-Rundlauf je Stufe', () {
      final List<DailyCheckupDay> all = <DailyCheckupDay>[
        const DailyCheckupDay.open(d0),
        const DailyCheckupDay.open(d0).dismiss(),
        const DailyCheckupDay.open(d0).answered(answers()),
        const DailyCheckupDay.open(d0).answered(answers()).markWaiting(),
        const DailyCheckupDay.open(d0)
            .answered(answers(pain: 8))
            .markSent(warningRaised: true),
      ];
      for (final DailyCheckupDay d in all) {
        final DailyCheckupDay back = DailyCheckupDay.fromJson(
          asJson(jsonDecode(jsonEncode(d.toJson())), 'x'),
        );
        expect(back.day, d.day);
        expect(back.stage, d.stage);
        expect(back.answers, d.answers);
        expect(back.warningNotice, d.warningNotice);
      }
    });

    test('widersprüchliche oder unbekannte Dokumente sind unlesbar', () {
      Json doc(Map<String, Object?> o) => <String, Object?>{
        'day': '2026-10-07',
        'stage': 'open',
        ...o,
      };
      void bad(Json j) => expect(
        () => DailyCheckupDay.fromJson(j),
        throwsA(isA<UnreadableDataException>()),
      );
      bad(doc(<String, Object?>{'stage': 'sending'})); // ohne Antworten
      bad(
        doc(<String, Object?>{'answers': answers().toJson()}),
      ); // offen mit Antworten
      bad(doc(<String, Object?>{'stage': 'nix'}));
      bad(
        doc(<String, Object?>{'warningNotice': true}),
      ); // Hinweis ohne Antworten
      bad(doc(<String, Object?>{'day': '2026-02-30'}));
      bad(doc(<String, Object?>{'day': null}));
    });
  });
}
