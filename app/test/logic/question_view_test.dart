// Frage an meinen Physio: Liste, Status und Zahl (F2-6b2, `question_view.dart`).
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:curaone/logic/question_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/framework_builders.dart';

OutboxEntry ask(String id, DateTime at, {int attempts = 0}) => questionEntry(
  entryId: 'e-$id',
  now: at,
  questionId: id,
  text: 'Text $id',
).copyWith(attempts: attempts);

PatientQuestion server(
  String id,
  DateTime at, {
  QuestionStatus status = QuestionStatus.open,
}) => PatientQuestion(
  id: id,
  text: 'Server $id',
  createdAt: at,
  status: status,
  discussedAt: status == QuestionStatus.discussed ? at : null,
);

void main() {
  final DateTime t0 = DateTime.utc(2026, 10, 1, 9);
  DateTime at(int h) => t0.add(Duration(hours: h));

  test('Server, gesendet und Warteschlange, neueste zuerst', () {
    final List<QuestionEntry> list = questionEntries(
      server: <PatientQuestion>[
        server('s1', at(0), status: QuestionStatus.discussed),
        server('s2', at(1)),
      ],
      sent: <OutboxEntry>[ask('g1', at(2))],
      outbox: Outbox(<OutboxEntry>[
        ask('w1', at(3), attempts: 1),
        ask('n1', at(4)),
      ]),
    );
    expect(
      <String>[for (final QuestionEntry e in list) e.id],
      <String>['n1', 'w1', 'g1', 's2', 's1'],
    );
    expect(
      <QuestionEntryStatus>[for (final QuestionEntry e in list) e.status],
      <QuestionEntryStatus>[
        QuestionEntryStatus.sending,
        QuestionEntryStatus.waiting,
        QuestionEntryStatus.open,
        QuestionEntryStatus.open,
        QuestionEntryStatus.discussed,
      ],
    );
    expect(openQuestionCount(list), 4);
  });

  test('gleiche ID: die Server-Zeile gewinnt (keine Doppelten)', () {
    final List<QuestionEntry> list = questionEntries(
      server: <PatientQuestion>[
        server('q', at(0), status: QuestionStatus.discussed),
      ],
      sent: <OutboxEntry>[ask('q', at(0))],
      outbox: Outbox(<OutboxEntry>[ask('q', at(0))]),
    );
    expect(list.single.status, QuestionEntryStatus.discussed);
    expect(list.single.text, 'Server q');
  });

  test('gehaltene Frage: „Nicht gesendet“; zurückgestellte: wartet', () {
    final OutboxEntry held = ask(
      'h',
      at(0),
    ).copyWith(blockedBy: kHeldQuestionMarker);
    final OutboxEntry deferred = ask('d', at(1)).copyWith(deferred: true);
    final List<QuestionEntry> list = questionEntries(
      server: const <PatientQuestion>[],
      outbox: Outbox(<OutboxEntry>[held, deferred]),
    );
    expect(
      list.firstWhere((QuestionEntry e) => e.id == 'h').status,
      QuestionEntryStatus.notSent,
    );
    expect(
      list.firstWhere((QuestionEntry e) => e.id == 'd').status,
      QuestionEntryStatus.waiting,
    );
    // Beide zählen für die Profil-Zeile.
    expect(openQuestionCount(list), 2);
  });

  test('Länge wie char_length, leer nicht sendbar, 500 ja, 501 nein', () {
    expect(isSendableQuestion(''), isFalse);
    expect(isSendableQuestion(' \n\t '), isFalse);
    // Wie der Server (`is_blank_text`): NBSP, \v u. a. gelten als leer.
    expect(isSendableQuestion('\u00A0\u00A0'), isFalse);
    expect(isSendableQuestion('\v'), isFalse);
    expect(isSendableQuestion('\u200B\u2060\uFEFF'), isFalse);
    expect(isSendableQuestion('\u00A0Knie\v'), isTrue);
    expect(isSendableQuestion('x' * kQuestionMaxLength), isTrue);
    expect(isSendableQuestion('x' * (kQuestionMaxLength + 1)), isFalse);
    final String emoji = '${'x' * 499}\u{1F600}';
    expect(emoji.length, 501);
    expect(questionLength(emoji), 500);
    expect(isSendableQuestion(emoji), isTrue);
  });

  test(
    'Framework: Fragen im Zwischenspeicher, ältere ohne Schlüssel lesbar',
    () {
      final PatientQuestion q = server(
        'q',
        at(0),
        status: QuestionStatus.discussed,
      );
      final PatientQuestion back = PatientQuestion.fromJson(q.toJson());
      expect(back.id, 'q');
      expect(back.status, QuestionStatus.discussed);
      expect(back.discussedAt, at(0));
      expect(back.createdAt, at(0));
    },
  );

  test('Framework mit Fragen: hin und zurück; ohne Fragen kein Schlüssel', () {
    final Framework plain = sampleFramework();
    expect(plain.toJson().containsKey('questions'), isFalse);
    expect(Framework.fromJson(plain.toJson()).questions, isEmpty);
    final Framework withQ = plain.copyWith(
      questions: <PatientQuestion>[server('q', at(0))],
    );
    final Framework back = Framework.fromJson(withQ.toJson());
    expect(back.questions.single.id, 'q');
    expect(back.appointments.length, plain.appointments.length);
    expect(back.plan!.items.length, plain.plan!.items.length);
  });
}
