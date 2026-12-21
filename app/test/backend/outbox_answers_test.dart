// Rückkanal `warning_raised` und gehaltene Fragen im Sender (F2-6b2): die
// Antwort des Servers kommt mit dem gesendeten Eintrag, die Fehlerklassen
// bleiben (`already_submitted` = Erfolg ohne Hinweis, `invalid_local_day` =
// zurückgestellt); eine dauerhaft abgelehnte Frage wird gehalten, nie
// gesendet und nur mit „Alles löschen“ entfernt.
import 'package:curaone/backend/outbox_sender.dart';
import 'package:curaone/data/key_value_store.dart';
import 'package:curaone/data/outbox_store.dart';
import 'package:curaone/dev/fake_backend.dart';
import 'package:curaone/logic/backend_failure.dart';
import 'package:curaone/logic/outbox.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime _now = DateTime.utc(2026, 10, 20, 12);

OutboxEntry daily(String entryId, String day, {String? id, int pain = 2}) =>
    dailyCheckupEntry(
      entryId: entryId,
      now: _now,
      checkupId: id ?? 'c-$day',
      localDay: day,
      pain: pain,
      wellbeing: 4,
      motivation: 4,
      swelling: 0,
      limitations: 'none',
      mood: 4,
    );

OutboxEntry ask(String entryId, String id) => questionEntry(
  entryId: entryId,
  now: _now,
  questionId: id,
  text: 'Frage $id',
);

class _Rig {
  _Rig() {
    store = StoreOutboxStore(kv);
    sender = OutboxSender(store: store, backend: backend);
    sender.deliveries.listen(answers.add);
  }

  final MemoryKeyValueStore kv = MemoryKeyValueStore();
  final FakePatientBackend backend = FakePatientBackend(
    boundAt: DateTime.utc(2026, 9, 1, 8),
    serverNow: () => _now,
  );
  late final StoreOutboxStore store;
  late final OutboxSender sender;
  final List<OutboxDelivery> answers = <OutboxDelivery>[];
}

void main() {
  test(
    'warning_raised kommt mit dem gesendeten Eintrag, vor dem Entfernen',
    () async {
      final _Rig r = _Rig();
      bool stillQueued = false;
      r.sender.deliveries.listen((OutboxDelivery d) {
        stillQueued = r.sender.outbox.byId(d.entry.id) != null;
      });
      await r.sender.enqueue(daily('a', '2026-10-10', pain: 8));
      await r.sender.enqueue(daily('b', '2026-10-11', pain: 2));
      await r.sender.enqueue(ask('c', 'q1'));
      await r.sender.drain();
      expect(stillQueued, isTrue);
      expect(
        <String, bool>{
          for (final OutboxDelivery d in r.answers)
            d.entry.id: d.answer.warningRaised,
        },
        <String, bool>{'a': true, 'b': false, 'c': false},
      );
    },
  );

  test('already_submitted: Erfolg ohne Hinweis', () async {
    final _Rig r = _Rig();
    await r.backend.send(daily('x', '2026-10-10', id: 'first', pain: 8));
    await r.sender.enqueue(daily('a', '2026-10-10', id: 'second', pain: 9));
    final DrainReport rep = await r.sender.drain();
    expect(rep.sent, 1);
    expect(r.answers.single.answer.warningRaised, isFalse);
    expect(r.sender.outbox.isEmpty, isTrue);
  });

  test('invalid_local_day bleibt zurückgestellt (kein Ergebnis)', () async {
    final _Rig r = _Rig();
    await r.sender.enqueue(daily('a', '2026-08-01', pain: 8));
    final DrainReport rep = await r.sender.drain();
    expect(rep.deferred, 1);
    expect(r.answers, isEmpty);
    expect(r.sender.deferredCount, 1);
  });

  test('abgelehnte Frage: gehalten, nicht erneut gesendet, blockiert nichts, '
      'bleibt nach dem Neuladen, weg mit „Alles löschen“', () async {
    final _Rig r = _Rig();
    await r.sender.enqueue(ask('a', 'q1'));
    await r.sender.enqueue(ask('b', 'q2'));
    r.backend.scriptedFailures.add(
      const BackendFailure(
        FailureKind.rejected,
        sqlState: '22023',
        message: 'text_too_long',
      ),
    );
    final DrainReport rep = await r.sender.drain();
    expect(rep.blocked, 1);
    expect(rep.discarded, 0);
    expect(rep.sent, 1);
    final OutboxEntry held = r.sender.outbox.entries.single;
    expect(held.id, 'a');
    expect(held.isHeldQuestion, isTrue);
    // Eine gehaltene Frage zählt nicht für den Sync-Hinweis (blockedCount).
    expect(r.sender.blockedCount, 0);
    expect(r.sender.outbox.blocked, hasLength(1));

    // Nicht erneut gesendet, auch nicht mit zurückgestellten.
    r.backend.calls.clear();
    await r.sender.drain(retryDeferred: true);
    expect(r.backend.calls, isEmpty);

    // Eine Session-Freigabe gibt sie nie frei.
    expect(
      r.sender.outbox.releaseSession(kHeldQuestionMarker).entries.single.id,
      'a',
    );

    // Nach dem Neuladen gespeichert und weiter gehalten.
    final OutboxSender reloaded = OutboxSender(
      store: r.store,
      backend: r.backend,
    );
    await reloaded.load();
    expect(reloaded.outbox.entries.single.isHeldQuestion, isTrue);

    await reloaded.discardAll();
    expect(reloaded.outbox.isEmpty, isTrue);
  });
}
