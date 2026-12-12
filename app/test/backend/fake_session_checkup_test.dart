// `FakePatientBackend` bildet `submit_session_checkup` (Migration 08) nach
// (Plan F2-5, Abschnitt 3): Session nötig (gehalten), Tag, Werte, Schlüssel,
// `skip_reason` nur bei `skipped`, Idempotenz, ein Check-up je Session.
import 'package:curaone/dev/fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/framework.dart';
import 'package:curaone/logic/json_support.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime t = DateTime.utc(2026, 10, 7, 9);

OutboxEntry session() => trainingSessionEntry(
  entryId: 'e-s',
  now: t,
  sessionId: 's1',
  patientId: 'p1',
  planId: 'plan-1',
  localDay: '2026-10-07',
  mode: 'guided',
  startedAt: t,
);

OutboxEntry result(String item, String status) => exerciseResultInsertEntry(
  entryId: 'e-$item',
  now: t,
  resultId: 'r-$item',
  patientId: 'p1',
  trainingSessionId: 's1',
  localDay: '2026-10-07',
  status: status,
  planItemId: item,
);

OutboxEntry checkup({
  String id = 'c1',
  String sessionId = 's1',
  String day = '2026-10-07',
  int rating = 4,
  List<Json> items = const <Json>[],
}) => sessionCheckupEntry(
  entryId: 'e-$id',
  now: t,
  checkupId: id,
  trainingSessionId: sessionId,
  localDay: day,
  rating: rating,
  items: items,
);

Matcher failsWith(String message, {String? sqlState}) => throwsA(
  isA<BackendFailure>()
      .having((BackendFailure f) => f.hasMessage(message), message, isTrue)
      .having(
        (BackendFailure f) => f.sqlState,
        'sqlState',
        sqlState ?? anything,
      ),
);

