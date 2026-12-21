// Entwurf der Frage an meinen Physio über die Sitzung (F2-6c2, UI-L5-36):
// überlebt Neustart, wird nach dem Senden und von „Alles löschen“ entfernt,
// bei geschlossenem Tor nicht geschrieben.

import 'package:curaone/data/state_store.dart';
import 'package:curaone/state/backend_session.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/backend_rig.dart';

Future<void> settle([int rounds = 10]) async {
  for (int i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late Rig r;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    r = Rig();
    addTearDown(() => r.dispose());
  });

  BackendSession s() => r.session;

  Future<void> ready() async {
    await r.bind();
    await r.controller.idle;
  }

  test(
    'Lesen ohne Bindung liefert nichts, der Entwurf bleibt erhalten',
    () async {
      await ready();
      expect(await s().loadQuestionDraft(), '');
      s().saveQuestionDraft('Darf ich joggen?');
      await settle();
      expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isTrue);
      await r.restart();
      expect(await s().loadQuestionDraft(), '');
      expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isTrue);
    },
  );

  test(
    'Neustart: gebundene Sitzung liest den Entwurf aus dem Speicher',
    () async {
      await ready();
      s().saveQuestionDraft('Darf ich joggen?');
      await settle();
      await r.restart();
      expect(await s().start(), SessionStart.ready);
      await r.controller.idle;
      expect(await s().loadQuestionDraft(), 'Darf ich joggen?');
    },
  );

  test('leerer Text entfernt den Schlüssel', () async {
    await ready();
    s().saveQuestionDraft('x');
    await settle();
    s().saveQuestionDraft('  ');
    await settle();
    expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isFalse);
  });

  test(
    'Senden entfernt den Entwurf mit genau diesem Text, nicht einen neuen',
    () async {
      await ready();
      s().saveQuestionDraft('Frage eins');
      await settle();
      final QuestionWrite w = await s().askPhysio('Frage eins');
      expect(w.write, PlanWrite.applied);
      await settle();
      expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isFalse);
      expect(await s().loadQuestionDraft(), '');

      s().saveQuestionDraft('Frage zwei');
      await settle();
      await s().askPhysio('Frage eins');
      await settle();
      expect(await s().loadQuestionDraft(), 'Frage zwei');
      expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isTrue);
    },
  );

  test(
    '„Alles löschen“ entfernt den Entwurf, danach wird nichts geschrieben',
    () async {
      await ready();
      s().saveQuestionDraft('Frage');
      await settle();
      await r.controller.deleteAll();
      r.controller.completeDeletion();
      expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isFalse);
      s().saveQuestionDraft('Nachzügler');
      await settle();
      expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isFalse);
    },
  );

  test('gelöste Bindung entfernt den Entwurf', () async {
    await ready();
    s().saveQuestionDraft('Frage');
    await settle();
    await s().handleBindingLost();
    expect(r.kv.values.containsKey(kQuestionDraftStorageKey), isFalse);
    expect(await s().loadQuestionDraft(), '');
  });

  test('Schreibfehler beim Entwurf werfen nicht', () async {
    await ready();
    r.kv.failWriteKey = kQuestionDraftStorageKey;
    s().saveQuestionDraft('Frage');
    await settle();
    r.kv.failWriteKey = null;
    r.kv.failReadKey = kQuestionDraftStorageKey;
    await r.restart();
    expect(await s().start(), SessionStart.ready);
    expect(await s().loadQuestionDraft(), '');
  });
}
