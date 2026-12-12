// Speicher der geführten Session (`curaone.session.v1`, Plan F2-5, Abschnitt
// 3): Rundlauf, tolerantes Lesen, Löschen.
import 'package:curaone/data/key_value_store.dart';
import 'package:curaone/data/session_store.dart';
import 'package:curaone/data/state_store.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/session_machine.dart';
import 'package:curaone/logic/streak.dart';
import 'package:flutter_test/flutter_test.dart';

SessionState sample() => SessionState.create(
  sessionId: 's1',
  patientId: 'p1',
  startDay: const LocalDay(2026, 10, 7),
  now: DateTime.utc(2026, 10, 7, 10),
  streakAtStart: const StreakState(
    count: 3,
    lastTrainingDay: LocalDay(2026, 10, 6),
  ),
  planId: 'plan-1',
  items: const <SessionItem>[
    SessionItem(itemId: 'a', exerciseId: 'ex-a', sets: 2, reps: 10),
  ],
  withPacking: false,
);

class ThrowingReadStore extends MemoryKeyValueStore {
  @override
  Future<String?> read(String key) async => throw StateError('lesen');
}

void main() {
  test('Schlüssel steht in kAllStorageKeys und wird lokal gelöscht', () {
    expect(kAllStorageKeys, contains(kSessionStorageKey));
    expect(kLocalEraseKeys, contains(kSessionStorageKey));
    expect(kSessionStorageKey, 'curaone.session.v1');
  });

  test('Rundlauf; clear und eraseAll entfernen das Dokument', () async {
    final MemoryKeyValueStore kv = MemoryKeyValueStore();
    final StoreSessionStore store = StoreSessionStore(kv);
    expect(await store.load(), isNull);
    final SessionState s = sample();
    await store.save(s);
    expect(kv.values.keys, <String>[kSessionStorageKey]);
    expect(await store.load(), s);
    await store.clear();
    expect(kv.values, isEmpty);
    await store.save(s);
    await store.eraseAll();
    expect(kv.values, isEmpty);
  });

  test(
    'unlesbar: keine Session, Dokument entfernt, nie eine Ausnahme',
    () async {
      for (final String raw in <String>[
        '{kaputt',
        '[]',
        '{"schema": 99}',
        '{"schema": 1, "items": []}',
      ]) {
        final MemoryKeyValueStore kv = MemoryKeyValueStore(<String, String>{
          kSessionStorageKey: raw,
        });
        expect(await StoreSessionStore(kv).load(), isNull, reason: raw);
        expect(kv.values, isEmpty, reason: raw);
      }
      expect(await StoreSessionStore(ThrowingReadStore()).load(), isNull);
    },
  );
}