void main() {
  late FakePatientBackend b;
  setUp(() async {
    b = FakePatientBackend(patientId: 'p1');
    await b.send(session());
    await b.send(result('a', 'done'));
    await b.send(result('b', 'skipped'));
  });

  test(
    'fehlende Session: foreign_training_session, die Warteschlange hält',
    () async {
      final OutboxEntry e = checkup(sessionId: 'fremd');
      await expectLater(
        b.send(e),
        failsWith('foreign_training_session', sqlState: '42501'),
      );
      try {
        await b.send(e);
      } on BackendFailure catch (f) {
        expect(classifyFailure(e.kind, f), OutboxVerdict.hold);
      }
    },
  );

  test(
    'Tag der Session, Bewertung, Schlüssel, Wertelisten, doppelte Position',
    () async {
      await expectLater(
        b.send(checkup(day: '2026-10-08')),
        failsWith('local_day_mismatch', sqlState: '22023'),
      );
      await expectLater(
        b.send(checkup(rating: 0)),
        failsWith('invalid_rating'),
      );
      await expectLater(
        b.send(checkup(rating: 6)),
        failsWith('invalid_rating'),
      );
      for (final List<Json> items in <List<Json>>[
        <Json>[
          <String, Object?>{'plan_item_id': 'a', 'pain': true},
        ],
        <Json>[
          <String, Object?>{'plan_item_id': 'a', 'difficulty': 'mittel'},
        ],
        <Json>[
          <String, Object?>{'plan_item_id': 'b', 'skip_reason': 'keine'},
        ],
        <Json>[
          <String, Object?>{'plan_item_id': 'a', 'weight_increased': 'ja'},
        ],
        <Json>[
          <String, Object?>{'plan_item_id': 'a'},
          <String, Object?>{'plan_item_id': 'a'},
        ],
      ]) {
        await expectLater(
          b.send(checkup(items: items)),
          failsWith('invalid_payload'),
          reason: '$items',
        );
      }
      expect(b.sessionCheckups, isEmpty);
    },
  );

  test(
    'Aufrufer nicht gebunden, gelöscht oder nicht aktiv: not_allowed',
    () async {
      final FakePatientBackend gone = FakePatientBackend(patientId: 'p1');
      await gone.send(session());
      gone.status = PatientStatus.deleting;
      await expectLater(
        gone.send(checkup()),
        failsWith('not_allowed', sqlState: '42501'),
      );
    },
  );

  test('Session eines anderen Patienten: foreign_training_session', () async {
    final FakePatientBackend other = FakePatientBackend(patientId: 'p2');
    other.sessionRows['s1'] = <String, Object?>{
      'patient_id': 'p1',
      'local_day': '2026-10-07',
    };
    await expectLater(
      other.send(checkup()),
      failsWith('foreign_training_session', sqlState: '42501'),
    );
  });

  test('id_required und Typ von exercise_id', () async {
    final OutboxEntry base = checkup();
    await expectLater(
      b.send(
        OutboxEntry(
          id: base.id,
          kind: base.kind,
          payload: <String, Object?>{...base.payload}..remove('id'),
          createdAt: base.createdAt,
        ),
      ),
      failsWith('id_required'),
    );
    await expectLater(
      b.send(
        checkup(
          items: <Json>[
            <String, Object?>{'plan_item_id': 'a', 'exercise_id': 5},
          ],
        ),
      ),
      failsWith('invalid_payload'),
    );
  });

  test('strictIds: Nicht-UUID in plan_item_id ist ungültig', () async {
    final FakePatientBackend s = FakePatientBackend(
      patientId: 'p1',
      strictIds: true,
    );
    await s.send(session());
    await expectLater(
      s.send(
        checkup(
          items: <Json>[
            <String, Object?>{'plan_item_id': 'a'},
          ],
        ),
      ),
      failsWith('invalid_payload'),
    );
  });

  test('skip_reason nur bei einem skipped-Ergebnis dieser Session', () async {
    await expectLater(
      b.send(
        checkup(
          items: <Json>[
            <String, Object?>{'plan_item_id': 'a', 'skip_reason': 'pain'},
          ],
        ),
      ),
      failsWith('skip_reason_not_allowed'),
    );
    await b.send(
      checkup(
        items: <Json>[
          <String, Object?>{
            'plan_item_id': 'a',
            'difficulty': 'pain',
            'weight_increased': true,
          },
          <String, Object?>{'plan_item_id': 'b', 'skip_reason': 'pain'},
        ],
      ),
    );
    expect(b.sessionCheckups.keys, <String>['c1']);
  });

  test('gleiche ID erneut: Erfolg ohne Wirkung; zweite ID derselben Session: '
      '23505 (in der Warteschlange Erfolg)', () async {
    await b.send(checkup(rating: 3));
    await b.send(checkup(rating: 5));
    expect(b.sessionCheckups['c1']!['rating'], 3);
    final OutboxEntry second = checkup(id: 'c2');
    try {
      await b.send(second);
      fail('erwartet 23505');
    } on BackendFailure catch (f) {
      expect(f.sqlState, '23505');
      expect(classifyFailure(second.kind, f), OutboxVerdict.success);
    }
    expect(b.sessionCheckups.keys, <String>['c1']);
  });

  test(
    'Session: Einfügen doppelt ignoriert, danach nur die Ende-Spalten',
    () async {
      await b.send(
        trainingSessionEntry(
          entryId: 'e-end',
          now: t,
          sessionId: 's1',
          patientId: 'p1',
          planId: 'anderer-plan',
          localDay: '2026-10-07',
          mode: 'guided',
          startedAt: t,
          endedAt: t.add(const Duration(minutes: 10)),
          activeSeconds: 500,
          endedEarly: true,
          streakAfter: 2,
        ),
      );
      final Map<String, Object?> row = b.sessionRows['s1']!;
      expect(row['plan_id'], 'plan-1');
      expect(row['active_seconds'], 500);
      expect(row['ended_early'], isTrue);
    },
  );
}
