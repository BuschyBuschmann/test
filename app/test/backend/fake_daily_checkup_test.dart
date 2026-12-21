// `FakePatientBackend` wie Migration 09 (F2-6b2): `submit_daily_checkup` mit
// Warnzeichen (O-2, reihenfolgeunabhängig, je Verletzung), Rückgabe
// `warning_raised` nur für die eigenen Zeichen des gesendeten Check-ups,
// `ask_physio`, Fragen im Framework, Löschumfang.
import 'package:curaone/dev/fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';

final DateTime _now = DateTime.utc(2026, 10, 20, 12);

FakePatientBackend fake() => FakePatientBackend(
  framework: sampleFramework(),
  patientId: kPatientId,
  boundAt: DateTime.utc(2026, 9, 1, 8),
  serverNow: () => _now,
);

OutboxEntry daily(
  String day, {
  String? id,
  int pain = 2,
  int swelling = 0,
  int mood = 4,
  int wellbeing = 4,
  String limitations = 'none',
}) => dailyCheckupEntry(
  entryId: 'e-$day-${id ?? ''}',
  now: _now,
  checkupId: id ?? 'c-$day',
  localDay: day,
  pain: pain,
  wellbeing: wellbeing,
  motivation: 3,
  swelling: swelling,
  limitations: limitations,
  mood: mood,
);

Matcher rejectedWith(String message) => throwsA(
  isA<BackendFailure>().having(
    (BackendFailure f) => f.hasMessage(message),
    'message $message',
    isTrue,
  ),
);

Set<String> signs(FakePatientBackend b) => <String>{
  for (final FakeWarningSign w in b.warningSigns)
    '${w.reasonCode}@${w.localDay}:${w.notifyPatient}',
};

