// Speicher des Tages-Check-ups (Plan F2-6, 2, 8.1, A1, A3): nur der heutige
// Tag, tolerantes Lesen, Löschen.
import 'dart:convert';

import 'package:curaone/data/checkup_store.dart';
import 'package:curaone/data/key_value_store.dart';
import 'package:curaone/data/state_store.dart';
import 'package:curaone/logic/clock.dart';
import 'package:curaone/logic/daily_checkup_draft.dart';
import 'package:flutter_test/flutter_test.dart';

const LocalDay d0 = LocalDay(2026, 10, 7);

DailyCheckupAnswers answers({int pain = 7}) => DailyCheckupAnswers(
  wellbeing: 4,
  pain: pain,
  swelling: 1,
  motivation: 3,
  limitations: DailyLimitation.mild,
  mood: 2,
);

class ThrowingReadStore extends MemoryKeyValueStore {
  @override
  Future<String?> read(String key) async => throw StateError('lesen');
}

class ThrowingRemoveStore extends MemoryKeyValueStore {
  ThrowingRemoveStore(super.initial);

  @override
  Future<void> remove(String key) async => throw StateError('entfernen');
}

void main() {
  test('Schlüssel steht in kAllStorageKeys und wird lokal gelöscht', () {
    expect(kCheckupStorageKey, 'curaone.checkup.v1');
    expect(kAllStorageKeys, contains(kCheckupStorageKey));
    expect(kLocalEraseKeys, contains(kCheckupStorageKey));
  });

  test('Rundlauf mit Stufe, Antworten und Hinweis', () async {
    final MemoryKeyValueStore kv = MemoryKeyValueStore();
    final StoreCheckupStore store = StoreCheckupStore(kv);
    expect(await store.load(d0), isNull);
    final DailyCheckupDay day = const DailyCheckupDay.open(d0)
        .answered(answers())
        .markSent(warningRaised: true);
    await store.save(day);
    expect(kv.values.keys, <String>[kCheckupStorageKey]);
    final DailyCheckupDay? back = await store.load(d0);
    expect(back, isNotNull);
    expect(back!.stage, DailyCheckupStage.done);
    expect(back.answers, answers());
    expect(back.warningNotice, isTrue);
    expect(back.painFor(d0), 7);
  });

  test(
    'Wegklicken je Tag: weggeklickt heute, am nächsten Tag wieder offen',
    () async {
      final MemoryKeyValueStore kv = MemoryKeyValueStore();
      final StoreCheckupStore store = StoreCheckupStore(kv);
      await store.save(const DailyCheckupDay.open(d0).dismiss());
      expect((await store.load(d0))!.stage, DailyCheckupStage.dismissed);
      // Nächster Tag: nichts, das alte Dokument ist entfernt.
      expect(await store.load(d0.addDays(1)), isNull);
      expect(kv.values, isEmpty);
    },
  );

  test('Antworten gelten nur für den heutigen Tag', () async {
    final MemoryKeyValueStore kv = MemoryKeyValueStore();
    final StoreCheckupStore store = StoreCheckupStore(kv);
    await store.save(const DailyCheckupDay.open(d0).answered(answers()));
    expect(await store.load(d0.addDays(1)), isNull);
    expect(kv.values.containsKey(kCheckupStorageKey), isFalse);
    // Zukunft (Uhr zurückgestellt): gilt nicht, bleibt aber unberührt.
    await store.save(DailyCheckupDay.open(d0.addDays(3)).dismiss());
    expect(await store.load(d0), isNull);
    expect(kv.values.containsKey(kCheckupStorageKey), isTrue);
  });

  test('save ersetzt das Dokument (ein Tag, ein Dokument)', () async {
    final MemoryKeyValueStore kv = MemoryKeyValueStore();
    final StoreCheckupStore store = StoreCheckupStore(kv);
    await store.save(const DailyCheckupDay.open(d0).dismiss());
    await store.save(DailyCheckupDay.open(d0.addDays(1)));
    expect(await store.load(d0), isNull);
    expect((await store.load(d0.addDays(1)))!.stage, DailyCheckupStage.open);
  });

  test('unlesbar: keine Ausnahme, Dokument wird entfernt', () async {
    for (final String raw in <String>[
      'kein json',
      '[]',
      jsonEncode(<String, Object?>{'day': '2026-10-07', 'stage': 'sending'}),
      jsonEncode(<String, Object?>{
        'day': '2026-10-07',
        'stage': 'done',
        'answers': <String, Object?>{'pain': 99},
      }),
      jsonEncode(<String, Object?>{'day': 'gestern', 'stage': 'open'}),
    ]) {
      final MemoryKeyValueStore kv = MemoryKeyValueStore(<String, String>{
        kCheckupStorageKey: raw,
      });
      expect(await StoreCheckupStore(kv).load(d0), isNull, reason: raw);
      expect(kv.values, isEmpty, reason: raw);
    }
  });

  test('Lesefehler und Entfernfehler werfen nie beim Laden', () async {
    expect(await StoreCheckupStore(ThrowingReadStore()).load(d0), isNull);
    final ThrowingRemoveStore kv = ThrowingRemoveStore(<String, String>{
      kCheckupStorageKey: 'kaputt',
    });
    expect(await StoreCheckupStore(kv).load(d0), isNull);
  });

  test('clear und eraseAll entfernen das Dokument', () async {
    final MemoryKeyValueStore kv = MemoryKeyValueStore();
    final StoreCheckupStore store = StoreCheckupStore(kv);
    await store.save(const DailyCheckupDay.open(d0).answered(answers()));
    await store.clear();
    expect(kv.values, isEmpty);
    await store.save(const DailyCheckupDay.open(d0).dismiss());
    await store.eraseAll();
    expect(kv.values, isEmpty);
  });

  test(
    'Dokument enthält keine fremden Schlüssel; Antworten nur im Dokument',
    () async {
      final MemoryKeyValueStore kv = MemoryKeyValueStore();
      await StoreCheckupStore(kv)
          .save(const DailyCheckupDay.open(d0).answered(answers()));
      final Map<String, Object?> j =
          jsonDecode(kv.values[kCheckupStorageKey]!) as Map<String, Object?>;
      expect(j.keys.toSet(), <String>{'day', 'stage', 'answers'});
    },
  );

  test('MemoryCheckupStore: nur heutiger Tag, saves zählt', () async {
    final MemoryCheckupStore m = MemoryCheckupStore();
    expect(await m.load(d0), isNull);
    await m.save(const DailyCheckupDay.open(d0).dismiss());
    expect(m.saves, 1);
    expect(await m.load(d0.addDays(1)), isNull);
    expect((await m.load(d0))!.stage, DailyCheckupStage.dismissed);
    await m.eraseAll();
    expect(m.doc, isNull);
  });
}
