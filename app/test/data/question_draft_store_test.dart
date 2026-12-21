// Speicher des Fragen-Entwurfs (F2-6c2, UI-L5-36): eigener Schlüssel,
// tolerantes Lesen, Löschen.
import 'dart:convert';

import 'package:curaone/data/key_value_store.dart';
import 'package:curaone/data/question_draft_store.dart';
import 'package:curaone/data/state_store.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingReadStore extends MemoryKeyValueStore {
  @override
  Future<String?> read(String key) async => throw StateError('lesen');
}

void main() {
  test('Schlüssel steht in kAllStorageKeys und wird lokal gelöscht', () {
    expect(kQuestionDraftStorageKey, 'curaone.questiondraft.v1');
    expect(kAllStorageKeys, contains(kQuestionDraftStorageKey));
    expect(kLocalEraseKeys, contains(kQuestionDraftStorageKey));
  });

  test(
    'Rundlauf; leerer oder nur aus Leerraum bestehender Text entfernt',
    () async {
      final MemoryKeyValueStore kv = MemoryKeyValueStore();
      final StoreQuestionDraftStore store = StoreQuestionDraftStore(kv);
      expect(await store.load(), isNull);
      await store.save('Darf ich joggen?\nUnd Rad fahren?');
      expect(kv.values.keys, <String>[kQuestionDraftStorageKey]);
      expect(await store.load(), 'Darf ich joggen?\nUnd Rad fahren?');
      await store.save('  \n ');
      expect(kv.values, isEmpty);
      await store.save('x');
      await store.eraseAll();
      expect(kv.values, isEmpty);
    },
  );

  test(
    'tolerantes Lesen: Unbrauchbares ist kein Entwurf und wird entfernt',
    () async {
      for (final String raw in <String>[
        'kaputt',
        '[]',
        '{}',
        '{"text":5}',
        '{"text":"   "}',
        jsonEncode(<String, Object?>{'text': null}),
      ]) {
        final MemoryKeyValueStore kv = MemoryKeyValueStore(<String, String>{
          kQuestionDraftStorageKey: raw,
        });
        expect(await StoreQuestionDraftStore(kv).load(), isNull, reason: raw);
        expect(kv.values, isEmpty, reason: raw);
      }
      expect(
        await StoreQuestionDraftStore(_ThrowingReadStore()).load(),
        isNull,
      );
    },
  );

  test('MemoryQuestionDraftStore', () async {
    final MemoryQuestionDraftStore m = MemoryQuestionDraftStore();
    await m.save('a');
    expect(await m.load(), 'a');
    await m.save(' ');
    expect(await m.load(), isNull);
  });
}