void main() {
  group('Warnzeichen (L5-A5, 6.9)', () {
    test('Schmerz 7 → pain_high mit Hinweis, 6 → nichts', () async {
      final FakePatientBackend b = fake();
      expect((await b.send(daily('2026-10-10', pain: 6))).warningRaised, false);
      expect(b.warningSigns, isEmpty);
      expect((await b.send(daily('2026-10-12', pain: 7))).warningRaised, true);
      expect(signs(b), <String>{'pain_high@2026-10-12:true'});
    });

    test('Schwellung 3 → swelling_severe mit Hinweis, 2 → nichts', () async {
      final FakePatientBackend b = fake();
      expect(
        (await b.send(daily('2026-10-10', swelling: 2))).warningRaised,
        false,
      );
      expect(
        (await b.send(daily('2026-10-12', swelling: 3))).warningRaised,
        true,
      );
      expect(signs(b), <String>{'swelling_severe@2026-10-12:true'});
    });

    test(
      'Anstieg 3 zum Vortag → pain_rise; 2 oder ohne Vortag → nichts',
      () async {
        final FakePatientBackend b = fake();
        await b.send(daily('2026-10-10', pain: 1));
        expect(
          (await b.send(daily('2026-10-11', pain: 3))).warningRaised,
          false,
        );
        expect(
          (await b.send(daily('2026-10-12', pain: 6))).warningRaised,
          true,
        );
        // Ohne Vortag (13. fehlt): kein Anstieg.
        expect(
          (await b.send(daily('2026-10-14', pain: 6))).warningRaised,
          false,
        );
        expect(signs(b), <String>{'pain_rise@2026-10-12:true'});
      },
    );

    test('verspäteter Vortag: pain_rise gilt dem Folgetag, warning_raised '
        'des verspäteten Check-ups ist false', () async {
      final FakePatientBackend b = fake();
      expect((await b.send(daily('2026-10-12', pain: 6))).warningRaised, false);
      final SendAnswer late = await b.send(daily('2026-10-11', pain: 2));
      expect(late.warningRaised, isFalse);
      expect(b.warningSigns.single.reasonCode, 'pain_rise');
      expect(b.warningSigns.single.localDay, const LocalDay(2026, 10, 12));
      expect(b.warningSigns.single.dailyCheckupId, 'c-2026-10-12');
      expect(b.warningSigns.single.triggerCheckupId, 'c-2026-10-11');
      // Wiederholung derselben ID: gleiche Antwort (NEU-7).
      expect((await b.send(daily('2026-10-11', pain: 2))).warningRaised, false);
      expect((await b.send(daily('2026-10-12', pain: 6))).warningRaised, false);
    });

    test(
      'Stimmungs-Kette: ab Tag 5 je Tag, ohne Hinweis; Lücke unterbricht',
      () async {
        final FakePatientBackend b = fake();
        for (int d = 1; d <= 4; d++) {
          final SendAnswer a = await b.send(daily('2026-10-0$d', mood: 2));
          expect(a.warningRaised, isFalse);
        }
        expect(b.warningSigns, isEmpty);
        expect(
          (await b.send(daily('2026-10-05', mood: 1))).warningRaised,
          false,
        );
        await b.send(daily('2026-10-06', mood: 2));
        // Lücke am 7., danach neue Kette.
        for (int d = 8; d <= 11; d++) {
          await b.send(
            daily('2026-10-${d.toString().padLeft(2, '0')}', mood: 2),
          );
        }
        expect(signs(b), <String>{
          'mood_low_streak@2026-10-05:false',
          'mood_low_streak@2026-10-06:false',
        });
      },
    );

    test('Menge unabhängig von der Eingangsreihenfolge', () async {
      final List<OutboxEntry> entries = <OutboxEntry>[
        daily('2026-10-01', mood: 2, pain: 1),
        daily('2026-10-02', mood: 2, pain: 4),
        daily('2026-10-03', mood: 1, pain: 8),
        daily('2026-10-04', mood: 2, pain: 2, swelling: 3),
        daily('2026-10-05', mood: 2, pain: 5),
        daily('2026-10-06', mood: 2, pain: 5),
      ];
      Set<String>? first;
      for (final List<int> order in <List<int>>[
        <int>[0, 1, 2, 3, 4, 5],
        <int>[5, 4, 3, 2, 1, 0],
        <int>[2, 0, 5, 1, 4, 3],
        <int>[4, 2, 0, 3, 5, 1],
      ]) {
        final FakePatientBackend b = fake();
        for (final int i in order) {
          await b.send(entries[i]);
        }
        first ??= signs(b);
        expect(signs(b), first, reason: '$order');
      }
      expect(first, <String>{
        'pain_rise@2026-10-02:true',
        'pain_high@2026-10-03:true',
        'pain_rise@2026-10-03:true',
        'swelling_severe@2026-10-04:true',
        'pain_rise@2026-10-05:true',
        'mood_low_streak@2026-10-05:false',
        'mood_low_streak@2026-10-06:false',
      });
    });

    test('je Verletzung gezählt (MINOR-G): kein Anstieg und keine Kette über '
        'den Wechsel', () async {
      final FakePatientBackend b = fake()
        ..injuryForDay = (LocalDay d) =>
            d.isBefore(const LocalDay(2026, 10, 5)) ? 'inj-old' : 'inj-new';
      for (int d = 1; d <= 4; d++) {
        await b.send(daily('2026-10-0$d', mood: 2, pain: 1));
      }
      // Erster Tag der neuen Verletzung: Anstieg 5, Stimmungstag 5 – beides
      // zählt nicht über den Wechsel.
      expect(
        (await b.send(daily('2026-10-05', mood: 2, pain: 6))).warningRaised,
        false,
      );
      expect(b.warningSigns, isEmpty);
      expect(b.dailyCheckups['c-2026-10-01']!['injury_id'], 'inj-old');
      expect(b.dailyCheckups['c-2026-10-05']!['injury_id'], 'inj-new');
    });

    test(
      'Stimmung ≤ 2 und Schmerz 7 am selben Tag: Hinweis nur wegen Schmerz',
      () async {
        final FakePatientBackend b = fake();
        for (int d = 1; d <= 4; d++) {
          await b.send(daily('2026-10-0$d', mood: 2));
        }
        expect(
          (await b.send(daily('2026-10-05', mood: 2))).warningRaised,
          false,
        );
        expect(
          (await b.send(daily('2026-10-06', mood: 2, pain: 7))).warningRaised,
          true,
        );
      },
    );
  });

  group('submit_daily_checkup: Prüfungen', () {
    test(
      'zweiter Check-up desselben Tages mit anderer ID: already_submitted',
      () async {
        final FakePatientBackend b = fake();
        await b.send(daily('2026-10-10'));
        await expectLater(
          () => b.send(daily('2026-10-10', id: 'other')),
          rejectedWith('already_submitted'),
        );
      },
    );

    test('gleiche ID an anderem Tag oder für anderen Patienten: '
        'idempotency_mismatch', () async {
      final FakePatientBackend b = fake();
      await b.send(daily('2026-10-10', id: 'x'));
      await expectLater(
        () => b.send(daily('2026-10-11', id: 'x')),
        rejectedWith('idempotency_mismatch'),
      );
      b.patientId = 'patient-2';
      await expectLater(
        () => b.send(daily('2026-10-10', id: 'x')),
        rejectedWith('idempotency_mismatch'),
      );
    });

    test('Werte, Tag und Aufrufer', () async {
      final FakePatientBackend b = fake();
      await expectLater(
        () => b.send(daily('2026-10-10', pain: 11)),
        rejectedWith('invalid_value'),
      );
      await expectLater(
        () => b.send(daily('2026-10-10', mood: 0)),
        rejectedWith('invalid_value'),
      );
      await expectLater(
        () => b.send(daily('2026-10-10', limitations: 'x')),
        rejectedWith('invalid_limitations'),
      );
      await expectLater(
        () => b.send(daily('2026-08-01')),
        rejectedWith('invalid_local_day'),
      );
      b.status = PatientStatus.deleting;
      await expectLater(
        () => b.send(daily('2026-10-10')),
        rejectedWith('not_allowed'),
      );
      expect(b.dailyCheckups, isEmpty);
    });
  });

  group('ask_physio und Fragen', () {
    OutboxEntry ask(String id, String text) =>
        questionEntry(entryId: 'e-$id', now: _now, questionId: id, text: text);

    test('leer und zu lang abgelehnt, 500 Zeichen angenommen', () async {
      final FakePatientBackend b = fake();
      await expectLater(
        () => b.send(ask('q0', ' \n\t')),
        rejectedWith('invalid_text'),
      );
      await expectLater(
        () => b.send(ask('q1', 'x' * 501)),
        rejectedWith('text_too_long'),
      );
      // 500 Zeichen mit Emoji (zwei UTF-16-Einheiten, ein Zeichen).
      await b.send(ask('q2', '${'x' * 499}\u{1F600}'));
      expect(b.questions.keys, <String>['q2']);
    });

    test('Fragen kommen mit dem Framework, besprochen per Dev-Schalter, '
        'gleiche ID erneut ohne Wirkung', () async {
      final FakePatientBackend b = fake();
      final Framework before = await b.fetchFramework();
      expect(before.questions, isEmpty);
      await b.send(ask('q1', 'Wann darf ich joggen?'));
      await b.send(ask('q1', 'Wann darf ich joggen?'));
      Framework f = await b.fetchFramework();
      expect(f.questions.single.status, QuestionStatus.open);
      b.markQuestionDiscussed('q1', at: DateTime.utc(2026, 10, 21));
      f = await b.fetchFramework();
      expect(f.questions.single.status, QuestionStatus.discussed);
      expect(f.questions.single.discussedAt, DateTime.utc(2026, 10, 21));
      b.markQuestionDiscussed('q1', discussed: false);
      f = await b.fetchFramework();
      expect(f.questions.single.status, QuestionStatus.open);
      b.patientId = 'patient-2';
      await expectLater(
        () => b.send(ask('q1', 'fremd')),
        rejectedWith('idempotency_mismatch'),
      );
    });

    test('delete_my_data löscht Check-ups, Warnzeichen und Fragen', () async {
      final FakePatientBackend b = fake();
      await b.send(daily('2026-10-10', pain: 8));
      await b.send(ask('q1', 'Frage'));
      expect(b.warningSigns, isNotEmpty);
      await b.deleteMyData();
      expect(b.dailyCheckups, isEmpty);
      expect(b.warningSigns, isEmpty);
      expect(b.questions, isEmpty);
    });
  });
}
